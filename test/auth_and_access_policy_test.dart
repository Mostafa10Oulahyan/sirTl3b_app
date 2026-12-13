import 'package:flutter_test/flutter_test.dart';
import 'package:sirtl3b_app/core/auth/clerk_auth_service.dart';
import 'package:sirtl3b_app/core/env/env.dart';

void main() {
  setUp(() {
    Env.loadForTest();
  });

  group('E.164 Phone Normalization', () {
    test('normalizes Moroccan local and international numbers to E.164', () {
      expect(
        ClerkPhoneValidator.normalizeE164('06 12 34 56 78'),
        equals('+212612345678'),
      );
      expect(
        ClerkPhoneValidator.normalizeE164('661-23-45-78'),
        equals('+212661234578'),
      );
      expect(
        ClerkPhoneValidator.normalizeE164('00212712345678'),
        equals('+212712345678'),
      );
      expect(
        ClerkPhoneValidator.normalizeE164('+33 6 12 34 56 78'),
        equals('+33612345678'),
      );
      expect(
        ClerkPhoneValidator.normalizeE164('+14155552671'),
        equals('+14155552671'),
      );
      expect(ClerkPhoneValidator.normalizeE164('abc123'), isNull);
      expect(ClerkPhoneValidator.normalizeE164('123'), isNull);
    });
  });

  group('2x2 Account Access Policy', () {
    test('enforces all four combinations of email and phone verification', () {
      // Email verified = Yes, Phone verified = No -> Allowed
      expect(
        ClerkAccessPolicy.canAccessProtectedApp(
          emailVerified: true,
          phoneVerified: false,
        ),
        isTrue,
      );

      // Email verified = No, Phone verified = Yes -> Allowed
      expect(
        ClerkAccessPolicy.canAccessProtectedApp(
          emailVerified: false,
          phoneVerified: true,
        ),
        isTrue,
      );

      // Email verified = Yes, Phone verified = Yes -> Allowed
      expect(
        ClerkAccessPolicy.canAccessProtectedApp(
          emailVerified: true,
          phoneVerified: true,
        ),
        isTrue,
      );

      // Email verified = No, Phone verified = No -> Denied
      expect(
        ClerkAccessPolicy.canAccessProtectedApp(
          emailVerified: false,
          phoneVerified: false,
        ),
        isFalse,
      );

      // Inactive account is always denied even if verified
      expect(
        ClerkAccessPolicy.canAccessProtectedApp(
          emailVerified: true,
          phoneVerified: true,
          isActive: false,
        ),
        isFalse,
      );
    });
  });

  group('Clerk Authentication Flows', () {
    test('email registration denies access until email OR phone is verified',
        () async {
      var now = DateTime.utc(2026, 12, 13, 12, 0, 0);
      final auth = ClerkAuthService(
        backend: MockClerkAuthBackend(clock: () => now, testOtpCode: '654321'),
      );
      await auth.initialize();

      // 1. Register with email + password -> neither email nor phone verified yet
      final registered = await auth.registerWithEmailPassword(
        email: 'amine@sirtl3b.ma',
        password: 'StrongPassword123!',
        displayName: 'Amine Rahimi',
      );
      expect(registered.emailVerified, isFalse);
      expect(registered.phoneVerified, isFalse);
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

      // 2. Request and verify email OTP -> access becomes allowed (Email=Yes, Phone=No)
      await auth.requestEmailVerification(email: 'amine@sirtl3b.ma');
      final verified = await auth.verifyEmailOtp(
        code: '654321',
        email: 'amine@sirtl3b.ma',
      );
      expect(verified.emailVerified, isTrue);
      expect(verified.phoneVerified, isFalse);
      expect(auth.canAccessProtectedApp, isTrue);
      expect(auth.requireVerifiedAccess().clerkUserId, equals(registered.clerkUserId));

      // 3. Add and verify phone number on the SAME Clerk identity (Email=Yes, Phone=Yes)
      await auth.requestPhoneOtp(phoneNumber: '0661234578');
      final bothVerified = await auth.verifyPhoneOtp(
        phoneNumber: '+212661234578',
        code: '654321',
      );
      expect(bothVerified.clerkUserId, equals(registered.clerkUserId));
      expect(bothVerified.emailVerified, isTrue);
      expect(bothVerified.phoneVerified, isTrue);
      expect(bothVerified.phoneNumber, equals('+212661234578'));
      expect(auth.canAccessProtectedApp, isTrue);
    });

    test('phone-only OTP verification grants access without requiring email',
        () async {
      final auth = ClerkAuthService(
        backend: MockClerkAuthBackend(testOtpCode: '112233'),
      );
      await auth.initialize();

      await auth.requestPhoneOtp(phoneNumber: '+212612345678');
      final user = await auth.verifyPhoneOtp(
        phoneNumber: '+212612345678',
        code: '112233',
      );
      expect(user.emailVerified, isFalse);
      expect(user.phoneVerified, isTrue);
      expect(auth.canAccessProtectedApp, isTrue);
      final jwt = await auth.getSessionToken();
      expect(jwt, isNotNull);
      expect(jwt!.split('.').length, equals(3));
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
    });

    test('never auto-merges accounts based on matching unverified contact details',
        () async {
      var now = DateTime.utc(2026, 12, 13, 14, 0, 0);
      final backend = MockClerkAuthBackend(
        clock: () => now,
        testOtpCode: '998877',
      );
      final auth = ClerkAuthService(backend: backend);
      await auth.initialize();

      // User A registers with an UNVERIFIED phone number +212699001122 and signs out
      final userA = await auth.registerWithEmailPassword(
        email: 'user.a@sirtl3b.ma',
        password: 'Password123!',
        phoneNumber: '+212699001122',
      );
      expect(userA.phoneVerified, isFalse);
      await auth.signOut();

      // User B verifies +212699001122 directly via Phone OTP -> MUST get a distinct Clerk identity!
      await auth.requestPhoneOtp(phoneNumber: '+212699001122');
      final userB = await auth.verifyPhoneOtp(
        phoneNumber: '+212699001122',
        code: '998877',
      );
      expect(userB.clerkUserId, isNot(equals(userA.clerkUserId)));
      expect(userB.phoneVerified, isTrue);

      // User A now cannot claim User B's verified phone number
      await auth.signOut();
      await auth.signInWithEmailPassword(
        email: 'user.a@sirtl3b.ma',
        password: 'Password123!',
      );
      expect(
        () => auth.requestPhoneOtp(phoneNumber: '+212699001122'),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.duplicatePhone,
          ),
        ),
      );
    });

    test('handles invalid OTP, max attempts lockout, expired OTP, and resend limits',
        () async {
      var now = DateTime.utc(2026, 12, 13, 15, 0, 0);
      final auth = ClerkAuthService(
        backend: MockClerkAuthBackend(
          clock: () => now,
          testOtpCode: '482913',
          otpTtl: const Duration(minutes: 5),
          resendCooldown: const Duration(seconds: 60),
          maxResendsPerHour: 3,
          maxVerifyAttempts: 3,
        ),
      );
      await auth.initialize();

      await auth.requestPhoneOtp(phoneNumber: '+212655443322');

      // Resend immediately within 60s cooldown -> rateLimited
      await expectLater(
        auth.requestPhoneOtp(phoneNumber: '+212655443322'),
        throwsA(
          isA<ClerkAuthException>()
              .having((e) => e.code, 'code', ClerkAuthErrorCode.rateLimited)
              .having((e) => e.retryAfterSeconds, 'retryAfter', isNotNull),
        ),
      );

      // Invalid OTP attempt 1 & 2
      await expectLater(
        auth.verifyPhoneOtp(phoneNumber: '+212655443322', code: '000000'),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.invalidOtp,
          ),
        ),
      );
      await expectLater(
        auth.verifyPhoneOtp(phoneNumber: '+212655443322', code: '111111'),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.invalidOtp,
          ),
        ),
      );

      // 3rd wrong attempt locks the OTP
      await expectLater(
        auth.verifyPhoneOtp(phoneNumber: '+212655443322', code: '222222'),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.otpLocked,
          ),
        ),
      );

      // Advance past cooldown -> request 2nd code -> advance past 5-min TTL -> expiredOtp
      now = now.add(const Duration(seconds: 65));
      await auth.requestPhoneOtp(phoneNumber: '+212655443322');
      now = now.add(const Duration(minutes: 6));
      await expectLater(
        auth.verifyPhoneOtp(phoneNumber: '+212655443322', code: '482913'),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.expiredOtp,
          ),
        ),
      );

      // Request 3rd code (hits hourly limit of 3) -> 4th request within same hour throws rateLimited
      await auth.requestPhoneOtp(phoneNumber: '+212655443322');
      now = now.add(const Duration(seconds: 65));
      await expectLater(
        auth.requestPhoneOtp(phoneNumber: '+212655443322'),
        throwsA(
          isA<ClerkAuthException>().having(
            (e) => e.code,
            'code',
            ClerkAuthErrorCode.rateLimited,
          ),
        ),
      );
    });

    test('handles session expiration and logout cleanly', () async {
      var now = DateTime.utc(2026, 12, 13, 16, 0, 0);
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
  });
}
