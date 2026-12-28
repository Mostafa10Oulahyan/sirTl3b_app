import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import '../../data/db_types.dart';
import '../../data/repositories/device_repository.dart';
import '../auth/clerk_auth_service.dart';
import '../env/env.dart';

///Normalized push notification payload delivered by Firebase Cloud Messaging (FCM).
@immutable
class PushNotificationPayload {
  const PushNotificationPayload({
    required this.messageId,
    required this.title,
    required this.body,
    required this.data,
    required this.receivedAt,
  });

  final String messageId;
  final String title;
  final String body;
  final Map<String, String> data;
  final DateTime receivedAt;

  String get notificationType => data['type'] ?? '';
  String get entityType => data['entity_type'] ?? '';
  String get entityId => data['entity_id'] ?? data['booking_id'] ?? '';

  /// Maps an FCM notification payload to an in-app navigation target.
  String resolveNavigationTarget() {
    switch (notificationType) {
      case 'booking_confirmed':
      case 'booking_rejected':
      case 'booking_cancelled':
      case 'booking_reminder':
      case 'booking_verification_ready':
      case 'booking_checked_in':
      case 'booking_no_show_recorded':
        return 'bookings';
      case 'booking_no_show_disputed':
      case 'booking_no_show_dispute_resolved':
        return 'disputes';
      case 'staff_invitation':
        return 'workspaces';
      default:
        return 'notifications';
    }
  }

  factory PushNotificationPayload.fromRemoteMessage(RemoteMessage msg) {
    final stringData = <String, String>{};
    msg.data.forEach((k, v) {
      if (v != null) stringData[k] = v.toString();
    });
    return PushNotificationPayload(
      messageId:
          msg.messageId ?? 'fcm_${DateTime.now().millisecondsSinceEpoch}',
      title: msg.notification?.title ?? stringData['title'] ?? 'SIR TL3B',
      body: msg.notification?.body ?? stringData['body'] ?? '',
      data: stringData,
      receivedAt: msg.sentTime ?? DateTime.now().toUtc(),
    );
  }
}

/// Top-level background FCM handler (required by `firebase_messaging` to be a top-level function
/// annotated with `@pragma('vm:entry-point')`).
final List<PushNotificationPayload> recordedBackgroundNotifications =
    <PushNotificationPayload>[];

@pragma('vm:entry-point')
Future<void> sirtl3bFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  try {
    if (Firebase.apps.isEmpty) {
      final opts = Env.hasFirebaseConfig
          ? FcmService.buildFirebaseOptionsFromEnv()
          : null;
      if (opts != null) {
        await Firebase.initializeApp(options: opts);
      } else {
        await Firebase.initializeApp();
      }
    }
  } catch (_) {
    // Safe fallback if native plist/google-services initialized default app.
  }
  recordedBackgroundNotifications.add(
    PushNotificationPayload.fromRemoteMessage(message),
  );
}

/// Abstract gateway over Firebase Cloud Messaging so automated tests can simulate
/// token registration, token refresh, foreground, background, and notification tap events
/// without requiring native platform channels.
abstract class FcmMessagingGateway {
  Stream<String> get onTokenRefresh;
  Stream<PushNotificationPayload> get onForegroundMessage;
  Stream<PushNotificationPayload> get onNotificationTap;

  Future<bool> initialize();
  Future<bool> requestPermission();
  Future<String?> getToken();
  Future<PushNotificationPayload?> getInitialTapMessage();
  Future<void> deleteToken();
  void dispose();
}

/// Production gateway backed by `firebase_core` + `firebase_messaging` (push notifications ONLY).
class LiveFirebaseMessagingGateway implements FcmMessagingGateway {
  final StreamController<String> _tokenRefreshCtrl =
      StreamController<String>.broadcast();
  final StreamController<PushNotificationPayload> _foregroundCtrl =
      StreamController<PushNotificationPayload>.broadcast();
  final StreamController<PushNotificationPayload> _tapCtrl =
      StreamController<PushNotificationPayload>.broadcast();

  StreamSubscription<String>? _tokenSub;
  StreamSubscription<RemoteMessage>? _fgSub;
  StreamSubscription<RemoteMessage>? _tapSub;
  String? _latestRegisteredToken;
  bool _ready = false;

