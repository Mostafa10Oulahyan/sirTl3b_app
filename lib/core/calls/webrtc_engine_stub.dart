import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../env/env.dart';
import 'webrtc_engine.dart';

WebRtcAudioEngine buildPlatformWebRtcEngine() {
  if (Env.appEnv == 'test') {
    return _TestStubWebRtcAudioEngine();
  }
  return _NativeWebRtcAudioEngine();
}

/// Native iOS & Android WebRTC audio engine backed by `flutter_webrtc`.
/// Explicitly configures iOS `AVAudioSession` (`playAndRecord` + `voiceChat` +
/// speaker/Bluetooth) and Android communication audio routing, enables remote
/// tracks at full volume, and wires live speakerphone switching.
class _NativeWebRtcAudioEngine implements WebRtcAudioEngine {
  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  final List<MediaStream> _remoteStreams = <MediaStream>[];
  final List<MediaStreamTrack> _remoteAudioTracks = <MediaStreamTrack>[];
  bool _muted = false;
  bool _speaker = true;

  Future<void> _configureNativeAudioRouting() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await Helper.setAppleAudioIOMode(
          AppleAudioIOMode.localAndRemote,
          preferSpeakerOutput: _speaker,
        );
        await Helper.ensureAudioSession();
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        await Helper.setAndroidAudioConfiguration(
          AndroidAudioConfiguration.communication,
        );
      }
      await Helper.setSpeakerphoneOn(_speaker);
    } catch (_) {}
  }

  void _attachRemoteAudioTrack(MediaStreamTrack track) {
    if (track.kind != 'audio') return;
    track.enabled = true;
    if (!_remoteAudioTracks.any((t) => t.id == track.id)) {
      _remoteAudioTracks.add(track);
    }
    unawaited(() async {
      try {
        await Helper.setVolume(1.0, track);
        await Helper.setSpeakerphoneOn(_speaker);
      } catch (_) {}
    }());
  }

  @override
  Future<({bool ok, String? error})> initialize({
    required List<Map<String, dynamic>> iceServers,
    required void Function(Map<String, dynamic> candidate) onIceCandidate,
    required void Function(String state) onConnectionState,
  }) async {
    try {
      await _disposeResources();
      onConnectionState('connecting');

      // Configure iOS AVAudioSession & Android communication routing BEFORE
      // capturing mic / attaching remote tracks so incoming audio is never muted.
      await _configureNativeAudioRouting();

      final stream = await navigator.mediaDevices.getUserMedia(<String, dynamic>{
        'audio': <String, dynamic>{
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': false,
      });
      _localStream = stream;

      final config = <String, dynamic>{
        'iceServers': iceServers,
        'sdpSemantics': 'unified-plan',
      };
      final pc = await createPeerConnection(config);
      _pc = pc;

      for (final track in stream.getAudioTracks()) {
        track.enabled = !_muted;
        await pc.addTrack(track, stream);
      }

      // Explicitly retain & enable remote audio tracks on both unified-plan
      // (`onTrack`) and legacy (`onAddStream`) callbacks.
      pc.onTrack = (RTCTrackEvent event) {
        _attachRemoteAudioTrack(event.track);
        for (final remoteStream in event.streams) {
          if (!_remoteStreams.any((s) => s.id == remoteStream.id)) {
            _remoteStreams.add(remoteStream);
          }
          for (final t in remoteStream.getAudioTracks()) {
            _attachRemoteAudioTrack(t);
          }
        }
      };

      pc.onAddStream = (MediaStream remoteStream) {
        if (!_remoteStreams.any((s) => s.id == remoteStream.id)) {
          _remoteStreams.add(remoteStream);
        }
        for (final t in remoteStream.getAudioTracks()) {
          _attachRemoteAudioTrack(t);
        }
      };

      pc.onIceCandidate = (RTCIceCandidate? candidate) {
        if (candidate == null || candidate.candidate == null) return;
        onIceCandidate(<String, dynamic>{
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        });
      };

      pc.onConnectionState = (RTCPeerConnectionState state) {
        final mapped = _mapPeerState(state);
        if (mapped == 'connected') {
          unawaited(_configureNativeAudioRouting());
        }
        onConnectionState(mapped);
      };

      pc.onIceConnectionState = (RTCIceConnectionState state) {
        switch (state) {
          case RTCIceConnectionState.RTCIceConnectionStateConnected:
          case RTCIceConnectionState.RTCIceConnectionStateCompleted:
            unawaited(_configureNativeAudioRouting());
            onConnectionState('connected');
            break;
          case RTCIceConnectionState.RTCIceConnectionStateFailed:
            onConnectionState('failed');
            break;
          case RTCIceConnectionState.RTCIceConnectionStateDisconnected:
            onConnectionState('disconnected');
            break;
          case RTCIceConnectionState.RTCIceConnectionStateClosed:
            onConnectionState('closed');
            break;
          default:
            break;
        }
      };

      return (ok: true, error: null);
    } catch (e) {
      await _disposeResources();
      return (
        ok: false,
        error: 'Microphone or WebRTC initialization failed: $e',
      );
    }
  }

  String _mapPeerState(RTCPeerConnectionState state) {
    switch (state) {
      case RTCPeerConnectionState.RTCPeerConnectionStateNew:
      case RTCPeerConnectionState.RTCPeerConnectionStateConnecting:
        return 'connecting';
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        return 'connected';
      case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        return 'disconnected';
      case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        return 'failed';
      case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
        return 'closed';
    }
  }

  @override
  Future<({bool ok, String? sdp, String? type, String? error})>
      createOffer() async {
    final pc = _pc;
    if (pc == null) {
      return (ok: false, sdp: null, type: null, error: 'Call not initialized');
    }
    try {
      final desc = await pc.createOffer(<String, dynamic>{
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': false,
      });
      await pc.setLocalDescription(desc);
      return (ok: true, sdp: desc.sdp, type: desc.type, error: null);
    } catch (e) {
      return (ok: false, sdp: null, type: null, error: e.toString());
    }
  }

  @override
  Future<({bool ok, String? sdp, String? type, String? error})>
      acceptOfferAndCreateAnswer({
    required String sdp,
    required String type,
  }) async {
    final pc = _pc;
    if (pc == null) {
      return (ok: false, sdp: null, type: null, error: 'Call not initialized');
    }
    try {
      await pc.setRemoteDescription(RTCSessionDescription(sdp, type));
      final answer = await pc.createAnswer(<String, dynamic>{
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': false,
      });
      await pc.setLocalDescription(answer);
      await _configureNativeAudioRouting();
      return (ok: true, sdp: answer.sdp, type: answer.type, error: null);
    } catch (e) {
      return (ok: false, sdp: null, type: null, error: e.toString());
    }
  }

  @override
  Future<bool> setRemoteAnswer({
    required String sdp,
    required String type,
  }) async {
    final pc = _pc;
    if (pc == null) return false;
    try {
      await pc.setRemoteDescription(RTCSessionDescription(sdp, type));
      await _configureNativeAudioRouting();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> addIceCandidate(Map<String, dynamic> candidate) async {
    final pc = _pc;
    if (pc == null) return false;
    try {
      final raw = candidate['candidate']?.toString();
      if (raw == null || raw.isEmpty) return false;
      final sdpMid = candidate['sdpMid']?.toString();
      final idxRaw = candidate['sdpMLineIndex'];
      final sdpMLineIndex = idxRaw is int ? idxRaw : int.tryParse('$idxRaw');
      await pc.addCandidate(RTCIceCandidate(raw, sdpMid, sdpMLineIndex));
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void setMuted(bool muted) {
    _muted = muted;
    final stream = _localStream;
    if (stream != null) {
      for (final track in stream.getAudioTracks()) {
        track.enabled = !muted;
        unawaited(Helper.setMicrophoneMute(muted, track).catchError((_) {}));
      }
    }
  }

  @override
  Future<void> setSpeakerphone(bool enabled) async {
    _speaker = enabled;
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await Helper.setAppleAudioIOMode(
          AppleAudioIOMode.localAndRemote,
          preferSpeakerOutput: enabled,
        );
      }
      await Helper.setSpeakerphoneOn(enabled);
    } catch (_) {}
  }

  @override
  void hangup() {
    _muted = false;
    _speaker = true;
    unawaited(_disposeResources());
  }

  Future<void> _disposeResources() async {
    _remoteAudioTracks.clear();
    for (final s in _remoteStreams) {
      try {
        await s.dispose();
      } catch (_) {}
    }
    _remoteStreams.clear();

    final stream = _localStream;
    _localStream = null;
    if (stream != null) {
      for (final track in stream.getTracks()) {
        try {
          await track.stop();
        } catch (_) {}
      }
      try {
        await stream.dispose();
      } catch (_) {}
    }
    final pc = _pc;
    _pc = null;
    if (pc != null) {
      try {
        await pc.close();
      } catch (_) {}
      try {
        await pc.dispose();
      } catch (_) {}
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await Helper.clearAndroidCommunicationDevice();
      } catch (_) {}
    }
  }
}

/// Deterministic VM test adapter used only when `APP_ENV=test`.
class _TestStubWebRtcAudioEngine implements WebRtcAudioEngine {
  bool _muted = false;
  bool _speaker = true;
  bool get isMuted => _muted;
  bool get isSpeakerOn => _speaker;

  @override
  Future<({bool ok, String? error})> initialize({
    required List<Map<String, dynamic>> iceServers,
    required void Function(Map<String, dynamic> candidate) onIceCandidate,
    required void Function(String state) onConnectionState,
  }) async {
    onConnectionState('connecting');
    return (ok: true, error: null);
  }

  @override
  Future<({bool ok, String? sdp, String? type, String? error})>
      createOffer() async {
    return (
      ok: true,
      sdp: 'v=0\r\no=- 0 2 IN IP4 127.0.0.1\r\ns=sirtl3b-audio\r\n',
      type: 'offer',
      error: null,
    );
  }

  @override
  Future<({bool ok, String? sdp, String? type, String? error})>
      acceptOfferAndCreateAnswer({
    required String sdp,
    required String type,
  }) async {
    return (
      ok: true,
      sdp: 'v=0\r\no=- 0 2 IN IP4 127.0.0.1\r\ns=sirtl3b-answer\r\n',
      type: 'answer',
      error: null,
    );
  }

  @override
  Future<bool> setRemoteAnswer({
    required String sdp,
    required String type,
  }) async =>
      true;

  @override
  Future<bool> addIceCandidate(Map<String, dynamic> candidate) async => true;

  @override
  void setMuted(bool muted) => _muted = muted;

  @override
  Future<void> setSpeakerphone(bool enabled) async => _speaker = enabled;

  @override
  void hangup() {
    _muted = false;
    _speaker = true;
  }
}
