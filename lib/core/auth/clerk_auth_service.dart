import 'dart:async';
import 'dart:convert';
import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:flutter/foundation.dart';
import '../env/env.dart';

/// International E.164 phone utilities supporting Morocco (`+212`) and global numbers.
class ClerkPhoneValidator {
  ClerkPhoneValidator._();

  static final RegExp _stripChars = RegExp(r'[\s\-\.\(\)]');
  static final RegExp _e164Regex = RegExp(r'^\+[1-9][0-9]{7,14}$');
  static final RegExp _maLocalWithZero = RegExp(r'^0[5-9][0-9]{8}$');
  static final RegExp _maLocalNineDigits = RegExp(r'^[5-9][0-9]{8}$');
  static final RegExp _maNoPlus = RegExp(r'^212[5-9][0-9]{8}$');
  static final RegExp _doubleZeroPrefix = RegExp(r'^00[1-9][0-9]{6,13}$');

  /// Normalizes Moroccan local numbers (`0612345678`, `612345678`, `00212612345678`)
  /// and international numbers (`+33612345678`, `+14155552671`) into canonical E.164.
  /// Returns `null` if invalid.
  static String? normalizeE164(String raw, {String defaultCountryCode = '+212'}) {
    var cleaned = raw.trim().replaceAll(_stripChars, '');
    if (cleaned.isEmpty) return null;

    if (_doubleZeroPrefix.hasMatch(cleaned)) {
      cleaned = '+${cleaned.substring(2)}';
    } else if (_maNoPlus.hasMatch(cleaned)) {
      cleaned = '+$cleaned';
    } else if (_maLocalWithZero.hasMatch(cleaned)) {
      cleaned = '$defaultCountryCode${cleaned.substring(1)}';
    } else if (_maLocalNineDigits.hasMatch(cleaned)) {
      cleaned = '$defaultCountryCode$cleaned';
    } else if (!cleaned.startsWith('+') && defaultCountryCode.startsWith('+')) {
      final candidate = '$defaultCountryCode$cleaned';
      if (_e164Regex.hasMatch(candidate)) {
        cleaned = candidate;
      }
    }

    return _e164Regex.hasMatch(cleaned) ? cleaned : null;
  }

  static bool isValidE164(String raw) => normalizeE164(raw) != null;
}

/// Canonical SIR TL3B 2x2 Account Access Policy:
///
/// | Email verified | Phone verified | Access  |
/// |----------------|----------------|---------|
/// | Yes            | No             | Allowed |
/// | No             | Yes            | Allowed |
/// | Yes            | Yes            | Allowed |
/// | No             | No             | Denied  |
class ClerkAccessPolicy {
  ClerkAccessPolicy._();

  static bool canAccessProtectedApp({
    required bool emailVerified,
    required bool phoneVerified,
    bool isActive = true,
  }) {
    if (!isActive) return false;
    return emailVerified || phoneVerified;
  }
}

enum ClerkAuthErrorCode {
  invalidEmail,
  weakPassword,
  invalidPhone,
  duplicateEmail,
  duplicatePhone,
  invalidCredentials,
  invalidOtp,
  expiredOtp,
  otpLocked,
  rateLimited,
  sessionExpired,
  notAuthenticated,
  verificationRequired,
  providerError,
}

class ClerkAuthException implements Exception {
  const ClerkAuthException(
    this.code,
    this.message, {
    this.retryAfterSeconds,
    this.attemptsRemaining,
  });

  final ClerkAuthErrorCode code;
  final String message;
  final int? retryAfterSeconds;
  final int? attemptsRemaining;

  @override
  String toString() => 'ClerkAuthException(${code.name}: $message)';
}

@immutable
class ClerkAuthUser {
  const ClerkAuthUser({
    required this.clerkUserId,
    this.displayName,
    this.username,
    this.email,
    this.emailVerified = false,
    this.emailVerifiedAt,
    this.phoneNumber,
    this.phoneVerified = false,
    this.phoneVerifiedAt,
    this.avatarUrl,
    required this.sessionExpiresAt,
  });

  final String clerkUserId;
  final String? displayName;
  final String? username;
  final String? email;
  final bool emailVerified;
  final DateTime? emailVerifiedAt;
  final String? phoneNumber;
  final bool phoneVerified;
  final DateTime? phoneVerifiedAt;
  final String? avatarUrl;
  final DateTime sessionExpiresAt;

  bool get canAccessApp => ClerkAccessPolicy.canAccessProtectedApp(
        emailVerified: emailVerified,
        phoneVerified: phoneVerified,
      );

