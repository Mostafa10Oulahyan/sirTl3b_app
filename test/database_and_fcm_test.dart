import 'package:flutter_test/flutter_test.dart';
import 'package:sirtl3b_app/core/auth/clerk_auth_service.dart';
import 'package:sirtl3b_app/core/env/env.dart';
import 'package:sirtl3b_app/core/notifications/fcm_service.dart';
import 'package:sirtl3b_app/data/db_types.dart';
import 'package:sirtl3b_app/data/repositories/device_repository.dart';
import 'package:sirtl3b_app/data/repositories/profile_repository.dart';

void main() {
  setUp(() {
    Env.loadForTest();
  });

  ClerkAuthUser makeUser({
    required String clerkId,
    String? email,
    bool emailVerified = false,
    String? name,
    String? username,
  }) {
    final now = DateTime.utc(2026, 12, 14, 12, 0);
    return ClerkAuthUser(
      clerkUserId: clerkId,
      displayName: name ?? 'Test Player',
      username: username,
      email: email,
      emailVerified: emailVerified,
      emailVerifiedAt: emailVerified ? now : null,
      sessionExpiresAt: now.add(const Duration(hours: 2)),
    );
  }

  group('Database Profile Sync, Uniqueness, Tenant Isolation & RLS', () {
    test(
        'synchronizes Clerk user lifecycle events idempotently without creating duplicate profiles',
        () async {
      final repo = InMemoryProfileRepository();
      final u1 = makeUser(
        clerkId: 'user_clerk_001',
        email: 'youssef@sirtl3b.ma',
        emailVerified: false,
        name: 'Youssef Benali',
      );

      final firstSync = await repo.syncAuthenticatedClerkUser(u1, locale: 'fr');
      expect(firstSync.emailVerified, isFalse);
      expect(firstSync.accessAllowed, isFalse);

      // Subsequent Clerk user.updated / clerk-sync-profile marks email verified
      final secondSync = await repo.syncAuthenticatedClerkUser(
        u1.copyWith(
          emailVerified: true,
          emailVerifiedAt: DateTime.utc(2026, 12, 14, 12, 5),
        ),
      );

      // Same internal UUID preserved across webhook/client retries!
      expect(secondSync.id, equals(firstSync.id));
      expect(secondSync.clerkUserId, equals('user_clerk_001'));
      expect(secondSync.emailVerified, isTrue);
      expect(secondSync.accessAllowed, isTrue);
    });

    test('prevents duplicate username collisions across distinct Clerk users',
        () async {
      final repo = InMemoryProfileRepository();
      await repo.syncAuthenticatedClerkUser(
        makeUser(
          clerkId: 'user_clerk_owner_a',
          email: 'owner.a@sirtl3b.ma',
          emailVerified: true,
          username: 'captain_casa',
        ),
      );

      await expectLater(
        repo.syncAuthenticatedClerkUser(
          makeUser(
            clerkId: 'user_clerk_owner_b',
            email: 'owner.b@sirtl3b.ma',
            emailVerified: true,
            username: 'CAPTAIN_CASA',
          ),
        ),
        throwsA(
          isA<RepositorySecurityException>().having(
            (e) => e.code,
            'code',
            'USERNAME_TAKEN',
          ),
        ),
      );
    });

    test(
        'enforces RLS profile isolation, requires email verification for writes, and blocks tampering with verification timestamps',
        () async {
      final repo = InMemoryProfileRepository();
      final p1 = await repo.syncAuthenticatedClerkUser(
        makeUser(
          clerkId: 'user_clerk_p1',
          email: 'p1@sirtl3b.ma',
          emailVerified: true,
        ),
      );
      final p2 = await repo.syncAuthenticatedClerkUser(
        makeUser(
          clerkId: 'user_clerk_p2',
          email: 'p2@sirtl3b.ma',
          emailVerified: true,
        ),
      );
      await repo.syncAuthenticatedClerkUser(
        makeUser(
          clerkId: 'user_clerk_unverified',
          email: 'unverified@sirtl3b.ma',
          emailVerified: false,
        ),
      );

      // Unverified email user cannot update profile
      await expectLater(
        repo.updateMyProfile(
          callerClerkUserId: 'user_clerk_unverified',
          displayName: 'Blocked Update',
        ),
        throwsA(
          isA<RepositorySecurityException>().having(
            (e) => e.code,
            'code',
            'EMAIL_VERIFICATION_REQUIRED',
          ),
        ),
      );

      // User 1 can read own profile, cannot read User 2's private profile row
      expect(
        await repo.getProfileByIdAsUser(
          callerClerkUserId: 'user_clerk_p1',
          targetProfileId: p1.id,
        ),
        isNotNull,
      );
      expect(
        await repo.getProfileByIdAsUser(
          callerClerkUserId: 'user_clerk_p1',
          targetProfileId: p2.id,
        ),
        isNull,
      );

      // User 1 cannot modify email_verified_at or clerk_user_id directly
      await expectLater(
        repo.updateMyProfile(
          callerClerkUserId: 'user_clerk_p1',
          rawPatch: {'email_verified_at': DateTime.now().toIso8601String()},
        ),
        throwsA(
          isA<RepositorySecurityException>().having(
            (e) => e.code,
            'code',
            'FORBIDDEN_COLUMN_UPDATE',
          ),
        ),
      );
      await expectLater(
        repo.updateMyProfile(
          callerClerkUserId: 'user_clerk_p1',
          rawPatch: {'clerk_user_id': 'user_hijack'},
        ),
        throwsA(
          isA<RepositorySecurityException>().having(
            (e) => e.code,
            'code',
            'FORBIDDEN_COLUMN_UPDATE',
          ),
        ),
      );

      // Safe display columns remain editable
      final updated = await repo.updateMyProfile(
        callerClerkUserId: 'user_clerk_p1',
        displayName: 'Youssef Captain',
        locale: 'ar',
      );
      expect(updated.displayName, equals('Youssef Captain'));
      expect(updated.locale, equals('ar'));
    });

    test('enforces multi-tenant workspace isolation by membership', () async {
      final repo = InMemoryProfileRepository();
      final ownerA = await repo.syncAuthenticatedClerkUser(
        makeUser(
          clerkId: 'user_owner_casa',
          email: 'casa@sirtl3b.ma',
          emailVerified: true,
        ),
      );
      final ownerB = await repo.syncAuthenticatedClerkUser(
        makeUser(
          clerkId: 'user_owner_tanger',
          email: 'tanger@sirtl3b.ma',
          emailVerified: true,
        ),
      );

      final now = DateTime.utc(2026, 12, 14);
      repo.seedTenantWithMember(
        tenant: DbTenant(
          id: 'tenant_casa',
          name: 'Casa Five Arena',
          slug: 'casa-five-arena',
          ownerUserId: ownerA.id,
          createdAt: now,
          updatedAt: now,
        ),
        memberProfileId: ownerA.id,
        role: 'owner',
      );
      repo.seedTenantWithMember(
        tenant: DbTenant(
          id: 'tenant_tanger',
          name: 'Tanger Soccer Club',
          slug: 'tanger-soccer-club',
          ownerUserId: ownerB.id,
          createdAt: now,
          updatedAt: now,
        ),
        memberProfileId: ownerB.id,
        role: 'owner',
      );

      final aTenants = await repo.listMyTenants(
        callerClerkUserId: 'user_owner_casa',
      );
      final bTenants = await repo.listMyTenants(
        callerClerkUserId: 'user_owner_tanger',
      );

      expect(aTenants.map((t) => t.id).toList(), equals(['tenant_casa']));
      expect(bTenants.map((t) => t.id).toList(), equals(['tenant_tanger']));
    });
  });

  group('Firebase Cloud Messaging (FCM) & Device Token Ownership', () {
    test(
        'supports multiple devices per user, hides raw tokens, and blocks cross-user unregistration',
        () async {
      final profileRepo = InMemoryProfileRepository();
      final deviceRepo = InMemoryDeviceRepository(
        profileRepository: profileRepo,
      );

      final user1 = makeUser(
        clerkId: 'user_fcm_1',
        email: 'u1@sirtl3b.ma',
        emailVerified: true,
      );
      final user2 = makeUser(
        clerkId: 'user_fcm_2',
        email: 'u2@sirtl3b.ma',
        emailVerified: true,
      );
      final unverified = makeUser(
        clerkId: 'user_fcm_unverified',
        email: 'unv@sirtl3b.ma',
        emailVerified: false,
      );

      await profileRepo.syncAuthenticatedClerkUser(user1);
      await profileRepo.syncAuthenticatedClerkUser(user2);
      await profileRepo.syncAuthenticatedClerkUser(unverified);

      // Unverified email user cannot register FCM devices
      await expectLater(
        deviceRepo.registerDevice(
          caller: unverified,
          fcmToken: 'fcm_token_unverified_device_00001',
          platform: 'android',
        ),
        throwsA(
          isA<RepositorySecurityException>().having(
            (e) => e.code,
            'code',
            'EMAIL_VERIFICATION_REQUIRED',
          ),
        ),
      );

      // User 1 registers both Android and iOS devices
      await deviceRepo.registerDevice(
        caller: user1,
        fcmToken: 'fcm_token_user1_android_00001',
        platform: 'android',
        deviceName: 'Galaxy S24',
      );
      await deviceRepo.registerDevice(
        caller: user1,
        fcmToken: 'fcm_token_user1_iphone_00002',
        platform: 'ios',
        deviceName: 'iPhone 16',
      );

      final u1Devices = await deviceRepo.listMyDevices(
        callerClerkUserId: 'user_fcm_1',
      );
      expect(u1Devices.length, equals(2));
      // Raw fcmToken is never exposed in list projections
      expect(u1Devices.every((d) => d.fcmToken == null), isTrue);

      // User 2 cannot see or unregister User 1's device tokens
      final u2Devices = await deviceRepo.listMyDevices(
        callerClerkUserId: 'user_fcm_2',
      );
      expect(u2Devices, isEmpty);
      expect(
        await deviceRepo.unregisterDevice(
          callerClerkUserId: 'user_fcm_2',
          fcmToken: 'fcm_token_user1_android_00001',
        ),
        isFalse,
      );

      // User 1 can unregister their own device
      expect(
        await deviceRepo.unregisterDevice(
          callerClerkUserId: 'user_fcm_1',
          fcmToken: 'fcm_token_user1_android_00001',
        ),
        isTrue,
      );
    });

    test(
        'FcmService handles token registration, refresh, foreground, background, tap navigation, and sign-out',
        () async {
      final profileRepo = InMemoryProfileRepository();
      final deviceRepo = InMemoryDeviceRepository(
        profileRepository: profileRepo,
      );
      final gateway = MockFcmMessagingGateway(
        initialToken: 'fcm_initial_token_sirtl3b_123456',
      );

      PushNotificationPayload? lastForeground;
      String? navigatedTarget;

      final fcm = FcmService(
        deviceRepository: deviceRepo,
        gateway: gateway,
        platformOverride: 'ios',
        deviceName: 'iPhone 16 Pro',
        onForegroundNotification: (p) => lastForeground = p,
        onNavigateFromNotificationTap: (route, _) => navigatedTarget = route,
      );

      final user = makeUser(
        clerkId: 'user_fcm_live_01',
        email: 'live.player@sirtl3b.ma',
        emailVerified: true,
      );
      await profileRepo.syncAuthenticatedClerkUser(user);

      // 1. Bind user -> registers initial FCM token
      final reg = await fcm.bindAuthenticatedUser(user);
      expect(reg, isNotNull);
      expect(fcm.activeToken, equals('fcm_initial_token_sirtl3b_123456'));
      expect(reg!.platform, equals('ios'));

      // 2. Token refresh -> rotates to new token and deactivates previous token
      gateway.simulateTokenRefresh('fcm_refreshed_token_sirtl3b_999999');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(fcm.activeToken, equals('fcm_refreshed_token_sirtl3b_999999'));
      final devices = await deviceRepo.listMyDevices(
        callerClerkUserId: 'user_fcm_live_01',
      );
      expect(devices.where((d) => d.isActive).length, equals(1));
      expect(devices.where((d) => !d.isActive).length, equals(1));

      // 3. Foreground notification
      final fgPayload = PushNotificationPayload(
        messageId: 'msg_fg_1',
        title: 'Booking confirmed',
        body: 'Atlas Football confirmed your 20:00 match.',
        data: const {'type': 'booking_confirmed', 'booking_id': 'b19'},
        receivedAt: DateTime.utc(2026, 12, 14, 18, 0),
      );
      gateway.simulateForegroundNotification(fgPayload);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(lastForeground?.messageId, equals('msg_fg_1'));
      expect(fcm.foregroundNotifications.length, equals(1));

      // 4. Background notification
      final bgPayload = PushNotificationPayload(
        messageId: 'msg_bg_1',
        title: 'Match reminder',
        body: 'Kick-off in 60 minutes. Your QR + PIN pass is open.',
        data: const {'type': 'booking_reminder', 'booking_id': 'b19'},
        receivedAt: DateTime.utc(2026, 12, 14, 19, 0),
      );
      await fcm.handleBackgroundPayload(bgPayload);
      expect(fcm.backgroundNotifications.length, equals(1));

      // 5. Notification tap deep-link routing
      gateway.simulateNotificationTap(fgPayload);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(navigatedTarget, equals('bookings'));

      final disputeTap = PushNotificationPayload(
        messageId: 'msg_tap_2',
        title: 'Dispute update',
        body: 'Your attendance dispute was accepted.',
        data: const {'type': 'booking_no_show_dispute_resolved'},
        receivedAt: DateTime.utc(2026, 12, 14, 20, 0),
      );
      gateway.simulateNotificationTap(disputeTap);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(navigatedTarget, equals('disputes'));

      // 6. Sign-out deactivates active device token
      await fcm.unbindOnSignOut(user);
      expect(fcm.activeToken, isNull);
      final afterSignOut = await deviceRepo.listMyDevices(
        callerClerkUserId: 'user_fcm_live_01',
      );
      expect(afterSignOut.every((d) => !d.isActive), isTrue);

      fcm.dispose();
    });
  });
}
