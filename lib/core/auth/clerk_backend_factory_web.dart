import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:flutter/foundation.dart';

import 'clerk_auth_service.dart';

@JS('sirtl3bClerk.registerListener')
external void _jsClerkRegisterListener(JSFunction callback);

@JS('sirtl3bClerk.init')
external JSPromise<JSString> _jsClerkInit(String publishableKey, String domain);

@JS('sirtl3bClerk.signUp')
external JSPromise<JSString> _jsClerkSignUp(
  String email,
  String password,
  String firstName,
  String lastName,
  String username,
);

@JS('sirtl3bClerk.signIn')
external JSPromise<JSString> _jsClerkSignIn(String email, String password);

@JS('sirtl3bClerk.requestEmailVerification')
external JSPromise<JSString> _jsClerkRequestEmail(String email);

@JS('sirtl3bClerk.verifyEmailCode')
external JSPromise<JSString> _jsClerkVerifyEmail(String code);

@JS('sirtl3bClerk.requestPasswordReset')
external JSPromise<JSString> _jsClerkRequestPasswordReset(String email);

@JS('sirtl3bClerk.confirmPasswordReset')
external JSPromise<JSString> _jsClerkConfirmPasswordReset(
  String code,
  String newPassword,
);

@JS('sirtl3bClerk.signInGoogle')
external JSPromise<JSString> _jsClerkSignInGoogle(String redirectUrl);

@JS('sirtl3bClerk.getToken')
external JSPromise<JSString?> _jsClerkGetToken();

@JS('sirtl3bClerk.getUserState')
external String _jsClerkGetUserState();

@JS('sirtl3bClerk.consumeOAuthRedirectState')
external String _jsClerkConsumeOAuthRedirectState();

@JS('sirtl3bClerk.updateProfile')
external JSPromise<JSString> _jsClerkUpdateProfile(
  String firstName,
  String lastName,
  String username,
);

@JS('sirtl3bClerk.updateProfileImage')
external JSPromise<JSString> _jsClerkUpdateProfileImage(
  String base64Data,
  String mimeType,
);

@JS('sirtl3bClerk.verifySessionAlive')
external JSPromise<JSString> _jsClerkVerifySessionAlive();

@JS('sirtl3bClerk.deleteAccount')
external JSPromise<JSString> _jsClerkDeleteAccount();

@JS('sirtl3bClerk.signOut')
external JSPromise<JSString> _jsClerkSignOut();

/// On Flutter Web, delegates authentication directly to Clerk's official
/// `@clerk/clerk-js` v6 browser SDK (`window.Clerk`), ensuring Clerk Protect
/// (`cdn.protect.clerk.com` / `__clerk_specter`), `#clerk-captcha`, browser
/// cookies, and OAuth redirects operate natively inside the browser DOM with
/// zero `Origin` + `Authorization` header conflicts.
ClerkAuthBackend createPlatformLiveClerkBackend({
  required String publishableKey,
  required String frontendApiDomain,
}) {
  return WebClerkJsBackend(
    publishableKey: publishableKey,
    frontendApiDomain: frontendApiDomain,
  );
}

Future<void> uploadNativeClerkAvatarFile(
  clerk.Auth auth,
  Uint8List bytes,
  String mimeType,
) async {
  // Handled directly via `window.sirtl3bClerk.updateProfileImage` on Web.
}

Future<void> clearNativeClerkCacheFiles() async {
  // Browser cookies and storage are cleared inside `clerk_bridge.js`.
}

class WebClerkJsBackend implements ClerkAuthBackend {
  WebClerkJsBackend({
    required this.publishableKey,
    required this.frontendApiDomain,
  });

  final String publishableKey;
  final String frontendApiDomain;
  ClerkAuthUser? _cachedUser;
  VoidCallback? _stateListener;
  bool _returnedFromOAuthRedirect = false;
  bool _signingOut = false;
  String? _initialAuthError;

  @override
  ClerkAuthUser? get currentUser => _cachedUser;

  @override
  bool get returnedFromOAuthRedirect => _returnedFromOAuthRedirect;

  @override
  String? consumeInitialAuthError() {
    final err = _initialAuthError;
    _initialAuthError = null;
    return err;
  }

  @override
  set onBackendStateChanged(VoidCallback? listener) {
    _stateListener = listener;
  }

  Map<String, dynamic> _decodeOrThrow(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    if (map['ok'] != true) {
      throw _mapError(map);
    }
    return map;
  }