  ClerkAuthUser copyWith({
    String? displayName,
    String? username,
    String? email,
    bool? emailVerified,
    DateTime? emailVerifiedAt,
    String? phoneNumber,
    bool? phoneVerified,
    DateTime? phoneVerifiedAt,
    String? avatarUrl,
    DateTime? sessionExpiresAt,
  }) {
    return ClerkAuthUser(
      clerkUserId: clerkUserId,
      displayName: displayName ?? this.displayName,
      username: username ?? this.username,
      email: email ?? this.email,
      emailVerified: emailVerified ?? this.emailVerified,
      emailVerifiedAt: emailVerifiedAt ?? this.emailVerifiedAt,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      phoneVerified: phoneVerified ?? this.phoneVerified,
      phoneVerifiedAt: phoneVerifiedAt ?? this.phoneVerifiedAt,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      sessionExpiresAt: sessionExpiresAt ?? this.sessionExpiresAt,
    );
  }
}

/// Cross-platform in-memory [clerk.Persistor] compatible with iOS, Android, Web, and CI tests.
class InMemoryClerkPersistor implements clerk.Persistor {
  final Map<String, dynamic> _store = <String, dynamic>{};

  @override
  Future<void> initialize() async {}

  @override
  void terminate() => _store.clear();

  @override
  FutureOr<T?> read<T>(String key) => _store[key] as T?;

  @override
  FutureOr<void> write<T>(String key, T value) {
    _store[key] = value;
  }

  @override
  FutureOr<void> delete(String key) {
    _store.remove(key);
  }
}

/// Pluggable Clerk backend contract.
///
/// - Production (`Env.hasClerkConfig && !Env.useMockData`): [LiveClerkSdkBackend] communicates
///   directly with Clerk Frontend API (`package:clerk_auth`). Clerk generates/validates all OTPs
///   and dispatches SMS via Svix `sms.created` -> `clerk-webhook` -> Twilio.
/// - Local dev / automated tests: [MockClerkAuthBackend] simulates Clerk deterministically in memory
///   without sending real SMS messages.
abstract class ClerkAuthBackend {
  ClerkAuthUser? get currentUser;

  Future<void> initialize();
  void dispose();

  Future<ClerkAuthUser> registerWithEmailPassword({
    required String email,
    required String password,
    String? displayName,
    String? username,
    String? phoneNumber,
  });

  Future<ClerkAuthUser> signInWithEmailPassword({
    required String email,
    required String password,
  });

  Future<void> requestEmailVerification({String? email});

  Future<ClerkAuthUser> verifyEmailOtp({
    required String code,
    String? email,
  });

  Future<ClerkAuthUser> signInWithGoogle({
    String? idToken,
    String? mockEmail,
    String? mockDisplayName,
  });

  Future<void> requestPhoneOtp({
    required String phoneNumber,
  });

  Future<ClerkAuthUser> verifyPhoneOtp({
    required String phoneNumber,
    required String code,
  });

  Future<String?> getSessionToken();

  Future<void> signOut();
}

/// Live Clerk SDK backend wrapping `package:clerk_auth/clerk_auth.dart`.
class LiveClerkSdkBackend implements ClerkAuthBackend {
  LiveClerkSdkBackend({
    required String publishableKey,
    clerk.Persistor? persistor,
  }) : _auth = clerk.Auth(
          config: clerk.AuthConfig(
            publishableKey: publishableKey,
            persistor: persistor ?? InMemoryClerkPersistor(),
            clientRefreshPeriod: Duration.zero,
            telemetryPeriod: Duration.zero,
          ),
        );

  final clerk.Auth _auth;
  ClerkAuthUser? _cachedUser;

  @override
  ClerkAuthUser? get currentUser => _cachedUser;

  @override
  Future<void> initialize() async {
    await _auth.initialize();
    _syncCachedUser();
  }

  @override
  void dispose() {
    _auth.terminate();
  }

  void _syncCachedUser() {
    final u = _auth.user;
    if (u == null) {
      _cachedUser = null;
      return;
    }

    final emails = u.emailAddresses ?? const <clerk.Email>[];
    final verifiedEmailObj =
        emails.where((e) => e.isVerified).firstOrNull ?? emails.firstOrNull;
    final phones = u.phoneNumbers ?? const <clerk.PhoneNumber>[];
    final verifiedPhoneObj =
        phones.where((p) => p.isVerified).firstOrNull ?? phones.firstOrNull;

    final now = DateTime.now().toUtc();
    _cachedUser = ClerkAuthUser(
      clerkUserId: u.id,
      displayName: u.hasName ? u.name : u.username,
      username: u.username,
      email: verifiedEmailObj?.identifier ?? u.email,
      emailVerified: emails.any((e) => e.isVerified),
      emailVerifiedAt: emails.any((e) => e.isVerified) ? u.updatedAt : null,
      phoneNumber: verifiedPhoneObj?.identifier ?? u.phoneNumber,
      phoneVerified: phones.any((p) => p.isVerified),
      phoneVerifiedAt: phones.any((p) => p.isVerified) ? u.updatedAt : null,
      avatarUrl: u.imageUrl ?? u.profileImageUrl,
      sessionExpiresAt: now.add(const Duration(hours: 24)),
    );
  }

