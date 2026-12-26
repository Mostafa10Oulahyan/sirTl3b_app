import 'dart:async';
import 'dart:convert';
import 'package:app_links/app_links.dart';
import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../env/env.dart';
import 'clerk_backend_factory.dart';
import 'clerk_platform_http_service.dart';

/// Canonical SIR TL3B Email-Only Account Access Policy:
///
/// A user can access protected application features and make bookings when:
///   1. They hold an active Clerk session (`isActive == true`).
///   2. Their email address has been verified by Clerk (`emailVerified == true`).
///
/// Phone numbers are never collected, stored, verified, or required.
class ClerkAccessPolicy {
  ClerkAccessPolicy._();

  static bool canAccessProtectedApp({
    required bool emailVerified,
    bool isActive = true,
  }) {
    return isActive && emailVerified;
  }
}

enum ClerkAuthErrorCode {
  invalidEmail,
  weakPassword,
  duplicateEmail,
  invalidCredentials,
  invalidVerificationCode,
  expiredVerificationCode,
  verificationLocked,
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
    this.avatarUrl,
    required this.sessionExpiresAt,
  });

  final String clerkUserId;
  final String? displayName;
  final String? username;
  final String? email;
  final bool emailVerified;
  final DateTime? emailVerifiedAt;
  final String? avatarUrl;
  final DateTime sessionExpiresAt;

  bool get canAccessApp => ClerkAccessPolicy.canAccessProtectedApp(
        emailVerified: emailVerified,
      );

  ClerkAuthUser copyWith({
    String? displayName,
    String? username,
    String? email,
    bool? emailVerified,
    DateTime? emailVerifiedAt,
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
/// - Live mode (`Env.hasClerkConfig && Env.appEnv != 'test'`): [LiveClerkSdkBackend]
///   communicates directly with Clerk Frontend API (`package:clerk_auth`) for
///   Email/Password, Google OAuth (with deep-link callback), and Clerk Email Verification.
/// - Local offline fallback / automated tests: [MockClerkAuthBackend] simulates Clerk
///   deterministically in memory.
abstract class ClerkAuthBackend {
  ClerkAuthUser? get currentUser;

  /// True when the current app session returned from an external OAuth redirect.
  bool get returnedFromOAuthRedirect => false;

  /// Returns and clears any deferred startup / OAuth callback error message.
  String? consumeInitialAuthError() => null;

  /// Optional callback invoked when the underlying SDK updates session state asynchronously.
  set onBackendStateChanged(VoidCallback? listener) {}

  Future<void> initialize();
  void dispose();

  Future<ClerkAuthUser> registerWithEmailPassword({
    required String email,
    required String password,
    String? displayName,
    String? username,
  });

  Future<ClerkAuthUser> signInWithEmailPassword({
    required String email,
    required String password,
  });

  Future<void> requestEmailVerification({String? email});

  Future<ClerkAuthUser> verifyEmailCode({
    required String code,
    String? email,
  });

  Future<void> requestPasswordReset({required String email});

  Future<ClerkAuthUser> confirmPasswordReset({
    required String code,
    required String newPassword,
    String? email,
  });

  Future<ClerkAuthUser> signInWithGoogle({
    String? idToken,
    String? mockEmail,
    String? mockDisplayName,
  });

  Future<String?> getSessionToken();

  Future<void> updateUserProfile({
    String? displayName,
    String? username,
  }) async {}

  Future<void> updateUserAvatar({
    required Uint8List bytes,
    String mimeType = 'image/jpeg',
  }) async {}

  /// Checks with Clerk whether the current session/user still exists.
  /// Returns `false` if the user was deleted or revoked in Clerk Dashboard.
  Future<bool> verifySessionAlive() async => currentUser != null;

  /// Permanently deletes the signed-in user in Clerk (or signs out cleanly
  /// when deletion was already executed server-side).
  Future<void> deleteAccount() async {
    await signOut();
  }

  Future<void> signOut();
}

/// Persistent [clerk.Persistor] backed by `SharedPreferences` (`localStorage` on Flutter Web).
/// Keeps Clerk sessions and `__clerk_db_jwt` alive across page refreshes and OAuth redirects.
class SharedPrefsClerkPersistor implements clerk.Persistor {
  SharedPreferences? _prefs;
  final Map<String, dynamic> _cache = <String, dynamic>{};
  static const String _prefix = 'clerk_sdk_';

  @override
  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
    for (final k in _prefs!.getKeys()) {
      if (!k.startsWith(_prefix)) continue;
      final shortKey = k.substring(_prefix.length);
      final raw = _prefs!.getString(k);
      if (raw == null) continue;
      try {
        _cache[shortKey] = jsonDecode(raw);
      } catch (_) {
        _cache[shortKey] = raw;
      }
    }
  }

  @override
  void terminate() {}

  @override
  FutureOr<T?> read<T>(String key) {
    final val = _cache[key];
    if (val is T) return val;
    return null;
  }

  @override
  FutureOr<void> write<T>(String key, T value) async {
    _cache[key] = value;
    await _prefs?.setString('$_prefix$key', jsonEncode(value));
  }

  @override
  FutureOr<void> delete(String key) async {
    _cache.remove(key);
    await _prefs?.remove('$_prefix$key');
  }

  /// Removes every persisted Clerk SDK token/client key immediately.
  Future<void> clearAll() async {
    _cache.clear();
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    final keysToRemove =
        prefs.getKeys().where((k) => k.startsWith(_prefix)).toList();
    for (final k in keysToRemove) {
      await prefs.remove(k);
    }
  }
}

/// Live Clerk SDK backend wrapping `package:clerk_auth/clerk_auth.dart`.
class LiveClerkSdkBackend implements ClerkAuthBackend {
  factory LiveClerkSdkBackend({
    required String publishableKey,
    clerk.Persistor? persistor,
    clerk.HttpService? httpService,
  }) {
    final effectivePersistor = persistor ?? _defaultPersistor();
    final effectiveHttp =
        httpService ?? ClerkPlatformHttpService(persistor: effectivePersistor);
    return LiveClerkSdkBackend._(
      publishableKey: publishableKey,
      persistor: effectivePersistor,
      httpService: effectiveHttp,
    );
  }

  LiveClerkSdkBackend._({
    required String publishableKey,
    required clerk.Persistor persistor,
    required clerk.HttpService httpService,
  })  : _persistor = persistor,
        _httpService = httpService,
        _auth = clerk.Auth(
          config: clerk.AuthConfig(
            publishableKey: publishableKey,
            persistor: persistor,
            httpService: httpService,
            clientRefreshPeriod: Duration.zero,
            telemetryPeriod: Duration.zero,
            httpConnectionTimeout: const Duration(seconds: 10),
          ),
        );

  static clerk.Persistor _defaultPersistor() {
    if (Env.appEnv == 'test') {
      return InMemoryClerkPersistor();
    }
    // Use immediate SharedPreferences persistence on iOS, Android, Web, and
    // Desktop (avoids `DefaultPersistor`'s 600ms debounced file write race).
    return SharedPrefsClerkPersistor();
  }

  final clerk.Persistor _persistor;
  final clerk.HttpService _httpService;
  final clerk.Auth _auth;
  ClerkAuthUser? _cachedUser;

  @override
  ClerkAuthUser? get currentUser => _cachedUser;

  @override
  Future<void> initialize() async {
    await _auth.initialize();
    if (_auth.client.isEmpty) {
      try {
        await _auth.refreshClient().timeout(const Duration(seconds: 8));
      } catch (_) {
        // Offline cold start: keep cached/empty client until user initiates auth.
      }
    }

    // Complete any returning Web OAuth redirect (`?rotating_token_nonce=...` or transferable OAuth).
    if (kIsWeb) {
      try {
        final nonce = Uri.base.queryParameters['rotating_token_nonce'] ??
            Uri.base.queryParameters['__clerk_ticket'];
        if (nonce != null && nonce.isNotEmpty && !_auth.isSignedIn) {
          await _auth.completeOAuthSignIn(token: nonce);
        }
        if (!_auth.isSignedIn &&
            (_auth.signIn?.isTransferable == true ||
                _auth.signUp?.isTransferable == true)) {
          await _auth.transfer();
        }
      } catch (_) {
        // Non-fatal if URL params were already consumed on a prior reload.
      }
    }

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
    final hasVerifiedEmail = emails.any((e) => e.isVerified);

    final now = DateTime.now().toUtc();
    _cachedUser = ClerkAuthUser(
      clerkUserId: u.id,
      displayName: u.hasName ? u.name : u.username,
      username: u.username,
      email: verifiedEmailObj?.identifier ?? u.email,
      emailVerified: hasVerifiedEmail,
      emailVerifiedAt: hasVerifiedEmail ? u.updatedAt : null,
      avatarUrl: u.imageUrl ?? u.profileImageUrl,
      sessionExpiresAt: now.add(const Duration(hours: 24)),
    );
  }

  String _extractClerkErrorMessage(clerk.ClerkError error) {
    final extErrors = error.errors?.errors;
    if (extErrors != null && extErrors.isNotEmpty) {
      final first = extErrors.first;
      final longMsg = first.longMessage?.trim();
      if (longMsg != null && longMsg.isNotEmpty) return longMsg;
      final shortMsg = first.message.trim();
      if (shortMsg.isNotEmpty) return shortMsg;
    }

    final arg = error.argument?.trim();
    if (arg != null && arg.isNotEmpty && arg != '{arg}') {
      return arg;
    }

    final rendered = error.toString().trim();
    if (rendered.isNotEmpty && !rendered.contains('{arg}')) {
      return rendered
          .replaceAll(' (ERROR RECEIVED FROM SERVER)', '')
          .replaceAll(' (EXTERNAL ERROR)', '')
          .trim();
    }

    return 'Authentication failed. Please check your credentials and try again.';
  }

  Never _mapClerkError(Object error) {
    if (error is ClerkAuthException) throw error;
    if (error is clerk.ClerkError) {
      final readable = _extractClerkErrorMessage(error);
      final msg = readable.toLowerCase();
      if (msg.contains('expired')) {
        throw ClerkAuthException(
          ClerkAuthErrorCode.expiredVerificationCode,
          readable,
        );
      }
      if (msg.contains('too many') || msg.contains('rate')) {
        throw ClerkAuthException(ClerkAuthErrorCode.rateLimited, readable);
      }
      if (msg.contains('code') || msg.contains('incorrect')) {
        throw ClerkAuthException(
          ClerkAuthErrorCode.invalidVerificationCode,
          readable,
        );
      }
      if (msg.contains('taken') || msg.contains('exists')) {
        throw ClerkAuthException(
          ClerkAuthErrorCode.duplicateEmail,
          readable,
        );
      }
      if (msg.contains('password') ||
          msg.contains('identifier') ||
          msg.contains("couldn't find your account") ||
          msg.contains('not found')) {
        throw ClerkAuthException(
          ClerkAuthErrorCode.invalidCredentials,
          readable,
        );
      }
      throw ClerkAuthException(ClerkAuthErrorCode.providerError, readable);
    }
    throw ClerkAuthException(
      ClerkAuthErrorCode.providerError,
      error.toString(),
    );
  }

  bool _isSessionExistsError(Object error) {
    final msg = error.toString().toLowerCase();
    return msg.contains('already signed in') ||
        msg.contains('session_exists') ||
        msg.contains('single session');
  }

  Future<void> _clearLocalPersistedClerkData() async {
    final p = _persistor;
    if (p is SharedPrefsClerkPersistor) {
      try {
        await p.clearAll();
      } catch (_) {}
    } else if (p is InMemoryClerkPersistor) {
      p.terminate();
    }
    final h = _httpService;
    if (h is ClerkPlatformHttpService) {
      try {
        await h.clearWebTokens();
      } catch (_) {}
    }
    if (Env.appEnv != 'test') {
      await clearNativeClerkCacheFiles();
    }
  }

  Uri _withGoogleAccountChooser(Uri uri) {
    if (uri.host.toLowerCase().contains('google.com')) {
      final qp = Map<String, String>.from(uri.queryParameters);
      qp['prompt'] = 'select_account';
      return uri.replace(queryParameters: qp);
    }
    return uri;
  }

  Future<void> _clearStaleSessionBeforeAuth() async {
    final sessions = _auth.client.sessions;
    if (_auth.user != null || _auth.session != null || sessions.isNotEmpty) {
      await signOut();
    }
  }

  @override
  Future<ClerkAuthUser> registerWithEmailPassword({
    required String email,
    required String password,
    String? displayName,
    String? username,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final parts = (displayName ?? '').trim().split(RegExp(r'\s+'));
    final firstName =
        parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : null;
    final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : null;

    try {
      await _clearStaleSessionBeforeAuth();
      // Clear any stale in-progress sign-in/sign-up attempt before starting fresh.
      if (_auth.isSigningIn ||
          (_auth.isSigningUp && _auth.signUp?.emailAddress != cleanEmail)) {
        try {
          await _auth.resetClient();
        } catch (_) {}
      }

      final allowFirst = _auth.env.isEmpty || _auth.env.config.allowsFirstName;
      final allowLast = _auth.env.isEmpty || _auth.env.config.allowsLastName;
      final allowUser = _auth.env.isNotEmpty && _auth.env.config.allowsUsername;

      try {
        await _auth.attemptSignUp(
          strategy: clerk.Strategy.password,
          emailAddress: cleanEmail,
          password: password,
          passwordConfirmation: password,
          firstName: allowFirst ? firstName : null,
          lastName: allowLast ? lastName : null,
          username: allowUser ? username?.trim() : null,
        );
      } catch (e) {
        if (_isSessionExistsError(e)) {
          try {
            await _auth.signOut();
          } catch (_) {}
          try {
            await _auth.resetClient();
          } catch (_) {}
          await _auth.attemptSignUp(
            strategy: clerk.Strategy.password,
            emailAddress: cleanEmail,
            password: password,
            passwordConfirmation: password,
            firstName: allowFirst ? firstName : null,
            lastName: allowLast ? lastName : null,
            username: allowUser ? username?.trim() : null,
          );
        } else {
          rethrow;
        }
      }
      _syncCachedUser();
      if (_cachedUser != null) return _cachedUser!;

      // Sign-up created pending email verification in Clerk (`client.signUp`).
      // Immediately prepare Clerk's 6-digit email verification code so the user
      // receives the email right away.
      if (_auth.isSigningUp &&
          _auth.signUp?.isVerifying(clerk.Strategy.emailCode) != true) {
        await _auth.attemptSignUp(strategy: clerk.Strategy.emailCode);
      }

      final su = _auth.signUp;
      return ClerkAuthUser(
        clerkUserId: su?.id ?? 'pending_clerk_signup',
        displayName: displayName?.trim(),
        username: username?.trim(),
        email: cleanEmail,
        emailVerified: false,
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
    final cleanEmail = email.trim().toLowerCase();
    try {
      await _clearStaleSessionBeforeAuth();
      if (_auth.isSigningUp ||
          (_auth.isSigningIn && _auth.signIn?.identifier != cleanEmail)) {
        try {
          await _auth.resetClient();
        } catch (_) {}
      }

      try {
        await _auth.attemptSignIn(
          strategy: clerk.Strategy.password,
          identifier: cleanEmail,
          password: password,
        );
      } catch (e) {
        if (_isSessionExistsError(e)) {
          try {
            await _auth.signOut();
          } catch (_) {}
          try {
            await _auth.resetClient();
          } catch (_) {}
          await _auth.attemptSignIn(
            strategy: clerk.Strategy.password,
            identifier: cleanEmail,
            password: password,
          );
        } else {
          rethrow;
        }
      }
      _syncCachedUser();
      if (_cachedUser != null) return _cachedUser!;

      // Handle Clerk's email verification / second-factor challenge if required.
      final si = _auth.signIn;
      if (si != null &&
          (si.needsFirstFactor || si.needsSecondFactor || si.isTransferable)) {
        if (si.isTransferable) {
          await _auth.transfer();
          _syncCachedUser();
          if (_cachedUser != null) return _cachedUser!;
        }
        return ClerkAuthUser(
          clerkUserId: si.id,
          email: cleanEmail,
          emailVerified: false,
          sessionExpiresAt:
              DateTime.now().toUtc().add(const Duration(hours: 1)),
        );
      }

      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidCredentials,
        'Unable to complete Clerk email/password sign-in.',
      );
    } catch (e) {
      _mapClerkError(e);
    }
  }

  @override
  Future<void> requestEmailVerification({String? email}) async {
    try {
      final clean = email?.trim().toLowerCase();
      if (_auth.isSigningUp) {
        if (_auth.signUp?.isVerifying(clerk.Strategy.emailCode) == true) {
          await _auth.resendCode(clerk.Strategy.emailCode);
        } else {
          await _auth.attemptSignUp(strategy: clerk.Strategy.emailCode);
        }
      } else if (_auth.isSignedIn && clean != null && clean.isNotEmpty) {
        final existing = _auth.user?.identifierFrom(clean);
        if (existing == null) {
          await _auth.addIdentifyingData(
            clean,
            clerk.IdentifierType.emailAddress,
          );
        }
      } else if (_auth.isSigningIn) {
        if (_auth.signIn?.isVerifying(
                  clerk.Stage.first,
                  clerk.Strategy.emailCode,
                ) ==
                true ||
            _auth.signIn?.isVerifying(
                  clerk.Stage.second,
                  clerk.Strategy.emailCode,
                ) ==
                true) {
          await _auth.resendCode(clerk.Strategy.emailCode);
        } else {
          await _auth.attemptSignIn(
            strategy: clerk.Strategy.emailCode,
            identifier: clean,
          );
        }
      } else if (clean != null && clean.isNotEmpty) {
        await _auth.attemptSignIn(
          strategy: clerk.Strategy.emailCode,
          identifier: clean,
        );
      }
    } catch (e) {
      _mapClerkError(e);
    }
  }

  @override
  Future<ClerkAuthUser> verifyEmailCode({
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
          ClerkAuthErrorCode.invalidVerificationCode,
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
      await _clearStaleSessionBeforeAuth();
      if (_auth.isSigningIn || _auth.isSigningUp) {
        try {
          await _auth.resetClient();
        } catch (_) {}
      }

      if (idToken != null && idToken.isNotEmpty) {
        await _auth.idTokenSignIn(
          provider: clerk.IdTokenProvider.google,
          token: idToken,
        );
        if (_auth.signIn?.isTransferable == true ||
            _auth.signUp?.isTransferable == true) {
          await _auth.transfer();
        }
        _syncCachedUser();
        if (_cachedUser != null) return _cachedUser!;
      }

      final redirectUri = kIsWeb
          ? Uri.parse('${Uri.base.origin}/')
          : Uri.parse(Env.authRedirectUrl);
      await _auth.oauthSignIn(
        strategy: clerk.Strategy.oauthGoogle,
        redirect: redirectUri,
      );

      // Extract Clerk's external Google OAuth redirect URL.
      final authUrl = _auth.signIn?.verification
              ?.externalVerificationRedirectUrl ??
          _auth.signUp?.verifications.values
              .map((v) => v.externalVerificationRedirectUrl)
              .whereType<String>()
              .firstOrNull;

      if (authUrl == null || authUrl.isEmpty) {
        _syncCachedUser();
        if (_cachedUser != null) return _cachedUser!;
        throw const ClerkAuthException(
          ClerkAuthErrorCode.providerError,
          'Google OAuth is not enabled on this Clerk instance. Enable Google in Clerk Dashboard → User & Authentication → SSO Connections.',
        );
      }

      final launchUri = _withGoogleAccountChooser(Uri.parse(authUrl));

      if (kIsWeb) {
        // On Web, navigate the current tab to Clerk's Google OAuth URL; Clerk
        // redirects back to `Uri.base.origin` where `initialize()` completes sign-in.
        final launched = await launchUrl(
          launchUri,
          webOnlyWindowName: '_self',
        );
        if (!launched) {
          throw const ClerkAuthException(
            ClerkAuthErrorCode.providerError,
            'Could not open Google sign-in redirect.',
          );
        }
        // Keep button in loading state while browser navigates away.
        await Completer<void>().future.timeout(
          const Duration(seconds: 15),
          onTimeout: () {},
        );
        throw const ClerkAuthException(
          ClerkAuthErrorCode.providerError,
          'Redirecting to Google sign-in…',
        );
      }

      // Listen for the deep-link callback (`io.sirtl3b.app://login-callback`)
      // before opening the external browser / custom tab.
      final appLinks = AppLinks();
      final callbackCompleter = Completer<Uri>();
      final sub = appLinks.uriLinkStream.listen((uri) {
        if (uri.scheme == redirectUri.scheme && !callbackCompleter.isCompleted) {
          callbackCompleter.complete(uri);
        }
      });

      try {
        final launched = await launchUrl(
          launchUri,
          mode: LaunchMode.externalApplication,
        );
        if (!launched) {
          throw const ClerkAuthException(
            ClerkAuthErrorCode.providerError,
            'Could not open browser for Google sign-in.',
          );
        }

        final callbackUri = await callbackCompleter.future.timeout(
          const Duration(minutes: 3),
          onTimeout: () => throw const ClerkAuthException(
            ClerkAuthErrorCode.providerError,
            'Google sign-in timed out. Please try again.',
          ),
        );

        final token = callbackUri.queryParameters['rotating_token_nonce'] ??
            callbackUri.queryParameters['__clerk_ticket'] ??
            callbackUri.queryParameters['token'];

        if (token != null && token.isNotEmpty) {
          await _auth.completeOAuthSignIn(token: token);
        } else {
          await _auth.refreshClient();
        }

        if (_auth.signIn?.isTransferable == true ||
            _auth.signUp?.isTransferable == true) {
          await _auth.transfer();
        }
      } finally {
        await sub.cancel();
      }

      _syncCachedUser();
      if (_cachedUser == null) {
        throw const ClerkAuthException(
          ClerkAuthErrorCode.providerError,
          'Unable to complete Google sign-in with Clerk.',
        );
      }
      return _cachedUser!;
    } catch (e) {
      _mapClerkError(e);
    }
  }

  @override
  bool get returnedFromOAuthRedirect => false;

  @override
  String? consumeInitialAuthError() => null;

  @override
  set onBackendStateChanged(VoidCallback? listener) {}

  @override
  Future<void> requestPasswordReset({required String email}) async {
    final cleanEmail = email.trim().toLowerCase();
    try {
      await _auth.initiatePasswordReset(
        identifier: cleanEmail,
        strategy: clerk.Strategy.resetPasswordEmailCode,
      );
    } catch (e) {
      _mapClerkError(e);
    }
  }

  @override
  Future<ClerkAuthUser> confirmPasswordReset({
    required String code,
    required String newPassword,
    String? email,
  }) async {
    try {
      await _auth.attemptSignIn(
        strategy: clerk.Strategy.resetPasswordEmailCode,
        code: code.trim(),
        password: newPassword,
      );
      _syncCachedUser();
      if (_cachedUser == null) {
        throw const ClerkAuthException(
          ClerkAuthErrorCode.invalidVerificationCode,
          'Could not complete password reset. Check your code and new password.',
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
  Future<void> updateUserProfile({
    String? displayName,
    String? username,
  }) async {
    final parts = (displayName ?? '').trim().split(RegExp(r'\s+'));
    final firstName =
        parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : null;
    final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';
    try {
      await _auth.updateUser(
        firstName: firstName,
        lastName: lastName,
        username: username?.trim().isNotEmpty == true ? username!.trim() : null,
      );
      _syncCachedUser();
    } catch (e) {
      _mapClerkError(e);
    }
  }

  @override
  Future<void> updateUserAvatar({
    required Uint8List bytes,
    String mimeType = 'image/jpeg',
  }) async {
    try {
      await uploadNativeClerkAvatarFile(_auth, bytes, mimeType);
      _syncCachedUser();
    } catch (e) {
      _mapClerkError(e);
    }
  }

  @override
  Future<bool> verifySessionAlive() async {
    if (_auth.user == null || _auth.session == null) return false;
    try {
      final tok = await getSessionToken();
      return tok != null && tok.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> deleteAccount() async {
    // Native iOS/Android account deletion is executed server-side via the
    // `clerk-sync-profile` Edge Function (`DELETE /v1/users/{id}`); sign out locally.
    await signOut();
  }

  @override
  Future<void> signOut() async {
    _cachedUser = null;
    // Revoke each active session BEFORE `_auth.signOut()` clears `_tokenCache`
    // (`package:clerk_auth`'s `Api._delete('/client')` clears the auth header
    // before sending DELETE /v1/client, leaving server sessions intact).
    final sessions = List<clerk.Session>.from(_auth.client.sessions);
    for (final s in sessions) {
      try {
        await _auth.signOutOf(s);
      } catch (_) {}
    }
    try {
      await _auth.signOut();
    } catch (_) {}
    await _clearLocalPersistedClerkData();
    _cachedUser = null;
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
  });

  final String clerkUserId;
  String? displayName;
  String? username;
  String? email;
  String? password;
  bool emailVerified;
  DateTime? emailVerifiedAt;
  String? avatarUrl;
}

class _MockEmailChallenge {
  _MockEmailChallenge({
    required this.target,
    required this.code,
    required this.issuedAt,
    required this.expiresAt,
  });

  final String target;
  final String code;
  final DateTime issuedAt;
  final DateTime expiresAt;
  int attempts = 0;
  bool consumed = false;
}

/// Deterministic in-memory Clerk simulator for automated tests and local offline preview.
/// Enforces all Clerk Email/Password, Google OAuth, and Email Verification invariants.
class MockClerkAuthBackend implements ClerkAuthBackend {
  MockClerkAuthBackend({
    DateTime Function()? clock,
    this.testEmailCode = '482913',
    this.verificationCodeTtl = const Duration(minutes: 5),
    this.resendCooldown = const Duration(seconds: 60),
    this.maxResendsPerHour = 5,
    this.maxVerifyAttempts = 5,
    this.sessionTtl = const Duration(hours: 2),
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final DateTime Function() _clock;
  final String testEmailCode;
  final Duration verificationCodeTtl;
  final Duration resendCooldown;
  final int maxResendsPerHour;
  final int maxVerifyAttempts;
  final Duration sessionTtl;

  int _seq = 1000;
  final Map<String, _MockStoredAccount> _accountsById = {};
  final Map<String, _MockEmailChallenge> _challenges = {};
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
          'Please wait $left seconds before requesting another email verification code.',
          retryAfterSeconds: left,
        );
      }
    }

    if (history.length >= maxResendsPerHour) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.rateLimited,
        'Maximum email verification resend limit reached for this hour. Try again later.',
      );
    }

    history.add(now);
    _sendHistory[key] = history;
  }

  void _issueChallenge(String key) {
    _checkRateLimit(key);
    final now = _clock();
    _challenges[key] = _MockEmailChallenge(
      target: key,
      code: testEmailCode,
      issuedAt: now,
      expiresAt: now.add(verificationCodeTtl),
    );
  }

  void _validateChallenge(String key, String submittedCode) {
    final ch = _challenges[key];
    if (ch == null || ch.consumed) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidVerificationCode,
        'No active email verification code found. Request a new code.',
      );
    }
    if (!_clock().isBefore(ch.expiresAt)) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.expiredVerificationCode,
        'Email verification code has expired. Request a new code.',
      );
    }
    if (ch.attempts >= maxVerifyAttempts) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.verificationLocked,
        'Too many incorrect attempts. Request a fresh email verification code.',
        attemptsRemaining: 0,
      );
    }

    ch.attempts += 1;
    if (submittedCode.trim() != ch.code) {
      final remaining =
          (maxVerifyAttempts - ch.attempts).clamp(0, maxVerifyAttempts);
      if (remaining == 0) {
        throw const ClerkAuthException(
          ClerkAuthErrorCode.verificationLocked,
          'Too many incorrect attempts. Email verification code is now locked.',
          attemptsRemaining: 0,
        );
      }
      throw ClerkAuthException(
        ClerkAuthErrorCode.invalidVerificationCode,
        'Invalid email verification code ($remaining attempts remaining).',
        attemptsRemaining: remaining,
      );
    }

    ch.consumed = true;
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
    if (_accountsById.values
        .any((a) => a.email == cleanEmail && a.emailVerified)) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.duplicateEmail,
        'An account with this verified email already exists.',
      );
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
  Future<ClerkAuthUser> verifyEmailCode({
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
  bool get returnedFromOAuthRedirect => false;

  @override
  String? consumeInitialAuthError() => null;

  @override
  set onBackendStateChanged(VoidCallback? listener) {}

  @override
  Future<void> requestPasswordReset({required String email}) async {
    final cleanEmail = email.trim().toLowerCase();
    if (!_emailRe.hasMatch(cleanEmail)) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidEmail,
        'Enter a valid email address.',
      );
    }
    final acc =
        _accountsById.values.where((a) => a.email == cleanEmail).firstOrNull;
    if (acc == null) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidCredentials,
        "Couldn't find your account.",
      );
    }
    _issueChallenge('reset:$cleanEmail');
  }

  @override
  Future<ClerkAuthUser> confirmPasswordReset({
    required String code,
    required String newPassword,
    String? email,
  }) async {
    final cleanEmail =
        (email?.trim().toLowerCase() ?? currentUser?.email ?? '').trim();
    if (cleanEmail.isEmpty) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidEmail,
        'Enter the email address for password recovery.',
      );
    }
    if (newPassword.length < 8) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.weakPassword,
        'Password must be at least 8 characters.',
      );
    }
    _validateChallenge('reset:$cleanEmail', code);

    final acc =
        _accountsById.values.where((a) => a.email == cleanEmail).firstOrNull;
    if (acc == null) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidCredentials,
        "Couldn't find your account.",
      );
    }

    final now = _clock();
    acc.password = newPassword;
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

    String b64Url(Map<String, dynamic> map) =>
        base64Url.encode(utf8.encode(jsonEncode(map))).replaceAll('=', '');

    final iat = (_clock().millisecondsSinceEpoch / 1000).floor();
    final exp = (user.sessionExpiresAt.millisecondsSinceEpoch / 1000).floor();
    final header =
        b64Url({'alg': 'RS256', 'typ': 'JWT', 'kid': 'mock_clerk_kid'});
    final payload = b64Url({
      'sub': user.clerkUserId,
      'role': 'authenticated',
      'iss': 'https://mock.clerk.accounts.dev',
      'iat': iat,
      'nbf': iat - 5,
      'exp': exp,
      'email_verified': user.emailVerified,
    });
    return '$header.$payload.mock_signature';
  }

  @override
  Future<void> updateUserProfile({
    String? displayName,
    String? username,
  }) async {
    final activeId = _activeClerkUserId;
    if (activeId == null) return;
    final acc = _accountsById[activeId];
    if (acc == null) return;
    if (displayName != null && displayName.trim().isNotEmpty) {
      acc.displayName = displayName.trim();
    }
    if (username != null && username.trim().isNotEmpty) {
      acc.username = username.trim();
    }
  }

  @override
  Future<void> updateUserAvatar({
    required Uint8List bytes,
    String mimeType = 'image/jpeg',
  }) async {}

  @override
  Future<bool> verifySessionAlive() async => currentUser != null;

  @override
  Future<void> deleteAccount() async {
    final activeId = _activeClerkUserId;
    if (activeId != null) {
      _accountsById.remove(activeId);
    }
    await signOut();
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
            (Env.hasClerkConfig && Env.appEnv != 'test'
                ? createPlatformLiveClerkBackend(
                    publishableKey: Env.clerkPublishableKey,
                    frontendApiDomain: Env.clerkFrontendApiDomain,
                  )
                : MockClerkAuthBackend()) {
    _backend.onBackendStateChanged = _handleBackendStatePush;
  }

  final ClerkAuthBackend _backend;
  Future<void> Function(ClerkAuthUser user)? onAuthenticatedSync;
  Future<void> Function(ClerkAuthUser? user)? onBeforeSignOut;

  bool _initialized = false;
  bool get isInitialized => _initialized;

  bool _signingOut = false;
  bool get isSigningOut => _signingOut;
  Future<void>? _pendingSignOut;

  bool get isLiveClerkConfigured => _backend is! MockClerkAuthBackend;
  bool get returnedFromOAuthRedirect => _backend.returnedFromOAuthRedirect;
  String? consumeInitialAuthError() => _backend.consumeInitialAuthError();

  ClerkAuthUser? get user => _signingOut ? null : _backend.currentUser;
  bool get isSignedIn => user != null;

  Future<void> waitForPendingSignOut() async {
    final pending = _pendingSignOut;
    if (pending != null) {
      try {
        await pending;
      } catch (_) {}
    }
  }

  void _handleBackendStatePush() {
    if (_signingOut) return;
    final u = _backend.currentUser;
    if (u != null) {
      unawaited(onAuthenticatedSync?.call(u));
    }
    notifyListeners();
  }

  /// True ONLY when signed in to Clerk AND the user's email address is verified.
  bool get canAccessProtectedApp {
    final u = user;
    if (u == null) return false;
    return ClerkAccessPolicy.canAccessProtectedApp(
      emailVerified: u.emailVerified,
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
  }) async {
    await waitForPendingSignOut();
    final u = await _backend.registerWithEmailPassword(
      email: email,
      password: password,
      displayName: displayName,
      username: username,
    );
    await onAuthenticatedSync?.call(u);
    notifyListeners();
    return u;
  }

  Future<ClerkAuthUser> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    await waitForPendingSignOut();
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

  Future<ClerkAuthUser> verifyEmailCode({
    required String code,
    String? email,
  }) async {
    final u = await _backend.verifyEmailCode(code: code, email: email);
    await onAuthenticatedSync?.call(u);
    notifyListeners();
    return u;
  }

  Future<void> requestPasswordReset({required String email}) async {
    await _backend.requestPasswordReset(email: email);
    notifyListeners();
  }

  Future<ClerkAuthUser> confirmPasswordReset({
    required String code,
    required String newPassword,
    String? email,
  }) async {
    final u = await _backend.confirmPasswordReset(
      code: code,
      newPassword: newPassword,
      email: email,
    );
    await onAuthenticatedSync?.call(u);
    notifyListeners();
    return u;
  }

  Future<ClerkAuthUser> signInWithGoogle({
    String? idToken,
    String? mockEmail,
    String? mockDisplayName,
  }) async {
    await waitForPendingSignOut();
    final u = await _backend.signInWithGoogle(
      idToken: idToken,
      mockEmail: mockEmail,
      mockDisplayName: mockDisplayName,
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

  /// Asserts that the current session is active and satisfies the email verification policy.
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
        'Please verify your email address to access SIR TL3B.',
      );
    }
    return u;
  }

  /// Pushes display name / username edits to the active Clerk user record.
  Future<void> updateProfile({
    String? displayName,
    String? username,
  }) async {
    await _backend.updateUserProfile(
      displayName: displayName,
      username: username,
    );
    notifyListeners();
  }

  /// Pushes a new avatar image to the active Clerk user record.
  Future<void> updateAvatar({
    required Uint8List bytes,
    String extension = 'jpg',
  }) async {
    final ext = extension.toLowerCase();
    final mimeType = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    await _backend.updateUserAvatar(bytes: bytes, mimeType: mimeType);
    notifyListeners();
  }

  /// Checks with Clerk whether the signed-in user still exists (returns false
  /// if removed from Clerk Dashboard).
  Future<bool> verifySessionAlive() async {
    final alive = await _backend.verifySessionAlive();
    if (!alive) {
      notifyListeners();
    }
    return alive;
  }

  /// Permanently deletes the user's account in Clerk and clears local session.
  Future<void> deleteAccount() async {
    final current = _backend.currentUser;
    _signingOut = true;
    notifyListeners();
    final op = () async {
      try {
        await onBeforeSignOut
            ?.call(current)
            .timeout(const Duration(seconds: 3));
      } catch (_) {}
      await _backend.deleteAccount();
    }();
    _pendingSignOut = op;
    try {
      await op;
    } finally {
      if (identical(_pendingSignOut, op)) {
        _pendingSignOut = null;
      }
      _signingOut = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    final current = _backend.currentUser;
    _signingOut = true;
    notifyListeners();
    final op = () async {
      try {
        await onBeforeSignOut
            ?.call(current)
            .timeout(const Duration(seconds: 3));
      } catch (_) {}
      await _backend.signOut();
    }();
    _pendingSignOut = op;
    try {
      await op;
    } finally {
      if (identical(_pendingSignOut, op)) {
        _pendingSignOut = null;
      }
      _signingOut = false;
      notifyListeners();
    }
  }
}