  ClerkAuthException _mapError(Map<String, dynamic> err) {
    final msg = (err['message'] ?? 'Authentication failed.').toString();
    final low = msg.toLowerCase();
    final code = (err['code'] ?? '').toString().toLowerCase();

    if (low.contains('expired') || code.contains('expired')) {
      return ClerkAuthException(
        ClerkAuthErrorCode.expiredVerificationCode,
        msg,
      );
    }
    if (low.contains('too many') ||
        low.contains('rate') ||
        code.contains('rate')) {
      return ClerkAuthException(ClerkAuthErrorCode.rateLimited, msg);
    }
    if (code.contains('incorrect') ||
        low.contains('verification code') ||
        low.contains('incorrect code')) {
      return ClerkAuthException(
        ClerkAuthErrorCode.invalidVerificationCode,
        msg,
      );
    }
    if (code.contains('form_password_pwned') ||
        code.contains('form_password_length_too_short') ||
        code.contains('form_password_validation') ||
        (low.contains('password') &&
            (low.contains('character') ||
                low.contains('breach') ||
                low.contains('weak')))) {
      return ClerkAuthException(ClerkAuthErrorCode.weakPassword, msg);
    }
    if (code.contains('exists') ||
        low.contains('taken') ||
        low.contains('already registered')) {
      return ClerkAuthException(ClerkAuthErrorCode.duplicateEmail, msg);
    }
    if (code.contains('password') ||
        code.contains('identifier') ||
        low.contains("couldn't find your account")) {
      return ClerkAuthException(ClerkAuthErrorCode.invalidCredentials, msg);
    }
    return ClerkAuthException(ClerkAuthErrorCode.providerError, msg);
  }

  ClerkAuthUser? _parseUserFromState(Map<String, dynamic> state) {
    if (state['signedIn'] != true) return null;
    final u = state['user'] as Map<String, dynamic>?;
    if (u == null) return null;
    final verified = u['emailVerified'] == true;
    final verifiedAtStr = u['emailVerifiedAt']?.toString();
    return ClerkAuthUser(
      clerkUserId: (u['clerkUserId'] ?? '').toString(),
      displayName: u['displayName']?.toString(),
      username: u['username']?.toString(),
      email: u['email']?.toString(),
      emailVerified: verified,
      emailVerifiedAt:
          verifiedAtStr != null ? DateTime.tryParse(verifiedAtStr) : null,
      avatarUrl: u['avatarUrl']?.toString(),
      sessionExpiresAt: DateTime.now().toUtc().add(const Duration(hours: 24)),
    );
  }

  void _updateCachedFromState(Map<String, dynamic> state) {
    if (state['hadOAuthRedirect'] == true) {
      _returnedFromOAuthRedirect = true;
    }
    final oauthErr = state['oauthError']?.toString().trim();
    if (oauthErr != null && oauthErr.isNotEmpty) {
      _initialAuthError = oauthErr;
    }
    _cachedUser = _parseUserFromState(state);
  }

  void _onJsStatePush(JSString rawJson) {
    if (_signingOut) return;
    try {
      final prevId = _cachedUser?.clerkUserId;
      final prevVerified = _cachedUser?.emailVerified;
      final state = jsonDecode(rawJson.toDart) as Map<String, dynamic>;
      if (state['ok'] == true) {
        _updateCachedFromState(state);
        final nextId = _cachedUser?.clerkUserId;
        final nextVerified = _cachedUser?.emailVerified;
        if (prevId != nextId || prevVerified != nextVerified) {
          _stateListener?.call();
        }
      }
    } catch (_) {}
  }

  @override
  Future<void> initialize() async {
    try {
      _jsClerkRegisterListener(_onJsStatePush.toJS);
    } catch (_) {}

    try {
      final raw =
          (await _jsClerkInit(publishableKey, frontendApiDomain).toDart).toDart;
      final state = jsonDecode(raw) as Map<String, dynamic>;
      if (state['ok'] == true) {
        _updateCachedFromState(state);
      } else {
        final errMsg = state['message']?.toString().trim();
        if (errMsg != null && errMsg.isNotEmpty) {
          _initialAuthError = errMsg;
        }
      }
      try {
        final redirRaw = _jsClerkConsumeOAuthRedirectState();
        final redirMap = jsonDecode(redirRaw) as Map<String, dynamic>;
        if (redirMap['hadOAuthRedirect'] == true) {
          _returnedFromOAuthRedirect = true;
        }
        final oauthErr = redirMap['oauthError']?.toString().trim();
        if (oauthErr != null && oauthErr.isNotEmpty) {
          _initialAuthError = oauthErr;
        }
      } catch (_) {}
    } catch (_) {
      // Allow UI to render cleanly even if offline at cold start.
    }
  }

  @override
  void dispose() {
    _stateListener = null;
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
        parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : '';
    final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';

    final cleanUsername = (username ?? '').trim();
    final raw = (await _jsClerkSignUp(
      cleanEmail,
      password,
      firstName,
      lastName,
      cleanUsername,
    ).toDart)
        .toDart;
    final state = _decodeOrThrow(raw);
    _updateCachedFromState(state);
    if (_cachedUser != null) return _cachedUser!;

    return ClerkAuthUser(
      clerkUserId:
          (state['pendingSignUpId'] ?? 'pending_clerk_signup').toString(),
      displayName: displayName?.trim(),
      username: username?.trim(),
      email: (state['pendingSignUpEmail'] ?? cleanEmail).toString(),
      emailVerified: false,
      sessionExpiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    );
  }

  @override
  Future<ClerkAuthUser> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final raw = (await _jsClerkSignIn(cleanEmail, password).toDart).toDart;
    final state = _decodeOrThrow(raw);
    _updateCachedFromState(state);
    if (_cachedUser != null) return _cachedUser!;

