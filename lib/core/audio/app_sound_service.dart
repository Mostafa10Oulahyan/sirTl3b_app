import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import '../env/env.dart';

/// Plays two completely separate audio cues across iOS, Android, and Web:
///   1. `assets/sounds/notif_ping.wav`    — crisp chime for booking/review notifications.
///   2. `assets/sounds/call_ringtone.wav` — looping phone ringtone for incoming voice calls.
///
/// The ringtone is stopped BEFORE WebRTC configures the voice-chat audio session
/// on iOS/Android so `audioplayers` never interferes with microphone/speaker audio.
class AppSoundService {
  AppSoundService._();

  static final AppSoundService instance = AppSoundService._();

  AudioPlayer? _notifPlayer;
  AudioPlayer? _ringPlayer;
  bool _ringing = false;

  bool get isRinging => _ringing;

  AudioPlayer _ensureNotifPlayer() {
    return _notifPlayer ??= AudioPlayer(playerId: 'sirtl3b_notif');
  }

  AudioPlayer _ensureRingPlayer() {
    return _ringPlayer ??= AudioPlayer(playerId: 'sirtl3b_ringtone');
  }

  /// Plays the short notification chime once (never interrupts an active call ringtone).
  Future<void> playNotificationSound() async {
    if (Env.appEnv == 'test' || _ringing) return;
    try {
      final player = _ensureNotifPlayer();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(0.9);
      await player.stop();
      await player.play(AssetSource('sounds/notif_ping.wav'));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SIRTL3B Sound] notification chime skipped: $e');
      }
    }
  }

  /// Starts the looping incoming-call ringtone (separate sound from notifications).
  Future<void> startCallRingtone() async {
    if (Env.appEnv == 'test' || _ringing) return;
    _ringing = true;
    try {
      final player = _ensureRingPlayer();
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setVolume(1.0);
      await player.stop();
      await player.play(AssetSource('sounds/call_ringtone.wav'));
    } catch (e) {
      _ringing = false;
      if (kDebugMode) {
        debugPrint('[SIRTL3B Sound] call ringtone skipped: $e');
      }
    }
  }

  /// Stops the incoming-call ringtone immediately and releases the audio focus
  /// before WebRTC takes over the voice-call audio session.
  Future<void> stopCallRingtone() async {
    _ringing = false;
    final player = _ringPlayer;
    if (player == null) return;
    try {
      await player.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    _ringing = false;
    try {
      await _notifPlayer?.dispose();
    } catch (_) {}
    try {
      await _ringPlayer?.dispose();
    } catch (_) {}
    _notifPlayer = null;
    _ringPlayer = null;
  }
}