  @override
  Stream<String> get onTokenRefresh => _tokenRefreshCtrl.stream;

  @override
  Stream<PushNotificationPayload> get onForegroundMessage =>
      _foregroundCtrl.stream;

  @override
  Stream<PushNotificationPayload> get onNotificationTap => _tapCtrl.stream;

  @override
  Future<bool> initialize() async {
    if (_ready) return true;
    if (!Env.pushEnabled) return false;

    try {
      if (Firebase.apps.isEmpty) {
        final opts = FcmService.buildFirebaseOptionsFromEnv();
        if (opts != null) {
          await Firebase.initializeApp(options: opts);
        } else {
          await Firebase.initializeApp();
        }
      }

      FirebaseMessaging.onBackgroundMessage(
        sirtl3bFirebaseMessagingBackgroundHandler,
      );

      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      _tokenSub = FirebaseMessaging.instance.onRegistered.listen((token) {
        _latestRegisteredToken = token;
        _tokenRefreshCtrl.add(token);
      });
      _fgSub = FirebaseMessaging.onMessage.listen((msg) {
        _foregroundCtrl.add(PushNotificationPayload.fromRemoteMessage(msg));
      });
      _tapSub = FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        _tapCtrl.add(PushNotificationPayload.fromRemoteMessage(msg));
      });

      _ready = true;
      return true;
    } catch (_) {
      _ready = false;
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<String?> getToken() async {
    if (!_ready) return null;
    if (_latestRegisteredToken != null && _latestRegisteredToken!.isNotEmpty) {
      return _latestRegisteredToken;
    }
    final nextRegistered = FirebaseMessaging.instance.onRegistered.first.timeout(
      const Duration(seconds: 10),
      onTimeout: () => _latestRegisteredToken ?? '',
    );
    if (kIsWeb && Env.firebaseWebVapidKey.isNotEmpty) {
      await FirebaseMessaging.instance.register(
        vapidKey: Env.firebaseWebVapidKey,
      );
    } else {
      await FirebaseMessaging.instance.register();
    }
    final resolved = await nextRegistered;
    return resolved.isEmpty ? _latestRegisteredToken : resolved;
  }

  @override
  Future<PushNotificationPayload?> getInitialTapMessage() async {
    if (!_ready) return null;
    final msg = await FirebaseMessaging.instance.getInitialMessage();
    if (msg == null) return null;
    return PushNotificationPayload.fromRemoteMessage(msg);
  }

  @override
  Future<void> deleteToken() async {
    if (!_ready) return;
    _latestRegisteredToken = null;
    await FirebaseMessaging.instance.unregister();
  }

  @override
  void dispose() {
    _tokenSub?.cancel();
    _fgSub?.cancel();
    _tapSub?.cancel();
    _tokenRefreshCtrl.close();
    _foregroundCtrl.close();
    _tapCtrl.close();
  }
}

/// Deterministic in-memory FCM gateway for local dev and automated unit/widget tests.
class MockFcmMessagingGateway implements FcmMessagingGateway {
  MockFcmMessagingGateway({
    this.initialToken = 'fcm_mock_token_sirtl3b_device_0001',
    this.permissionGranted = true,
    this.initialTapPayload,
  }) : _currentToken = initialToken;

  final String initialToken;
  bool permissionGranted;
  String? _currentToken;
  PushNotificationPayload? initialTapPayload;

  final StreamController<String> _tokenRefreshCtrl =
      StreamController<String>.broadcast();
  final StreamController<PushNotificationPayload> _foregroundCtrl =
      StreamController<PushNotificationPayload>.broadcast();
  final StreamController<PushNotificationPayload> _tapCtrl =
      StreamController<PushNotificationPayload>.broadcast();

  @override
  Stream<String> get onTokenRefresh => _tokenRefreshCtrl.stream;

  @override
  Stream<PushNotificationPayload> get onForegroundMessage =>
      _foregroundCtrl.stream;

  @override
  Stream<PushNotificationPayload> get onNotificationTap => _tapCtrl.stream;

