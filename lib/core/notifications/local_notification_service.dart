import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../audio/app_sound_service.dart';
import '../env/env.dart';

/// Cross-platform OS notification service with TWO distinct channels & sounds:
///   1. `sirtl3b_notifications` -> crisp chime (`notif_ping.wav`) for bookings/reviews/updates
///   2. `sirtl3b_calls`         -> phone ringtone (`call_ringtone.wav`) for incoming voice calls
///
/// Works on iOS (including Sideloadly unsigned IPAs via UNUserNotificationCenter),
/// Android (NotificationCompat channels), and Web (in-app audio chime/ringtone).
class LocalNotificationService {
  LocalNotificationService._();

  static final LocalNotificationService instance = LocalNotificationService._();

  static const String generalChannelId = 'sirtl3b_notifications';
  static const String generalChannelName = 'Booking & Venue Notifications';
  static const String callChannelId = 'sirtl3b_calls';
  static const String callChannelName = 'Incoming Voice Calls';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  void Function(String? payload)? onNotificationTap;

  Future<void> initialize({
    void Function(String? payload)? onTap,
  }) async {
    onNotificationTap = onTap;
    if (_initialized || Env.appEnv == 'test') return;
    if (kIsWeb) {
      // Never auto-request Web Notification permission on page load (browsers block it).
      _initialized = true;
      return;
    }

    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
        defaultPresentAlert: true,
        defaultPresentBanner: true,
        defaultPresentList: true,
        defaultPresentSound: true,
        defaultPresentBadge: true,
      );

      await _plugin.initialize(
        settings: const InitializationSettings(
          android: androidInit,
          iOS: darwinInit,
          macOS: darwinInit,
        ),
        onDidReceiveNotificationResponse: (resp) {
          onNotificationTap?.call(resp.payload);
        },
      );

      // Request Android 13+ notification permission & create both distinct channels.
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        try {
          await androidPlugin.requestNotificationsPermission();
        } catch (_) {}
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            generalChannelId,
            generalChannelName,
            description: 'Booking requests, confirmations, and reviews',
            importance: Importance.high,
            playSound: true,
            sound: RawResourceAndroidNotificationSound('notif_ping'),
            audioAttributesUsage: AudioAttributesUsage.notification,
          ),
        );
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            callChannelId,
            callChannelName,
            description: 'Incoming WebRTC voice calls between players and venues',
            importance: Importance.max,
            playSound: true,
            sound: RawResourceAndroidNotificationSound('call_ringtone'),
            audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
          ),
        );
      }

      // Explicitly request iOS alert + badge + sound permission.
      final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (iosPlugin != null) {
        try {
          await iosPlugin.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );
        } catch (_) {}
      }

      _initialized = true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SIRTL3B LocalNotif] init failed: $e');
      }
    }
  }

  /// Displays a booking / venue OS notification using the dedicated notification chime.
  Future<void> showGeneralNotification({
    required String uniqueId,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (Env.appEnv == 'test') return;
    // Play crisp in-app notification chime (distinct from call ringtone).
    unawaited(AppSoundService.instance.playNotificationSound());

    if (kIsWeb || !_initialized) return;
    try {
      final notifId = uniqueId.hashCode & 0x7FFFFFFF;
      await _plugin.show(
        id: notifId,
        title: title,
        body: body,
        payload: payload,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            generalChannelId,
            generalChannelName,
            channelDescription: 'Booking requests, confirmations, and reviews',
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
            sound: RawResourceAndroidNotificationSound('notif_ping'),
            audioAttributesUsage: AudioAttributesUsage.notification,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentList: true,
            presentSound: true,
            sound: 'notif_ping.wav',
            interruptionLevel: InterruptionLevel.active,
          ),
        ),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SIRTL3B LocalNotif] showGeneral failed: $e');
      }
    }
  }

  /// Displays a high-priority incoming voice call OS notification using the separate ringtone.
  Future<void> showIncomingCallNotification({
    required String callId,
    required String callerName,
    required String pitchName,
  }) async {
    if (Env.appEnv == 'test') return;
    // Start looping phone ringtone (separate from notification chime).
    unawaited(AppSoundService.instance.startCallRingtone());

    if (kIsWeb || !_initialized) return;
    try {
      final notifId = ('call_$callId').hashCode & 0x7FFFFFFF;
      await _plugin.show(
        id: notifId,
        title: 'Incoming voice call · $callerName',
        body: '$pitchName · Tap to answer in SIR TL3B',
        payload: 'call:$callId',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            callChannelId,
            callChannelName,
            channelDescription: 'Incoming WebRTC voice calls',
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.call,
            fullScreenIntent: true,
            ongoing: true,
            autoCancel: true,
            playSound: true,
            sound: RawResourceAndroidNotificationSound('call_ringtone'),
            audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentList: true,
            presentSound: true,
            sound: 'call_ringtone.wav',
            interruptionLevel: InterruptionLevel.timeSensitive,
          ),
        ),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SIRTL3B LocalNotif] showCall failed: $e');
      }
    }
  }

  /// Stops ringtone and removes any active incoming-call OS banner.
  Future<void> cancelCallNotification(String? callId) async {
    await AppSoundService.instance.stopCallRingtone();
    if (kIsWeb || !_initialized || callId == null || callId.isEmpty) return;
    try {
      final notifId = ('call_$callId').hashCode & 0x7FFFFFFF;
      await _plugin.cancel(id: notifId);
    } catch (_) {}
  }
}