  Never _mapClerkError(Object error) {
    if (error is ClerkAuthException) throw error;
    if (error is clerk.ClerkError) {
      final msg = error.message.toLowerCase();
      if (msg.contains('expired')) {
        throw ClerkAuthException(ClerkAuthErrorCode.expiredOtp, error.message);
      }
      if (msg.contains('too many') || msg.contains('rate')) {
        throw ClerkAuthException(ClerkAuthErrorCode.rateLimited, error.message);
      }
      if (msg.contains('code') || msg.contains('incorrect')) {
        throw ClerkAuthException(ClerkAuthErrorCode.invalidOtp, error.message);
      }
      if (msg.contains('taken') || msg.contains('exists')) {
        throw ClerkAuthException(
          msg.contains('phone')
              ? ClerkAuthErrorCode.duplicatePhone
              : ClerkAuthErrorCode.duplicateEmail,
          error.message,
        );
      }
      if (msg.contains('password') || msg.contains('identifier')) {
        throw ClerkAuthException(
          ClerkAuthErrorCode.invalidCredentials,
          error.message,
        );
      }
      throw ClerkAuthException(ClerkAuthErrorCode.providerError, error.message);
    }
    throw ClerkAuthException(
      ClerkAuthErrorCode.providerError,
      error.toString(),
    );
  }