  @override
  Future<bool> initialize() async => true;

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<String?> getToken() async => permissionGranted ? _currentToken : null;

  @override
  Future<PushNotificationPayload?> getInitialTapMessage() async =>
      initialTapPayload;

  @override
  Future<void> deleteToken() async {
    _currentToken = null;
  }

  void simulateTokenRefresh(String newToken) {
    _currentToken = newToken;
    _tokenRefreshCtrl.add(newToken);
  }

  void simulateForegroundNotification(PushNotificationPayload payload) {
    _foregroundCtrl.add(payload);
  }

  void simulateNotificationTap(PushNotificationPayload payload) {
    _tapCtrl.add(payload);
  }

  @override
  void dispose() {
    _tokenRefreshCtrl.close();
    _foregroundCtrl.close();
    _tapCtrl.close();
  }
}

/// SIR TL3B Firebase Cloud Messaging Service (Push Notifications ONLY).
///
/// Associates device tokens strictly with authenticated Clerk user identities
/// (`public.user_devices`), handles foreground, background, and notification tap
/// navigation, refreshes rotated tokens, and deactivates tokens on sign-out.
class FcmService extends ChangeNotifier {
  FcmService({
    required this.deviceRepository,
    FcmMessagingGateway? gateway,
    this.onForegroundNotification,
    this.onNavigateFromNotificationTap,
    this.platformOverride,
    this.deviceName = 'SIR TL3B Mobile',
  }) : _gateway = gateway ??
            (Env.pushEnabled && !Env.useMockData
                ? LiveFirebaseMessagingGateway()
                : MockFcmMessagingGateway());

  final DeviceRepository deviceRepository;
  final FcmMessagingGateway _gateway;
  final String? platformOverride;
  final String deviceName;

  void Function(PushNotificationPayload payload)? onForegroundNotification;
  void Function(String targetRoute, PushNotificationPayload payload)?
      onNavigateFromNotificationTap;

  StreamSubscription<String>? _refreshSub;
  StreamSubscription<PushNotificationPayload>? _fgSub;
  StreamSubscription<PushNotificationPayload>? _tapSub;

  bool _initialized = false;
  String? _activeToken;
  ClerkAuthUser? _boundUser;
  DbUserDevice? _registeredDevice;
  final List<PushNotificationPayload> _foregroundInbox = [];
  final List<PushNotificationPayload> _backgroundInbox = [];
  String? _lastTappedRoute;

  bool get isInitialized => _initialized;
  String? get activeToken => _activeToken;
  DbUserDevice? get registeredDevice => _registeredDevice;
  List<PushNotificationPayload> get foregroundNotifications =>
      List.unmodifiable(_foregroundInbox);
  List<PushNotificationPayload> get backgroundNotifications =>
      List.unmodifiable(_backgroundInbox);
  String? get lastTappedRoute => _lastTappedRoute;

