import 'webrtc_engine_stub.dart'
    if (dart.library.js_interop) 'webrtc_engine_web.dart';

/// Platform-adaptive WebRTC audio engine.
/// - **Web:** Uses native browser `RTCPeerConnection` + `getUserMedia({ audio: true })`
///   via `web/webrtc_bridge.js` with STUN/TURN servers from `env/calls.env`.
/// - **Android / iOS / VM tests:** Clean adapter ready for native audio sessions
///   and deterministic unit/widget testing.
abstract class WebRtcAudioEngine {
  Future<({bool ok, String? error})> initialize({
    required List<Map<String, dynamic>> iceServers,
    required void Function(Map<String, dynamic> candidate) onIceCandidate,
    required void Function(String state) onConnectionState,
  });

  Future<({bool ok, String? sdp, String? type, String? error})> createOffer();

  Future<({bool ok, String? sdp, String? type, String? error})>
      acceptOfferAndCreateAnswer({
    required String sdp,
    required String type,
  });

  Future<bool> setRemoteAnswer({required String sdp, required String type});

  Future<bool> addIceCandidate(Map<String, dynamic> candidate);

  void setMuted(bool muted);

  Future<void> setSpeakerphone(bool enabled);

  void hangup();
}

WebRtcAudioEngine createWebRtcAudioEngine() => buildPlatformWebRtcEngine();
