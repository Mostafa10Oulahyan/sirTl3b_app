import 'webrtc_engine.dart';

WebRtcAudioEngine buildPlatformWebRtcEngine() => _StubWebRtcAudioEngine();

/// Non-Web / VM test audio engine adapter.
/// Keeps signaling and call lifecycle deterministic in unit/widget tests and
/// provides a clean extension point for native `flutter_webrtc` bindings.
class _StubWebRtcAudioEngine implements WebRtcAudioEngine {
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