  @override
  Future<ClerkAuthUser> registerWithEmailPassword({
    required String email,
    required String password,
    String? displayName,
    String? username,
    String? phoneNumber,
  }) async {
    final normalizedPhone = phoneNumber != null && phoneNumber.trim().isNotEmpty
        ? ClerkPhoneValidator.normalizeE164(
            phoneNumber,
            defaultCountryCode: Env.defaultPhoneCountryCode,
          )
        : null;
    if (phoneNumber != null &&
        phoneNumber.trim().isNotEmpty &&
        normalizedPhone == null) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidPhone,
        'Phone number must be in valid E.164 format (e.g. +212612345678).',
      );
    }

    final parts = (displayName ?? '').trim().split(RegExp(r'\s+'));
    final firstName = parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : null;
    final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : null;

    try {
      await _auth.attemptSignUp(
        strategy: clerk.Strategy.password,
        emailAddress: email.trim().toLowerCase(),
        password: password,
        passwordConfirmation: password,
        firstName: firstName,
        lastName: lastName,
        username: username?.trim(),
        phoneNumber: normalizedPhone,
      );
      _syncCachedUser();
      if (_cachedUser != null) return _cachedUser!;

      // Sign-up created pending verification in Clerk (`client.signUp`).
      final su = _auth.signUp;
      return ClerkAuthUser(
        clerkUserId: su?.id ?? 'pending_clerk_signup',
        displayName: displayName?.trim(),
        username: username?.trim(),
        email: email.trim().toLowerCase(),
        emailVerified: false,
        phoneNumber: normalizedPhone,
        phoneVerified: false,
        sessionExpiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );
    } catch (e) {
      _mapClerkError(e);
    }
  }

  @override
  Future<ClerkAuthUser> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    try {
      await _auth.attemptSignIn(
        strategy: clerk.Strategy.password,
        identifier: email.trim().toLowerCase(),
        password: password,
      );
      _syncCachedUser();
      if (_cachedUser == null) {
        throw const ClerkAuthException(
          ClerkAuthErrorCode.invalidCredentials,
          'Unable to complete Clerk email/password sign-in.',
        );
      }
      return _cachedUser!;
    } catch (e) {
      _mapClerkError(e);
    }
  }

  @override
  Future<void> requestEmailVerification({String? email}) async {
    try {
      if (_auth.isSignedIn && email != null && email.trim().isNotEmpty) {
        final clean = email.trim().toLowerCase();
        final existing = _auth.user?.identifierFrom(clean);
        if (existing == null) {
          await _auth.addIdentifyingData(
            clean,
            clerk.IdentifierType.emailAddress,
          );
        }
      } else if (_auth.isSigningUp) {
        await _auth.attemptSignUp(strategy: clerk.Strategy.emailCode);
      } else if (email != null && email.trim().isNotEmpty) {
        await _auth.attemptSignIn(
          strategy: clerk.Strategy.emailCode,
          identifier: email.trim().toLowerCase(),
        );
      }
    } catch (e) {
      _mapClerkError(e);
    }
  }

  @override
  Future<ClerkAuthUser> verifyEmailOtp({
    required String code,
    String? email,
  }) async {
    try {
      final cleanCode = code.trim();
      if (_auth.isSignedIn && email != null) {
        final ident = _auth.user?.identifierFrom(email.trim().toLowerCase());
        if (ident != null) {
          await _auth.verifyIdentifyingData(ident, cleanCode);
        }
      } else if (_auth.isSigningUp) {
        await _auth.attemptSignUp(
          strategy: clerk.Strategy.emailCode,
          code: cleanCode,
        );
      } else {
        await _auth.attemptSignIn(
          strategy: clerk.Strategy.emailCode,
          identifier: email?.trim().toLowerCase(),
          code: cleanCode,
        );
      }
      _syncCachedUser();
      if (_cachedUser == null) {
        throw const ClerkAuthException(
          ClerkAuthErrorCode.invalidOtp,
          'Invalid email verification code.',
        );
      }
      return _cachedUser!;
    } catch (e) {
      _mapClerkError(e);
    }
  }

  @override
  Future<ClerkAuthUser> signInWithGoogle({
    String? idToken,
    String? mockEmail,
    String? mockDisplayName,
  }) async {
    try {
      if (idToken != null && idToken.isNotEmpty) {
        await _auth.idTokenSignIn(
          provider: clerk.IdTokenProvider.google,
          token: idToken,
        );
        if (_auth.signIn?.isTransferable == true ||
            _auth.signUp?.isTransferable == true) {
          await _auth.transfer();
        }
      } else {
        await _auth.oauthSignIn(
          strategy: clerk.Strategy.oauthGoogle,
          redirect: Uri.tryParse(Env.authRedirectUrl),
        );
      }
      _syncCachedUser();
      if (_cachedUser == null) {
        throw const ClerkAuthException(
          ClerkAuthErrorCode.providerError,
          'Google OAuth redirect initiated in Clerk. Complete authorization in browser.',
        );
      }
      return _cachedUser!;
    } catch (e) {
      _mapClerkError(e);
    }
  }

  @override
  Future<void> requestPhoneOtp({required String phoneNumber}) async {
    final e164 = ClerkPhoneValidator.normalizeE164(
      phoneNumber,
      defaultCountryCode: Env.defaultPhoneCountryCode,
    );
    if (e164 == null) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidPhone,
        'Enter a valid phone number in international E.164 format (e.g. +212612345678).',
      );
    }

    try {
      if (_auth.isSignedIn) {
        // Attach phone number to the existing Clerk identity & trigger Clerk -> Twilio SMS OTP.
        await _auth.addIdentifyingData(e164, clerk.IdentifierType.phoneNumber);
      } else if (_auth.isSigningUp) {
        await _auth.attemptSignUp(
          strategy: clerk.Strategy.phoneCode,
          phoneNumber: e164,
        );
      } else {
        await _auth.attemptSignIn(
          strategy: clerk.Strategy.phoneCode,
          identifier: e164,
        );
      }
    } catch (e) {
      _mapClerkError(e);
    }
  }

  @override
  Future<ClerkAuthUser> verifyPhoneOtp({
    required String phoneNumber,
    required String code,
  }) async {
    final e164 = ClerkPhoneValidator.normalizeE164(
      phoneNumber,
      defaultCountryCode: Env.defaultPhoneCountryCode,
    );
    if (e164 == null) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidPhone,
        'Invalid E.164 phone number.',
      );
    }

    try {
      final cleanCode = code.trim();
      if (_auth.isSignedIn) {
        final ident = _auth.user?.identifierFrom(e164);
        if (ident == null) {
          throw const ClerkAuthException(
            ClerkAuthErrorCode.invalidPhone,
            'Phone number was not pending verification on this Clerk user.',
          );
        }
        await _auth.verifyIdentifyingData(ident, cleanCode);
      } else if (_auth.isSigningUp) {
        await _auth.attemptSignUp(
          strategy: clerk.Strategy.phoneCode,
          code: cleanCode,
        );
      } else {
        await _auth.attemptSignIn(
          strategy: clerk.Strategy.phoneCode,
          identifier: e164,
          code: cleanCode,
        );
      }
      _syncCachedUser();
      if (_cachedUser == null) {
        throw const ClerkAuthException(
          ClerkAuthErrorCode.invalidOtp,
          'Phone verification code was rejected by Clerk.',
        );
      }
      return _cachedUser!;
    } catch (e) {
      _mapClerkError(e);
    }
  }

  @override
  Future<String?> getSessionToken() async {
    if (!_auth.isSignedIn) return null;
    try {
      final tok = await _auth.sessionToken();
      if (tok.isExpired) {
        await signOut();
        return null;
      }
      return tok.jwt;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } finally {
      _cachedUser = null;
    }
  }
}

class _MockStoredAccount {
  _MockStoredAccount({
    required this.clerkUserId,
    this.displayName,
    this.username,
    this.email,
    this.password,
    this.emailVerified = false,
    this.emailVerifiedAt,
    this.phoneNumber,
    this.phoneVerified = false,
    this.phoneVerifiedAt,
    this.avatarUrl,
  });

