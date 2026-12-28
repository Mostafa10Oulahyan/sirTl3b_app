import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Typed environment configuration loaded from `.env` and `env/*.env`.
///
/// Architecture:
///   - Primary authentication: Clerk (`env/auth.env` — Email/Password, Google OAuth, Email Verification)
///   - Primary database, storage & Edge Functions: Supabase (`env/supabase.env`)
///   - Push notifications ONLY: Firebase Cloud Messaging (`env/notifications.env`)
///   - Maps, Booking & Payments: `env/maps.env`, `env/booking.env`, `env/payments.env`
///
/// Never place private/server secrets (`SUPABASE_SERVICE_ROLE_KEY`, `CLERK_SECRET_KEY`,
/// `FIREBASE_PRIVATE_KEY`) in any Flutter environment file.
class Env {
  Env._();

  static const _featureFiles = <String>[
    'env/supabase.env',
    'env/auth.env',
    'env/maps.env',
    'env/booking.env',
    'env/payments.env',
    'env/notifications.env',
    'env/calls.env',
  ];

  /// Loads `.env` and all feature-scoped `env/*.env` files into [dotenv].
  /// Missing files or keys safely fall back to defaults.
  static Future<void> load() async {
    final merged = <String, String>{};

    Future<void> readFile(String path) async {
      try {
        final loader = DotEnv();
        await loader.load(fileName: path, isOptional: true);
        merged.addAll(loader.env);
      } catch (_) {
        // Safe fallback to defaults if an env file is unavailable.
      }
    }

    await readFile('.env');
    for (final file in _featureFiles) {
      await readFile(file);
    }

    try {
      await dotenv.load(
        fileName: '.env',
        isOptional: true,
        mergeWith: merged,
      );
    } catch (_) {
      dotenv.testLoad(mergeWith: merged);
    }
  }

  /// Initializes [dotenv] in tests without requiring asset loading.
  static void loadForTest([Map<String, String> overrides = const {}]) {
    dotenv.testLoad(
      mergeWith: {
        'APP_ENV': 'test',
        'APP_NAME': 'SIR TL3B',
        'DEFAULT_LOCALE': 'en',
        'SUPPORTED_LOCALES': 'en,fr,ar',
        'DEFAULT_TIMEZONE': 'Africa/Casablanca',
        'CURRENCY': 'MAD',
        'USE_MOCK_DATA': 'true',
        'SHOW_ROLE_SWITCHER': 'true',
        'AUTH_EMAIL_PASSWORD_ENABLED': 'true',
        'AUTH_EMAIL_VERIFICATION_ENABLED': 'true',
        'AUTH_GOOGLE_ENABLED': 'true',
        'EMAIL_VERIFICATION_CODE_LENGTH': '6',
        'EMAIL_VERIFICATION_RESEND_SECONDS': '60',
        ...overrides,
      },
    );
  }

  static String _str(String key, String fallback) {
    if (!dotenv.isInitialized) return fallback;
    final val = dotenv.env[key];
    if (val == null || val.trim().isEmpty) return fallback;
    return val.trim();
  }

  static bool _bool(String key, bool fallback) {
    final val = _str(key, '').toLowerCase();
    if (val == 'true' || val == '1' || val == 'yes') return true;
    if (val == 'false' || val == '0' || val == 'no') return false;
    return fallback;
  }

  static int _int(String key, int fallback) =>
      int.tryParse(_str(key, '')) ?? fallback;

  static double _double(String key, double fallback) =>
      double.tryParse(_str(key, '')) ?? fallback;

  // ── Core App ────────────────────────────────────────────────────────────────
  static String get appEnv => _str('APP_ENV', 'development');
  static String get appName => _str('APP_NAME', 'SIR TL3B');
  static String get defaultLocale => _str('DEFAULT_LOCALE', 'en');
  static List<String> get supportedLocales =>
      _str('SUPPORTED_LOCALES', 'en,fr,ar')
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
  static String get defaultTimezone =>
      _str('DEFAULT_TIMEZONE', 'Africa/Casablanca');
  static String get currency => _str('CURRENCY', 'MAD');
  static bool get useMockData => _bool('USE_MOCK_DATA', false);
  static bool get showRoleSwitcher => _bool('SHOW_ROLE_SWITCHER', false);

  // ── Supabase Public Configuration ───────────────────────────────────────────
  static String get supabaseUrl => _str('SUPABASE_URL', '');
  static String get supabasePublishableKey {
    final pub = _str('SUPABASE_PUBLISHABLE_KEY', '');
    if (pub.isNotEmpty) return pub;
    return _str('SUPABASE_ANON_KEY', '');
  }

