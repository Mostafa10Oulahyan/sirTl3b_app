import 'dart:convert';
import 'dart:js_interop';

import 'webrtc_engine.dart';

@JS('sirtl3bWebRtc.init')
external JSPromise<JSString> _jsWebRtcInit(
  String iceServersJson,
  JSFunction onIceCandidate,
  JSFunction onConnectionState,
);

@JS('sirtl3bWebRtc.createOffer')
external JSPromise<JSString> _jsWebRtcCreateOffer();

@JS('sirtl3bWebRtc.acceptOfferAndCreateAnswer')
external JSPromise<JSString> _jsWebRtcAcceptOffer(String sdp, String type);

@JS('sirtl3bWebRtc.setRemoteAnswer')
external JSPromise<JSString> _jsWebRtcSetRemoteAnswer(String sdp, String type);

@JS('sirtl3bWebRtc.addIceCandidate')
external JSPromise<JSBoolean> _jsWebRtcAddIceCandidate(String candidateJson);

@JS('sirtl3bWebRtc.setMuted')
external bool _jsWebRtcSetMuted(bool muted);

@JS('sirtl3bWebRtc.hangup')
external void _jsWebRtcHangup();

WebRtcAudioEngine buildPlatformWebRtcEngine() => _BrowserWebRtcAudioEngine();

class _BrowserWebRtcAudioEngine implements WebRtcAudioEngine {
  @override
  Future<({bool ok, String? error})> initialize({
    required List<Map<String, dynamic>> iceServers,
    required void Function(Map<String, dynamic> candidate) onIceCandidate,
    required void Function(String state) onConnectionState,
  }) async {
    try {
      final raw = (await _jsWebRtcInit(
        jsonEncode(iceServers),
        ((JSString json) {
          try {
            final parsed = jsonDecode(json.toDart);
            if (parsed is Map) {
              onIceCandidate(Map<String, dynamic>.from(parsed));
            }
          } catch (_) {}
        }).toJS,
        ((JSString state) {
          onConnectionState(state.toDart);
        }).toJS,
      ).toDart)
          .toDart;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return (ok: map['ok'] == true, error: map['error']?.toString());
    } catch (e) {
      return (ok: false, error: 'WebRTC unavailable: $e');
    }
  }

  @override
  Future<({bool ok, String? sdp, String? type, String? error})>
      createOffer() async {
    try {
      final raw = (await _jsWebRtcCreateOffer().toDart).toDart;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return (
        ok: map['ok'] == true,
        sdp: map['sdp']?.toString(),
        type: map['type']?.toString(),
        error: map['error']?.toString(),
      );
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
    try {
      final raw = (await _jsWebRtcAcceptOffer(sdp, type).toDart).toDart;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return (
        ok: map['ok'] == true,
        sdp: map['sdp']?.toString(),
        type: map['type']?.toString(),
        error: map['error']?.toString(),
      );
    } catch (e) {
      return (ok: false, sdp: null, type: null, error: e.toString());
    }
  }

  @override
  Future<bool> setRemoteAnswer({
    required String sdp,
    required String type,
  }) async {
    try {
      final raw = (await _jsWebRtcSetRemoteAnswer(sdp, type).toDart).toDart;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> addIceCandidate(Map<String, dynamic> candidate) async {
    try {
      return (await _jsWebRtcAddIceCandidate(jsonEncode(candidate)).toDart)
          .toDart;
    } catch (_) {
      return false;
    }
  }

  @override
  void setMuted(bool muted) {
    try {
      _jsWebRtcSetMuted(muted);
    } catch (_) {}
  }

  @override
  Future<void> setSpeakerphone(bool enabled) async {}

  @override
  void hangup() {
    try {
      _jsWebRtcHangup();
    } catch (_) {}
  }
}