  final String clerkUserId;
  String? displayName;
  String? username;
  String? email;
  String? password;
  bool emailVerified;
  DateTime? emailVerifiedAt;
  String? phoneNumber;
  bool phoneVerified;
  DateTime? phoneVerifiedAt;
  String? avatarUrl;
}

class _MockOtpChallenge {
  _MockOtpChallenge({
    required this.target,
    required this.code,
    required this.issuedAt,
    required this.expiresAt,
    this.attempts = 0,
  });

  final String target;
  final String code;
  final DateTime issuedAt;
  final DateTime expiresAt;
  int attempts;
  bool consumed = false;
}

/// Deterministic in-memory Clerk simulator for automated tests and local offline preview.
/// Never sends real SMS messages; enforces all Clerk + SIR TL3B security invariants.
class MockClerkAuthBackend implements ClerkAuthBackend {
  MockClerkAuthBackend({
    DateTime Function()? clock,
    this.testOtpCode = '482913',
    this.otpTtl = const Duration(minutes: 5),
    this.resendCooldown = const Duration(seconds: 60),
    this.maxResendsPerHour = 5,
    this.maxVerifyAttempts = 5,
    this.sessionTtl = const Duration(hours: 2),
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final DateTime Function() _clock;
  final String testOtpCode;
  final Duration otpTtl;
  final Duration resendCooldown;
  final int maxResendsPerHour;
  final int maxVerifyAttempts;
  final Duration sessionTtl;

  int _seq = 1000;
  final Map<String, _MockStoredAccount> _accountsById = {};
  final Map<String, _MockOtpChallenge> _challenges = {};
  final Map<String, List<DateTime>> _sendHistory = {};

  String? _activeClerkUserId;
  DateTime? _sessionExpiresAt;

  static final RegExp _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  ClerkAuthUser? get currentUser {
    final id = _activeClerkUserId;
    final exp = _sessionExpiresAt;
    if (id == null || exp == null) return null;
    if (!_clock().isBefore(exp)) {
      return null;
    }
    final acc = _accountsById[id];
    if (acc == null) return null;
    return _toUser(acc, exp);
  }

  ClerkAuthUser _toUser(_MockStoredAccount a, DateTime exp) => ClerkAuthUser(
        clerkUserId: a.clerkUserId,
        displayName: a.displayName,
        username: a.username,
        email: a.email,
        emailVerified: a.emailVerified,
        emailVerifiedAt: a.emailVerifiedAt,
        phoneNumber: a.phoneNumber,
        phoneVerified: a.phoneVerified,
        phoneVerifiedAt: a.phoneVerifiedAt,
        avatarUrl: a.avatarUrl,
        sessionExpiresAt: exp,
      );

  @override
  Future<void> initialize() async {}

  @override
  void dispose() {}

  void _checkRateLimit(String key) {
    final now = _clock();
    final history = (_sendHistory[key] ?? <DateTime>[])
        .where((dt) => now.difference(dt) < const Duration(hours: 1))
        .toList();

    if (history.isNotEmpty) {
      final elapsed = now.difference(history.last);
      if (elapsed < resendCooldown) {
        final left = (resendCooldown - elapsed).inSeconds.clamp(1, 3600);
        throw ClerkAuthException(
          ClerkAuthErrorCode.rateLimited,
          'Please wait $left seconds before requesting another verification code.',
          retryAfterSeconds: left,
        );
      }
    }

    if (history.length >= maxResendsPerHour) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.rateLimited,
        'Maximum OTP resend limit reached for this hour. Try again later.',
      );
    }

    history.add(now);
    _sendHistory[key] = history;
  }

  void _issueChallenge(String key) {
    _checkRateLimit(key);
    final now = _clock();
    _challenges[key] = _MockOtpChallenge(
      target: key,
      code: testOtpCode,
      issuedAt: now,
      expiresAt: now.add(otpTtl),
    );
  }