  static String get supabaseAnonKey => supabasePublishableKey;
  static bool get hasSupabaseConfig =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;

  static String get storageBucketPitches =>
      _str('SUPABASE_STORAGE_BUCKET_PITCHES', 'pitch-images');
  static String get storageBucketAvatars =>
      _str('SUPABASE_STORAGE_BUCKET_AVATARS', 'avatars');
  static String get storageBucketTenantAssets =>
      _str('SUPABASE_STORAGE_BUCKET_TENANT_ASSETS', 'tenant-assets');

  // ── Clerk Primary Authentication Configuration (Email & Google Only) ────────
  /// Accepts the key under the names Clerk's dashboard "Quick copy" uses for other
  /// frameworks too (Next.js / Expo), since there is no Flutter entry there.
  static String get clerkPublishableKey {
    for (final k in const [
      'CLERK_PUBLISHABLE_KEY',
      'NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY',
      'EXPO_PUBLIC_CLERK_PUBLISHABLE_KEY',
    ]) {
      final v = _str(k, '');
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  /// Clerk Frontend API domain. Falls back to decoding it from the publishable key
  /// (`pk_test_<base64("<domain>$")>`).
  static String get clerkFrontendApiDomain {
    final explicit = _str('CLERK_FRONTEND_API_DOMAIN', '');
    if (explicit.isNotEmpty) return explicit;
    return clerkDomainFromPublishableKey(clerkPublishableKey);
  }

  static String clerkDomainFromPublishableKey(String key) {
    final m = RegExp(r'^pk_(test|live)_(.+)$').firstMatch(key.trim());
    if (m == null) return '';
    try {
      var b64 = m.group(2)!;
      b64 = b64.padRight(b64.length + (4 - b64.length % 4) % 4, '=');
      final decoded = utf8.decode(base64.decode(b64));
      return decoded.endsWith(r'$')
          ? decoded.substring(0, decoded.length - 1)
          : decoded;
    } catch (_) {
      return '';
    }
  }

  static bool get hasClerkConfig =>
      clerkPublishableKey.startsWith('pk_') && clerkFrontendApiDomain.isNotEmpty;

  static bool get authEmailPasswordEnabled =>
      _bool('AUTH_EMAIL_PASSWORD_ENABLED', true);
  static bool get authEmailVerificationEnabled =>
      _bool('AUTH_EMAIL_VERIFICATION_ENABLED', true);
  static bool get authGoogleEnabled => _bool('AUTH_GOOGLE_ENABLED', true);

  static String get googleWebClientId => _str('GOOGLE_WEB_CLIENT_ID', '');
  static String get googleIosClientId => _str('GOOGLE_IOS_CLIENT_ID', '');
  static String get googleAndroidClientId =>
      _str('GOOGLE_ANDROID_CLIENT_ID', '');

  static String get authRedirectUrl =>
      _str('AUTH_REDIRECT_URL', 'io.sirtl3b.app://login-callback');
  static int get emailVerificationCodeLength =>
      _int('EMAIL_VERIFICATION_CODE_LENGTH', 6);
  static int get emailVerificationResendSeconds =>
      _int('EMAIL_VERIFICATION_RESEND_SECONDS', 60);
  static String get clerkSyncFunction =>
      _str('CLERK_SYNC_FUNCTION', 'clerk-sync-profile');

  // ── Maps (MapTiler Cloud + MapLibre) ───────────────────────────────────────
  static String get maptilerApiKey => _str('MAPTILER_API_KEY', '');
  static String get maptilerStyleBaseUrl => _str(
        'MAPTILER_STYLE_URL',
        'https://api.maptiler.com/maps/streets-v4/style.json',
      );
  static bool get hasMapTilerConfig =>
      maptilerApiKey.isNotEmpty && maptilerApiKey != 'YOUR_MAPTILER_API_KEY';

  /// Full MapTiler Streets v4 style URL with runtime API key attached.
  static String get maptilerStyleUrl {
    if (!hasMapTilerConfig) return '';
    final sep = maptilerStyleBaseUrl.contains('?') ? '&' : '?';
    return '$maptilerStyleBaseUrl${sep}key=$maptilerApiKey';
  }

  static double get defaultMapLat => _double('DEFAULT_MAP_LAT', 33.5731);
  static double get defaultMapLng => _double('DEFAULT_MAP_LNG', -7.5898);
  static int get defaultSearchRadiusMeters =>
      _int('DEFAULT_SEARCH_RADIUS_METERS', 5000);

  // ── Booking & Arrival Verification ──────────────────────────────────────────
  static int get slotIntervalMinutes => _int('SLOT_INTERVAL_MINUTES', 60);
  static int get defaultBookingMinutes => _int('DEFAULT_BOOKING_MINUTES', 60);
  static int get maxBookingMinutes => _int('MAX_BOOKING_MINUTES', 180);
  static int get holdDurationMinutes => _int('HOLD_DURATION_MINUTES', 10);
  static int get bookingHorizonDays => _int('BOOKING_HORIZON_DAYS', 60);
  static int get checkinOpenMinutesBefore =>
      _int('CHECKIN_OPEN_MINUTES_BEFORE', 60);
  static int get noshowGraceMinutesAfter =>
      _int('NOSHOW_GRACE_MINUTES_AFTER', 15);
  static int get verificationPinLength => _int('VERIFICATION_PIN_LENGTH', 4);
  static int get verificationMaxPinAttempts =>
      _int('VERIFICATION_MAX_PIN_ATTEMPTS', 5);
  static int get disputeWindowDays => _int('DISPUTE_WINDOW_DAYS', 7);
  static int get reliabilityMinSample => _int('RELIABILITY_MIN_SAMPLE', 5);

  // ── Payments ────────────────────────────────────────────────────────────────
  static bool get onlinePaymentsEnabled =>
      _bool('ONLINE_PAYMENTS_ENABLED', false);
  static String get paymentProvider => _str('PAYMENT_PROVIDER', '');
  static String get paymentPublicKey => _str('PAYMENT_PUBLIC_KEY', '');
  static String get paymentReturnUrl => _str('PAYMENT_RETURN_URL', '');

  // ── Firebase Cloud Messaging (FCM Push Notifications ONLY) ──────────────────
  static bool get pushEnabled => _bool('PUSH_ENABLED', appEnv != 'test');
  static String get firebaseProjectId => _str('FIREBASE_PROJECT_ID', '');
  static String get firebaseMessagingSenderId =>
      _str('FIREBASE_MESSAGING_SENDER_ID', _str('FCM_SENDER_ID', ''));
  static String get firebaseStorageBucket =>
      _str('FIREBASE_STORAGE_BUCKET', '');

  static String get firebaseAndroidApiKey =>
      _str('FIREBASE_ANDROID_API_KEY', '');
  static String get firebaseAndroidAppId => _str('FIREBASE_ANDROID_APP_ID', '');

  static String get firebaseIosApiKey => _str('FIREBASE_IOS_API_KEY', '');
  static String get firebaseIosAppId => _str('FIREBASE_IOS_APP_ID', '');
  static String get firebaseIosBundleId =>
      _str('FIREBASE_IOS_BUNDLE_ID', 'com.example.sirtl3bApp');

  static String get firebaseWebApiKey => _str('FIREBASE_WEB_API_KEY', '');
  static String get firebaseWebAppId => _str('FIREBASE_WEB_APP_ID', '');
  static String get firebaseWebVapidKey => _str('FIREBASE_WEB_VAPID_KEY', '');

  static bool get hasFirebaseConfig =>
      firebaseProjectId.isNotEmpty && firebaseMessagingSenderId.isNotEmpty;

  // ── Booking-Based WebRTC Voice Calling (Free STUN + Configurable TURN) ─────
  static bool get voiceCallsEnabled => _bool('VOICE_CALLS_ENABLED', true);
  static List<String> get webrtcStunUrls => _str(
        'WEBRTC_STUN_URLS',
        'stun:stun.l.google.com:19302,stun:stun1.l.google.com:19302',
      )
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
  static String get webrtcTurnUrl => _str('WEBRTC_TURN_URL', '');
  static String get webrtcTurnUsername => _str('WEBRTC_TURN_USERNAME', '');
  static String get webrtcTurnCredential => _str('WEBRTC_TURN_CREDENTIAL', '');

  static List<Map<String, dynamic>> get webrtcIceServers {
    final servers = <Map<String, dynamic>>[
      if (webrtcStunUrls.isNotEmpty) {'urls': webrtcStunUrls},
    ];
    if (webrtcTurnUrl.isNotEmpty) {
      servers.add({
        'urls': webrtcTurnUrl,
        if (webrtcTurnUsername.isNotEmpty) 'username': webrtcTurnUsername,
        if (webrtcTurnCredential.isNotEmpty) 'credential': webrtcTurnCredential,
      });
    }
    return servers;
  }
}