  String get currentPlatform {
    if (platformOverride != null) return platformOverride!;
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => 'ios',
      _ => 'android',
    };
  }

  /// Builds [FirebaseOptions] from `env/notifications.env` so cloud iOS builds (Codemagic)
  /// work cleanly without requiring a committed `GoogleService-Info.plist`.
  static FirebaseOptions? buildFirebaseOptionsFromEnv() {
    if (!Env.hasFirebaseConfig) return null;
    if (kIsWeb) {
      if (Env.firebaseWebApiKey.isEmpty || Env.firebaseWebAppId.isEmpty) {
        return null;
      }
      return FirebaseOptions(
        apiKey: Env.firebaseWebApiKey,
        appId: Env.firebaseWebAppId,
        messagingSenderId: Env.firebaseMessagingSenderId,
        projectId: Env.firebaseProjectId,
        storageBucket: Env.firebaseStorageBucket.isEmpty
            ? null
            : Env.firebaseStorageBucket,
      );
    }

    if (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      if (Env.firebaseIosApiKey.isEmpty || Env.firebaseIosAppId.isEmpty) {
        return null;
      }
      return FirebaseOptions(
        apiKey: Env.firebaseIosApiKey,
        appId: Env.firebaseIosAppId,
        messagingSenderId: Env.firebaseMessagingSenderId,
        projectId: Env.firebaseProjectId,
        iosBundleId: Env.firebaseIosBundleId,
        storageBucket: Env.firebaseStorageBucket.isEmpty
            ? null
            : Env.firebaseStorageBucket,
      );
    }

    if (Env.firebaseAndroidApiKey.isEmpty ||
        Env.firebaseAndroidAppId.isEmpty) {
      return null;
    }
    return FirebaseOptions(
      apiKey: Env.firebaseAndroidApiKey,
      appId: Env.firebaseAndroidAppId,
      messagingSenderId: Env.firebaseMessagingSenderId,
      projectId: Env.firebaseProjectId,
      storageBucket: Env.firebaseStorageBucket.isEmpty
          ? null
          : Env.firebaseStorageBucket,
    );
  }

  Future<void> initialize() async {
    if (_initialized) return;
    final ok = await _gateway.initialize();
    if (!ok) return;

    _refreshSub = _gateway.onTokenRefresh.listen((newToken) async {
      await _handleTokenRefresh(newToken);
    });

    _fgSub = _gateway.onForegroundMessage.listen((payload) {
      _foregroundInbox.insert(0, payload);
      onForegroundNotification?.call(payload);
      notifyListeners();
    });

    _tapSub = _gateway.onNotificationTap.listen(_handleTap);

    final initialTap = await _gateway.getInitialTapMessage();
    if (initialTap != null) {
      _handleTap(initialTap);
    }

    _initialized = true;
    notifyListeners();
  }

  void _handleTap(PushNotificationPayload payload) {
    final route = payload.resolveNavigationTarget();
    _lastTappedRoute = route;
    onNavigateFromNotificationTap?.call(route, payload);
    notifyListeners();
  }

  /// Processes a background notification into the service's background history.
  Future<void> handleBackgroundPayload(PushNotificationPayload payload) async {
    _backgroundInbox.insert(0, payload);
    notifyListeners();
  }

  /// Registers the device's FCM token in Supabase `public.user_devices` for [user].
  /// Requires [user.canAccessApp] (verified Clerk email address).
  Future<DbUserDevice?> bindAuthenticatedUser(ClerkAuthUser user) async {
    if (!user.canAccessApp) return null;
    await initialize();
    if (!_initialized) return null;

    _boundUser = user;
    final granted = await _gateway.requestPermission();
    if (!granted) return null;

    final token = await _gateway.getToken();
    if (token == null || token.trim().isEmpty) return null;

    _activeToken = token.trim();
    _registeredDevice = await deviceRepository.registerDevice(
      caller: user,
      fcmToken: _activeToken!,
      platform: currentPlatform,
      deviceName: deviceName,
    );
    notifyListeners();
    return _registeredDevice;
  }

  Future<void> _handleTokenRefresh(String newToken) async {
    final user = _boundUser;
    final previousToken = _activeToken;
    final cleanNew = newToken.trim();
    if (cleanNew.isEmpty) return;

    if (user != null && previousToken != null && previousToken != cleanNew) {
      await deviceRepository.deactivateInvalidToken(
        callerClerkUserId: user.clerkUserId,
        fcmToken: previousToken,
      );
    }

    _activeToken = cleanNew;
    if (user != null && user.canAccessApp) {
      _registeredDevice = await deviceRepository.registerDevice(
        caller: user,
        fcmToken: cleanNew,
        platform: currentPlatform,
        deviceName: deviceName,
      );
    }
    notifyListeners();
  }

  /// Deactivates the current device token in Supabase and clears local FCM binding on sign-out.
  Future<void> unbindOnSignOut(ClerkAuthUser? user) async {
    final clerkId = user?.clerkUserId ?? _boundUser?.clerkUserId;
    final token = _activeToken;
    if (clerkId != null && token != null) {
      await deviceRepository.unregisterDevice(
        callerClerkUserId: clerkId,
        fcmToken: token,
      );
    }
    await _gateway.deleteToken();
    _activeToken = null;
    _boundUser = null;
    _registeredDevice = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _refreshSub?.cancel();
    _fgSub?.cancel();
    _tapSub?.cancel();
    _gateway.dispose();
    super.dispose();
  }
}