  void _validateChallenge(String key, String submittedCode) {
    final ch = _challenges[key];
    if (ch == null || ch.consumed) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidOtp,
        'No active verification code found. Request a new code.',
      );
    }
    if (!_clock().isBefore(ch.expiresAt)) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.expiredOtp,
        'Verification code has expired. Request a new code.',
      );
    }
    if (ch.attempts >= maxVerifyAttempts) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.otpLocked,
        'Too many incorrect attempts. Request a fresh verification code.',
        attemptsRemaining: 0,
      );
    }

    ch.attempts += 1;
    if (submittedCode.trim() != ch.code) {
      final remaining = (maxVerifyAttempts - ch.attempts).clamp(0, maxVerifyAttempts);
      if (remaining == 0) {
        throw const ClerkAuthException(
          ClerkAuthErrorCode.otpLocked,
          'Too many incorrect attempts. Verification code is now locked.',
          attemptsRemaining: 0,
        );
      }
      throw ClerkAuthException(
        ClerkAuthErrorCode.invalidOtp,
        'Invalid verification code ($remaining attempts remaining).',
        attemptsRemaining: remaining,
      );
    }

    ch.consumed = true;
  }

  bool _isVerifiedPhoneTakenByOther(String e164, {String? exceptClerkId}) {
    return _accountsById.values.any(
      (a) =>
          a.phoneVerified &&
          a.phoneNumber == e164 &&
          a.clerkUserId != exceptClerkId,
    );
  }

  bool _isVerifiedEmailTakenByOther(String email, {String? exceptClerkId}) {
    return _accountsById.values.any(
      (a) =>
          a.emailVerified &&
          a.email == email &&
          a.clerkUserId != exceptClerkId,
    );
  }

  @override
  Future<ClerkAuthUser> registerWithEmailPassword({
    required String email,
    required String password,
    String? displayName,
    String? username,
    String? phoneNumber,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (!_emailRe.hasMatch(cleanEmail)) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidEmail,
        'Enter a valid email address.',
      );
    }
    if (password.length < 8) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.weakPassword,
        'Password must be at least 8 characters.',
      );
    }

    // Prevent duplicate verified email registration; NEVER auto-merge unverified accounts!
    if (_accountsById.values.any((a) => a.email == cleanEmail && a.emailVerified)) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.duplicateEmail,
        'An account with this verified email already exists.',
      );
    }

    String? normalizedPhone;
    if (phoneNumber != null && phoneNumber.trim().isNotEmpty) {
      normalizedPhone = ClerkPhoneValidator.normalizeE164(
        phoneNumber,
        defaultCountryCode: Env.defaultPhoneCountryCode,
      );
      if (normalizedPhone == null) {
        throw const ClerkAuthException(
          ClerkAuthErrorCode.invalidPhone,
          'Phone number must be valid E.164 format (e.g. +212612345678).',
        );
      }
      if (_isVerifiedPhoneTakenByOther(normalizedPhone)) {
        throw const ClerkAuthException(
          ClerkAuthErrorCode.duplicatePhone,
          'This phone number is already verified on another account.',
        );
      }
    }

    final id = 'user_clerk_${++_seq}';
    final account = _MockStoredAccount(
      clerkUserId: id,
      displayName: (displayName != null && displayName.trim().isNotEmpty)
          ? displayName.trim()
          : cleanEmail.split('@').first,
      username: username?.trim(),
      email: cleanEmail,
      password: password,
      emailVerified: false,
      phoneNumber: normalizedPhone,
      phoneVerified: false,
    );
    _accountsById[id] = account;

    final exp = _clock().add(sessionTtl);
    _activeClerkUserId = id;
    _sessionExpiresAt = exp;
    return _toUser(account, exp);
  }

  @override
  Future<ClerkAuthUser> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final acc = _accountsById.values
        .where((a) => a.email == cleanEmail && a.password == password)
        .firstOrNull;
    if (acc == null) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidCredentials,
        'Invalid email or password.',
      );
    }

    final exp = _clock().add(sessionTtl);
    _activeClerkUserId = acc.clerkUserId;
    _sessionExpiresAt = exp;
    return _toUser(acc, exp);
  }

  @override
  Future<void> requestEmailVerification({String? email}) async {
    final targetEmail =
        (email?.trim().toLowerCase() ?? currentUser?.email ?? '').trim();
    if (!_emailRe.hasMatch(targetEmail)) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidEmail,
        'A valid email address is required to send an email verification code.',
      );
    }
    _issueChallenge('email:$targetEmail');
  }

  @override
  Future<ClerkAuthUser> verifyEmailOtp({
    required String code,
    String? email,
  }) async {
    final activeId = _activeClerkUserId;
    final targetEmail =
        (email?.trim().toLowerCase() ?? currentUser?.email ?? '').trim();
    if (targetEmail.isEmpty) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidEmail,
        'No email address pending verification.',
      );
    }

    _validateChallenge('email:$targetEmail', code);

    if (_isVerifiedEmailTakenByOther(targetEmail, exceptClerkId: activeId)) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.duplicateEmail,
        'Email address is already verified by another Clerk identity.',
      );
    }

    _MockStoredAccount acc;
    if (activeId != null && _accountsById.containsKey(activeId)) {
      acc = _accountsById[activeId]!;
      acc.email = targetEmail;
    } else {
      acc = _accountsById.values
              .where((a) => a.email == targetEmail && a.emailVerified)
              .firstOrNull ??
          _MockStoredAccount(
            clerkUserId: 'user_clerk_${++_seq}',
            displayName: targetEmail.split('@').first,
            email: targetEmail,
          );
      _accountsById[acc.clerkUserId] = acc;
    }

    final now = _clock();
    acc.emailVerified = true;
    acc.emailVerifiedAt ??= now;

    final exp = now.add(sessionTtl);
    _activeClerkUserId = acc.clerkUserId;
    _sessionExpiresAt = exp;
    return _toUser(acc, exp);
  }

  @override
  Future<ClerkAuthUser> signInWithGoogle({
    String? idToken,
    String? mockEmail,
    String? mockDisplayName,
  }) async {
    final email = (mockEmail ?? 'youssef.benali@gmail.com').trim().toLowerCase();
    final name = (mockDisplayName ?? 'Youssef Benali').trim();
    final now = _clock();

    // Match ONLY an existing account whose email was already verified; never auto-merge unverified accounts!
    var acc = _accountsById.values
        .where((a) => a.email == email && a.emailVerified)
        .firstOrNull;

    if (acc == null) {
      final id = 'user_clerk_google_${++_seq}';
      acc = _MockStoredAccount(
        clerkUserId: id,
        displayName: name,
        email: email,
        emailVerified: true,
        emailVerifiedAt: now,
      );
      _accountsById[id] = acc;
    }

    final exp = now.add(sessionTtl);
    _activeClerkUserId = acc.clerkUserId;
    _sessionExpiresAt = exp;
    return _toUser(acc, exp);
  }

  @override
  Future<void> requestPhoneOtp({required String phoneNumber}) async {
    final e164 = ClerkPhoneValidator.normalizeE164(
      phoneNumber,
      defaultCountryCode: Env.defaultPhoneCountryCode,
    );
    if (e164 == null) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidPhone,
        'Phone number must be valid E.164 format (e.g. +212612345678).',
      );
    }

    // If attaching to an already signed-in Clerk identity, forbid claiming another user's verified phone.
    if (_activeClerkUserId != null &&
        _isVerifiedPhoneTakenByOther(e164, exceptClerkId: _activeClerkUserId)) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.duplicatePhone,
        'This phone number already belongs to another verified account.',
      );
    }

    _issueChallenge('phone:$e164');
  }

  @override
  Future<ClerkAuthUser> verifyPhoneOtp({
    required String phoneNumber,
    required String code,
  }) async {
    final e164 = ClerkPhoneValidator.normalizeE164(
      phoneNumber,
      defaultCountryCode: Env.defaultPhoneCountryCode,
    );
    if (e164 == null) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidPhone,
        'Invalid E.164 phone number.',
      );
    }

    _validateChallenge('phone:$e164', code);

    final now = _clock();
    final activeId = _activeClerkUserId;

    if (activeId != null &&
        _sessionExpiresAt != null &&
        now.isBefore(_sessionExpiresAt!) &&
        _accountsById.containsKey(activeId)) {
      // Attach verified phone number to the SAME authenticated Clerk identity!
      if (_isVerifiedPhoneTakenByOther(e164, exceptClerkId: activeId)) {
        throw const ClerkAuthException(
          ClerkAuthErrorCode.duplicatePhone,
          'This phone number already belongs to another verified account.',
        );
      }
      final acc = _accountsById[activeId]!;
      acc.phoneNumber = e164;
      acc.phoneVerified = true;
      acc.phoneVerifiedAt ??= now;

      final exp = now.add(sessionTtl);
      _sessionExpiresAt = exp;
      return _toUser(acc, exp);
    }

    // Standalone phone sign-in/registration: match ONLY an account where this phone is already verified!
    // Never auto-merge into an account that merely typed an unverified phone number earlier.
    var acc = _accountsById.values
        .where((a) => a.phoneNumber == e164 && a.phoneVerified)
        .firstOrNull;

    if (acc == null) {
      final id = 'user_clerk_phone_${++_seq}';
      acc = _MockStoredAccount(
        clerkUserId: id,
        displayName: 'Player ${e164.substring(e164.length - 4)}',
        phoneNumber: e164,
        phoneVerified: true,
        phoneVerifiedAt: now,
      );
      _accountsById[id] = acc;
    }

    final exp = now.add(sessionTtl);
    _activeClerkUserId = acc.clerkUserId;
    _sessionExpiresAt = exp;
    return _toUser(acc, exp);
  }

  @override
  Future<String?> getSessionToken() async {
    final user = currentUser;
    if (user == null) {
      if (_activeClerkUserId != null) {
        // Session expired.
        _activeClerkUserId = null;
        _sessionExpiresAt = null;
      }
      return null;
    }

    String b64Url(Map<String, dynamic> map) => base64Url
        .encode(utf8.encode(jsonEncode(map)))
        .replaceAll('=', '');

    final iat = (_clock().millisecondsSinceEpoch / 1000).floor();
    final exp = (user.sessionExpiresAt.millisecondsSinceEpoch / 1000).floor();
    final header = b64Url({'alg': 'RS256', 'typ': 'JWT', 'kid': 'mock_clerk_kid'});
    final payload = b64Url({
      'sub': user.clerkUserId,
      'role': 'authenticated',
      'iss': 'https://mock.clerk.accounts.dev',
      'iat': iat,
      'nbf': iat - 5,
      'exp': exp,
      'email_verified': user.emailVerified,
      'phone_verified': user.phoneVerified,
    });
    return '$header.$payload.mock_signature';
  }

  @override
  Future<void> signOut() async {
    _activeClerkUserId = null;
    _sessionExpiresAt = null;
  }
}

