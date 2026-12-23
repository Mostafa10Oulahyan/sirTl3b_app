import 'package:flutter_test/flutter_test.dart';
import 'package:sirtl3b_app/core/auth/clerk_auth_service.dart';
import 'package:sirtl3b_app/core/auth/clerk_platform_http_service.dart';
import 'package:sirtl3b_app/core/env/env.dart';
import 'package:sirtl3b_app/data/models.dart';
import 'package:sirtl3b_app/state/app_store.dart';

void main() {
  setUp(() {
    Env.loadForTest();
  });

  group('Email-Only Account Access Policy', () {
    test('allows access only when account is active and Clerk email is verified',
        () {
      expect(
        ClerkAccessPolicy.canAccessProtectedApp(emailVerified: true),
        isTrue,
      );
      expect(
        ClerkAccessPolicy.canAccessProtectedApp(emailVerified: false),
        isFalse,
      );
      expect(
        ClerkAccessPolicy.canAccessProtectedApp(
          emailVerified: true,
          isActive: false,
        ),
        isFalse,
      );
    });
  });

  group('Clerk Email/Password, Email Verification & Google OAuth Flows', () {
    test(
        'email/password registration denies protected access until Clerk email is verified, then allows access without any phone number',
        () async {
      final now = DateTime.utc(2026, 12, 14, 12, 0, 0);
      final auth = ClerkAuthService(
        backend: MockClerkAuthBackend(
          clock: () => now,
          testEmailCode: '654321',
        ),
      );
      await auth.initialize();

      // 1. Register with email + password -> email unverified yet
      final registered = await auth.registerWithEmailPassword(
        email: 'amine@sirtl3b.ma',
        password: 'StrongPassword123!',
        displayName: 'Amine Rahimi',
      );
      expect(registered.emailVerified, isFalse);
      expect(auth.isSignedIn, isTrue);
      expect(auth.canAccessProtectedApp, isFalse);
      expect(
        () => auth.requireVerifiedAccess(),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.verificationRequired,
          ),
        ),
      );

      // 2. Request and verify Clerk email code -> protected access allowed without any phone number
      await auth.requestEmailVerification(email: 'amine@sirtl3b.ma');
      final verified = await auth.verifyEmailCode(
        code: '654321',
        email: 'amine@sirtl3b.ma',
      );
      expect(verified.emailVerified, isTrue);
      expect(auth.canAccessProtectedApp, isTrue);
      expect(
        auth.requireVerifiedAccess().clerkUserId,
        equals(registered.clerkUserId),
      );

      // 3. Sign out and sign back in with Email/Password -> verified access preserved
      await auth.signOut();
      expect(auth.isSignedIn, isFalse);

      final signedIn = await auth.signInWithEmailPassword(
        email: 'amine@sirtl3b.ma',
        password: 'StrongPassword123!',
      );
      expect(signedIn.clerkUserId, equals(registered.clerkUserId));
      expect(signedIn.emailVerified, isTrue);
      expect(auth.canAccessProtectedApp, isTrue);
    });

    test('Google OAuth flow creates verified email session and grants access',
        () async {
      final auth = ClerkAuthService(backend: MockClerkAuthBackend());
      await auth.initialize();

      final user = await auth.signInWithGoogle(
        mockEmail: 'karim.player@gmail.com',
        mockDisplayName: 'Karim El Mansouri',
      );
      expect(user.email, equals('karim.player@gmail.com'));
      expect(user.emailVerified, isTrue);
      expect(auth.canAccessProtectedApp, isTrue);

      final jwt = await auth.getSessionToken();
      expect(jwt, isNotNull);
      expect(jwt!.split('.').length, equals(3));
    });

    test('never auto-merges unverified email accounts into another Clerk identity',
        () async {
      final now = DateTime.utc(2026, 12, 14, 14, 0, 0);
      final auth = ClerkAuthService(
        backend: MockClerkAuthBackend(
          clock: () => now,
          testEmailCode: '998877',
        ),
      );
      await auth.initialize();

      // Account A registers with an unverified email and signs out
      final userA = await auth.registerWithEmailPassword(
        email: 'shared@sirtl3b.ma',
        password: 'Password123!',
      );
      expect(userA.emailVerified, isFalse);
      await auth.signOut();

      // Account B signs in via verified Google OAuth with the same email -> gets a distinct Clerk user ID
      final userB = await auth.signInWithGoogle(
        mockEmail: 'shared@sirtl3b.ma',
        mockDisplayName: 'Verified Google User',
      );
      expect(userB.clerkUserId, isNot(equals(userA.clerkUserId)));
      expect(userB.emailVerified, isTrue);
    });

    test(
        'handles invalid email verification code, max attempts lockout, expiration, and resend limits',
        () async {
      var now = DateTime.utc(2026, 12, 14, 15, 0, 0);
      final auth = ClerkAuthService(
        backend: MockClerkAuthBackend(
          clock: () => now,
          testEmailCode: '482913',
          verificationCodeTtl: const Duration(minutes: 5),
          resendCooldown: const Duration(seconds: 60),
          maxResendsPerHour: 3,
          maxVerifyAttempts: 3,
        ),
      );
      await auth.initialize();

      await auth.registerWithEmailPassword(
        email: 'verify.limits@sirtl3b.ma',
        password: 'Password123!',
      );
      await auth.requestEmailVerification(email: 'verify.limits@sirtl3b.ma');

      // Resend immediately within 60s cooldown -> rateLimited
      await expectLater(
        auth.requestEmailVerification(email: 'verify.limits@sirtl3b.ma'),
        throwsA(
          isA<ClerkAuthException>()
              .having((e) => e.code, 'code', ClerkAuthErrorCode.rateLimited)
              .having((e) => e.retryAfterSeconds, 'retryAfter', isNotNull),
        ),
      );

      // Wrong email code attempt 1 & 2
      await expectLater(
        auth.verifyEmailCode(
          email: 'verify.limits@sirtl3b.ma',
          code: '000000',
        ),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.invalidVerificationCode,
          ),
        ),
      );
      await expectLater(
        auth.verifyEmailCode(
          email: 'verify.limits@sirtl3b.ma',
          code: '111111',
        ),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.invalidVerificationCode,
          ),
        ),
      );

      // 3rd wrong attempt locks the verification code
      await expectLater(
        auth.verifyEmailCode(
          email: 'verify.limits@sirtl3b.ma',
          code: '222222',
        ),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.verificationLocked,
          ),
        ),
      );

      // Advance past cooldown -> request 2nd code -> advance past 5-min TTL -> expiredVerificationCode
      now = now.add(const Duration(seconds: 65));
      await auth.requestEmailVerification(email: 'verify.limits@sirtl3b.ma');
      now = now.add(const Duration(minutes: 6));
      await expectLater(
        auth.verifyEmailCode(
          email: 'verify.limits@sirtl3b.ma',
          code: '482913',
        ),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.expiredVerificationCode,
          ),
        ),
      );

      // Request 3rd code (hits hourly limit of 3) -> 4th request within same hour throws rateLimited
      await auth.requestEmailVerification(email: 'verify.limits@sirtl3b.ma');
      now = now.add(const Duration(seconds: 65));
      await expectLater(
        auth.requestEmailVerification(email: 'verify.limits@sirtl3b.ma'),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.rateLimited,
          ),
        ),
      );
    });

    test('booking and walk-in reservations succeed without any phone number',
        () {
      final store = AppStore();
      expect(store.profile.canAccessApp, isTrue);

      final pitch = store.pitches.first;
      final date = store.bookings.first.date;
      final freeSlot = store
          .slotsFor(pitch.id, date)
          .firstWhere((t) => store.slotState(pitch.id, date, t) == SlotState.available);

      final booking = store.createBooking(
        pitchId: pitch.id,
        date: date,
        time: freeSlot,
        duration: 60,
        price: pitch.price,
        name: 'Youssef Benali',
      );
      expect(booking.customer.name, equals('Youssef Benali'));
      expect(booking.customer.email, equals(store.profile.email));

      final nextFreeSlot = store
          .slotsFor(pitch.id, date)
          .firstWhere((t) => store.slotState(pitch.id, date, t) == SlotState.available);
      final walkIn = store.addWalkIn(
        pitchId: pitch.id,
        date: date,
        time: nextFreeSlot,
        duration: 60,
        price: pitch.price,
        name: 'FC Maarif Walk-In',
        paid: true,
        actor: Role.staff,
      );
      expect(walkIn.status, equals(BookingStatus.checkedIn));
      expect(walkIn.customer.name, equals('FC Maarif Walk-In'));
    });

    test('handles session expiration and logout cleanly', () async {
      var now = DateTime.utc(2026, 12, 14, 16, 0, 0);
      final auth = ClerkAuthService(
        backend: MockClerkAuthBackend(
          clock: () => now,
          sessionTtl: const Duration(minutes: 30),
        ),
      );
      await auth.initialize();

      await auth.signInWithGoogle(mockEmail: 'session.test@sirtl3b.ma');
      expect(auth.isSignedIn, isTrue);
      expect(await auth.getSessionToken(), isNotNull);

      // Advance clock past sessionTtl -> session expires
      now = now.add(const Duration(minutes: 31));
      expect(auth.isSignedIn, isFalse);
      expect(await auth.getSessionToken(), isNull);
      expect(
        () => auth.requireVerifiedAccess(),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.sessionExpired,
          ),
        ),
      );

      // Sign in again and explicitly sign out
      await auth.signInWithGoogle(mockEmail: 'session.test@sirtl3b.ma');
      expect(auth.isSignedIn, isTrue);
      await auth.signOut();
      expect(auth.isSignedIn, isFalse);
      expect(await auth.getSessionToken(), isNull);
    });

    test('Env derives Clerk Frontend API domain and supports NEXT_PUBLIC fallback', () {
      // base64("example.clerk.accounts.dev$") = "ZXhhbXBsZS5jbGVyay5hY2NvdW50cy5kZXYk"
      const syntheticKey = 'pk_test_ZXhhbXBsZS5jbGVyay5hY2NvdW50cy5kZXYk';
      expect(
        Env.clerkDomainFromPublishableKey(syntheticKey),
        'example.clerk.accounts.dev',
      );

      Env.loadForTest({'NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY': syntheticKey});
      expect(Env.clerkPublishableKey, syntheticKey);
      expect(Env.clerkFrontendApiDomain, 'example.clerk.accounts.dev');
      expect(Env.hasClerkConfig, isTrue);

      // Restore clean test env
      Env.loadForTest();
    });

    test('Production AppStore starts with zero static data and enforces role authorization', () {
      final prodStore = AppStore(useMockData: false);

      expect(prodStore.isProductionMode, isTrue);
      expect(prodStore.pitches, isEmpty);
      expect(prodStore.bookings, isEmpty);
      expect(prodStore.tenants, isEmpty);
      expect(prodStore.staff, isEmpty);
      expect(prodStore.notices, isEmpty);
      expect(prodStore.activity, isEmpty);

      // Every authenticated user has Player access; Owner, Staff, and Super Admin
      // are strictly denied until verified from Supabase (`tenant_members` / `platform_admins`).
      expect(prodStore.canAccessRole(Role.player), isTrue);
      expect(prodStore.canAccessRole(Role.owner), isFalse);
      expect(prodStore.canAccessRole(Role.staff), isFalse);
      expect(prodStore.canAccessRole(Role.admin), isFalse);

      // Attempting to switch to Super Admin must be rejected.
      prodStore.setRole(Role.admin);
      expect(prodStore.role, Role.player);
    });

    test('ClerkPlatformHttpService prevents Origin + Authorization conflict on Web while preserving Native headers', () {
      final webHttp = ClerkPlatformHttpService(isWebOverride: true);
      final nativeHttp = ClerkPlatformHttpService(isWebOverride: false);

      final rawHeaders = <String, String>{
        'Accept': 'application/json',
        'Authorization': 'eyJ_client_token',
        'clerk-api-version': '2025-11-10',
        'x-flutter-sdk-version': '0.0.18-beta',
        'x-mobile': '1',
      };

      final webHeaders = webHttp.sanitizeHeadersForPlatform(rawHeaders);
      expect(webHeaders.containsKey('Authorization'), isFalse);
      expect(webHeaders.containsKey('clerk-api-version'), isFalse);
      expect(webHeaders.containsKey('x-mobile'), isFalse);
      expect(webHeaders['Accept'], 'application/json');

      final nativeHeaders = nativeHttp.sanitizeHeadersForPlatform(rawHeaders);
      expect(nativeHeaders['Authorization'], 'eyJ_client_token');

      final sdkUri = Uri.parse(
        'https://example.clerk.accounts.dev/v1/client/sign_ins?_is_native=true&_clerk_js_version=4.70.0',
      );
      final rewrittenWeb = webHttp.rewriteUriForPlatform(
        sdkUri,
        devBrowserToken: 'dvb_jwt_123',
      );
      expect(rewrittenWeb.queryParameters.containsKey('_is_native'), isFalse);
      expect(
        rewrittenWeb.queryParameters['_clerk_js_version'],
        ClerkPlatformHttpService.clerkCore3JsVersion,
      );
      expect(rewrittenWeb.queryParameters['__clerk_db_jwt'], 'dvb_jwt_123');

      final untouchedNative = nativeHttp.rewriteUriForPlatform(sdkUri);
      expect(untouchedNative.queryParameters['_is_native'], 'true');
    });

    test(
        'password recovery sends reset code, updates password, activates session, and rejects old password',
        () async {
      final now = DateTime.utc(2026, 12, 19, 18, 0, 0);
      final auth = ClerkAuthService(
        backend: MockClerkAuthBackend(
          clock: () => now,
          testEmailCode: '739104',
        ),
      );
      await auth.initialize();

      // Register and verify account, then sign out.
      final created = await auth.registerWithEmailPassword(
        email: 'recover@sirtl3b.ma',
        password: 'InitialPassword123!',
      );
      await auth.requestEmailVerification(email: 'recover@sirtl3b.ma');
      await auth.verifyEmailCode(
        code: '739104',
        email: 'recover@sirtl3b.ma',
      );
      await auth.signOut();
      expect(auth.isSignedIn, isFalse);

      // Request password reset and confirm with 6-digit code + new password.
      await auth.requestPasswordReset(email: 'recover@sirtl3b.ma');
      final recovered = await auth.confirmPasswordReset(
        code: '739104',
        newPassword: 'UpdatedSecurePassword2026!',
        email: 'recover@sirtl3b.ma',
      );
      expect(recovered.clerkUserId, equals(created.clerkUserId));
      expect(recovered.emailVerified, isTrue);
      expect(auth.canAccessProtectedApp, isTrue);

      // Sign out and verify old password fails while new password succeeds.
      await auth.signOut();
      await expectLater(
        auth.signInWithEmailPassword(
          email: 'recover@sirtl3b.ma',
          password: 'InitialPassword123!',
        ),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.invalidCredentials,
          ),
        ),
      );

      final reSignedIn = await auth.signInWithEmailPassword(
        email: 'recover@sirtl3b.ma',
        password: 'UpdatedSecurePassword2026!',
      );
      expect(reSignedIn.clerkUserId, equals(created.clerkUserId));
      expect(auth.canAccessProtectedApp, isTrue);
    });

    test('Env loads MAPTILER_API_KEY and builds MapTiler Streets v4 style URL', () {
      Env.loadForTest({'MAPTILER_API_KEY': 'test_maptiler_key_123'});
      expect(Env.hasMapTilerConfig, isTrue);
      expect(Env.maptilerApiKey, 'test_maptiler_key_123');
      expect(
        Env.maptilerStyleUrl,
        'https://api.maptiler.com/maps/streets-v4/style.json?key=test_maptiler_key_123',
      );

      // Placeholder key is treated as unconfigured
      Env.loadForTest({'MAPTILER_API_KEY': 'YOUR_MAPTILER_API_KEY'});
      expect(Env.hasMapTilerConfig, isFalse);
      expect(Env.maptilerStyleUrl, isEmpty);

      Env.loadForTest();
    });
  });
}