    if (state['needsVerification'] == true) {
      return ClerkAuthUser(
        clerkUserId:
            (state['pendingSignInId'] ?? 'pending_clerk_signin').toString(),
        email: cleanEmail,
        emailVerified: false,
        sessionExpiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );
    }

    throw const ClerkAuthException(
      ClerkAuthErrorCode.invalidCredentials,
      'Unable to complete Clerk email/password sign-in.',
    );
  }

  @override
  Future<void> requestEmailVerification({String? email}) async {
    final raw =
        (await _jsClerkRequestEmail((email ?? '').trim().toLowerCase()).toDart)
            .toDart;
    _decodeOrThrow(raw);
  }

  @override
  Future<ClerkAuthUser> verifyEmailCode({
    required String code,
    String? email,
  }) async {
    final raw = (await _jsClerkVerifyEmail(code.trim()).toDart).toDart;
    final state = _decodeOrThrow(raw);
    _updateCachedFromState(state);
    if (_cachedUser == null) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidVerificationCode,
        'Could not complete email verification.',
      );
    }
    return _cachedUser!;
  }

  @override
  Future<void> requestPasswordReset({required String email}) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidEmail,
        'Enter a valid email address.',
      );
    }
    final raw = (await _jsClerkRequestPasswordReset(cleanEmail).toDart).toDart;
    _decodeOrThrow(raw);
  }

  @override
  Future<ClerkAuthUser> confirmPasswordReset({
    required String code,
    required String newPassword,
    String? email,
  }) async {
    final raw = (await _jsClerkConfirmPasswordReset(
      code.trim(),
      newPassword,
    ).toDart)
        .toDart;
    final state = _decodeOrThrow(raw);
    _updateCachedFromState(state);
    if (_cachedUser == null) {
      throw const ClerkAuthException(
        ClerkAuthErrorCode.invalidVerificationCode,
        'Could not complete password reset. Check your code and new password.',
      );
    }
    return _cachedUser!;
  }

  @override
  Future<ClerkAuthUser> signInWithGoogle({
    String? idToken,
    String? mockEmail,
    String? mockDisplayName,
  }) async {
    final redirect = '${Uri.base.origin}/';
    final raw = (await _jsClerkSignInGoogle(redirect).toDart).toDart;
    final state = _decodeOrThrow(raw);
    _updateCachedFromState(state);
    if (_cachedUser != null) return _cachedUser!;

    // Keep button in loading state while the browser navigates to Google OAuth
    // so duplicate clicks and false error banners never occur during unload.
    await Completer<void>().future.timeout(
      const Duration(seconds: 12),
      onTimeout: () {},
    );
    throw const ClerkAuthException(
      ClerkAuthErrorCode.providerError,
      'Google sign-in redirect was blocked by the browser. Please try again.',
    );
  }

  @override
  Future<String?> getSessionToken() async {
    try {
      final tok = await _jsClerkGetToken().toDart;
      return tok?.toDart;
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
        parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : '';
    final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';
    final raw = (await _jsClerkUpdateProfile(
      firstName,
      lastName,
      username?.trim() ?? '',
    ).toDart)
        .toDart;
    final state = jsonDecode(raw) as Map<String, dynamic>;
    if (state['ok'] == true) {
      _updateCachedFromState(state);
    } else {
      throw _mapError(state);
    }
  }

  @override
  Future<void> updateUserAvatar({
    required Uint8List bytes,
    String mimeType = 'image/jpeg',
  }) async {
    if (bytes.isEmpty) return;
    final raw = (await _jsClerkUpdateProfileImage(
      base64Encode(bytes),
      mimeType,
    ).toDart)
        .toDart;
    final state = jsonDecode(raw) as Map<String, dynamic>;
    if (state['ok'] == true) {
      _updateCachedFromState(state);
    } else {
      throw _mapError(state);
    }
  }

  @override
  Future<bool> verifySessionAlive() async {
    try {
      final raw = (await _jsClerkVerifySessionAlive().toDart).toDart;
      final state = jsonDecode(raw) as Map<String, dynamic>;
      if (state['alive'] == false) {
        _cachedUser = null;
        return false;
      }
      return true;
    } catch (_) {
      return true;
    }
  }

  @override
  Future<void> deleteAccount() async {
    _signingOut = true;
    _cachedUser = null;
    _returnedFromOAuthRedirect = false;
    _initialAuthError = null;
    try {
      await _jsClerkDeleteAccount().toDart;
    } finally {
      _cachedUser = null;
      _returnedFromOAuthRedirect = false;
      _initialAuthError = null;
      _signingOut = false;
      _jsClerkGetUserState();
    }
  }

  @override
  Future<void> signOut() async {
    _signingOut = true;
    _cachedUser = null;
    _returnedFromOAuthRedirect = false;
    _initialAuthError = null;
    try {
      await _jsClerkSignOut().toDart;
    } finally {
      _cachedUser = null;
      _returnedFromOAuthRedirect = false;
      _initialAuthError = null;
      _signingOut = false;
      _jsClerkGetUserState();
    }
  }
}