/// High-level Clerk Authentication Service for SIR TL3B.
///
/// Serves as the single source of authentication state across Flutter UI,
/// Supabase Third-Party Auth (`getSessionToken`), profile synchronization, and FCM device binding.
class ClerkAuthService extends ChangeNotifier {
  ClerkAuthService({
    ClerkAuthBackend? backend,
    this.onAuthenticatedSync,
    this.onBeforeSignOut,
  }) : _backend = backend ??
            (Env.hasClerkConfig && !Env.useMockData
                ? LiveClerkSdkBackend(publishableKey: Env.clerkPublishableKey)
                : MockClerkAuthBackend());

  final ClerkAuthBackend _backend;
  Future<void> Function(ClerkAuthUser user)? onAuthenticatedSync;
  Future<void> Function(ClerkAuthUser? user)? onBeforeSignOut;

  bool _initialized = false;
  bool get isInitialized => _initialized;

  bool get isLiveClerkConfigured => _backend is LiveClerkSdkBackend;

  ClerkAuthUser? get user => _backend.currentUser;
  bool get isSignedIn => user != null;

  /// True ONLY when signed in to Clerk AND at least one contact method (email OR phone) is verified.
  bool get canAccessProtectedApp {
    final u = user;
    if (u == null) return false;
    return ClerkAccessPolicy.canAccessProtectedApp(
      emailVerified: u.emailVerified,
      phoneVerified: u.phoneVerified,
    );
  }

