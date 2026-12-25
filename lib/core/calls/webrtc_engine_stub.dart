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
/// Uses the same STUN/TURN configuration (`env/calls.env`) and signaling flow
/// as the Web browser engine so calls work seamlessly across Web, iOS, and Android.
class _NativeWebRtcAudioEngine implements WebRtcAudioEngine {
  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  bool _muted = false;

  @override
  Future<({bool ok, String? error})> initialize({
    required List<Map<String, dynamic>> iceServers,
    required void Function(Map<String, dynamic> candidate) onIceCandidate,
    required void Function(String state) onConnectionState,
  }) async {
    try {
      await _disposeResources();
      onConnectionState('connecting');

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

      pc.onIceCandidate = (RTCIceCandidate? candidate) {
        if (candidate == null || candidate.candidate == null) return;
        onIceCandidate(<String, dynamic>{
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        });
      };

      pc.onConnectionState = (RTCPeerConnectionState state) {
        onConnectionState(_mapPeerState(state));
      };

      pc.onIceConnectionState = (RTCIceConnectionState state) {
        switch (state) {
          case RTCIceConnectionState.RTCIceConnectionStateConnected:
          case RTCIceConnectionState.RTCIceConnectionStateCompleted:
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
      }
    }
  }

  @override
  void hangup() {
    _muted = false;
    _disposeResources();
  }

  Future<void> _disposeResources() async {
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
  }
}

/// Deterministic VM test adapter used only when `APP_ENV=test`.
class _TestStubWebRtcAudioEngine implements WebRtcAudioEngine {
  bool _muted = false;
  bool get isMuted => _muted;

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
  void hangup() => _muted = false;
}