  Future<void> initialize() async {
    if (_initialized) return;
    await _backend.initialize();
    _initialized = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _backend.dispose();
    super.dispose();
  }

  Future<ClerkAuthUser> registerWithEmailPassword({
    required String email,
    required String password,
    String? displayName,
    String? username,
    String? phoneNumber,
  }) async {
    final u = await _backend.registerWithEmailPassword(
      email: email,
      password: password,
      displayName: displayName,
      username: username,
      phoneNumber: phoneNumber,
    );
    await onAuthenticatedSync?.call(u);
    notifyListeners();
    return u;
  }

  Future<ClerkAuthUser> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final u = await _backend.signInWithEmailPassword(
      email: email,
      password: password,
    );
    await onAuthenticatedSync?.call(u);
    notifyListeners();
    return u;
  }

  Future<void> requestEmailVerification({String? email}) async {
    await _backend.requestEmailVerification(email: email);
    notifyListeners();
  }

  Future<ClerkAuthUser> verifyEmailOtp({
    required String code,
    String? email,
  }) async {
    final u = await _backend.verifyEmailOtp(code: code, email: email);
    await onAuthenticatedSync?.call(u);
    notifyListeners();
    return u;
  }

  Future<ClerkAuthUser> signInWithGoogle({
    String? idToken,
    String? mockEmail,
    String? mockDisplayName,
  }) async {
    final u = await _backend.signInWithGoogle(
      idToken: idToken,
      mockEmail: mockEmail,
      mockDisplayName: mockDisplayName,
    );
    await onAuthenticatedSync?.call(u);
    notifyListeners();
    return u;
  }

  Future<void> requestPhoneOtp({required String phoneNumber}) async {
    await _backend.requestPhoneOtp(phoneNumber: phoneNumber);
    notifyListeners();
  }

  Future<ClerkAuthUser> verifyPhoneOtp({
    required String phoneNumber,
    required String code,
  }) async {
    final u = await _backend.verifyPhoneOtp(
      phoneNumber: phoneNumber,
      code: code,
    );
    await onAuthenticatedSync?.call(u);
    notifyListeners();
    return u;
  }

  /// Returns a non-expired Clerk session JWT for Supabase Third-Party Auth & Edge Functions.
  Future<String?> getSessionToken() async {
    final prev = _backend.currentUser;
    final token = await _backend.getSessionToken();
    if (token == null && prev != null) {
      notifyListeners();
    }
    return token;
  }

  /// Asserts that the current session is active and satisfies the 2x2 verification policy.
  ClerkAuthUser requireVerifiedAccess() {
    final u = user;
    if (u == null) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.sessionExpired,
        'Your session has expired. Please sign in again.',
      );
    }
    if (!u.canAccessApp) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.verificationRequired,
        'Please verify either your email address or your phone number to access SIR TL3B.',
      );
    }
    return u;
  }

  Future<void> signOut() async {
    final current = user;
    await onBeforeSignOut?.call(current);
    await _backend.signOut();
    notifyListeners();
  }
}
