/**
 * SIR TL3B — Browser WebRTC Voice Engine Bridge (Flutter Web).
 * Uses native RTCPeerConnection + getUserMedia({ audio: true }) with
 * configurable STUN/TURN ICE servers from `env/calls.env`.
 */
(function () {
  let _pc = null;
  let _localStream = null;
  let _remoteAudio = null;
  let _muted = false;

  function ensureRemoteAudio() {
    if (!_remoteAudio) {
      _remoteAudio = document.createElement('audio');
      _remoteAudio.autoplay = true;
      _remoteAudio.playsInline = true;
      _remoteAudio.style.display = 'none';
      document.body.appendChild(_remoteAudio);
    }
    return _remoteAudio;
  }

  function cleanup() {
    try {
      if (_pc) {
        _pc.ontrack = null;
        _pc.onicecandidate = null;
        _pc.onconnectionstatechange = null;
        _pc.close();
      }
    } catch (_) {}
    _pc = null;

    try {
      if (_localStream) {
        _localStream.getTracks().forEach((t) => t.stop());
      }
    } catch (_) {}
    _localStream = null;

    try {
      if (_remoteAudio) {
        _remoteAudio.srcObject = null;
      }
    } catch (_) {}
    _muted = false;
  }

  window.sirtl3bWebRtc = {
    async init(iceServersJson, onIceCandidate, onConnectionState) {
      cleanup();
      try {
        const iceServers = JSON.parse(iceServersJson || '[]');
        _pc = new RTCPeerConnection({ iceServers });

        _localStream = await navigator.mediaDevices.getUserMedia({
          audio: {
            echoCancellation: true,
            noiseSuppression: true,
            autoGainControl: true,
          },
          video: false,
        });

        for (const track of _localStream.getAudioTracks()) {
          _pc.addTrack(track, _localStream);
        }

        _pc.ontrack = (ev) => {
          const audio = ensureRemoteAudio();
          if (ev.streams && ev.streams[0]) {
            audio.srcObject = ev.streams[0];
          } else if (ev.track) {
            audio.srcObject = new MediaStream([ev.track]);
          }
          audio.muted = false;
          audio.volume = 1.0;
          audio.play().catch(() => {});
        };

        _pc.onicecandidate = (ev) => {
          if (ev.candidate && typeof onIceCandidate === 'function') {
            onIceCandidate(JSON.stringify(ev.candidate.toJSON()));
          }
        };

        _pc.onconnectionstatechange = () => {
          if (_pc && typeof onConnectionState === 'function') {
            onConnectionState(String(_pc.connectionState || 'new'));
          }
        };

        return JSON.stringify({ ok: true });
      } catch (err) {
        cleanup();
        return JSON.stringify({
          ok: false,
          error: (err && err.message) || 'Microphone permission denied or WebRTC unavailable.',
        });
      }
    },

    async createOffer() {
      if (!_pc) return JSON.stringify({ ok: false, error: 'WebRTC not initialized' });
      const offer = await _pc.createOffer({ offerToReceiveAudio: true });
      await _pc.setLocalDescription(offer);
      return JSON.stringify({ ok: true, sdp: offer.sdp, type: offer.type });
    },

    async acceptOfferAndCreateAnswer(sdp, type) {
      if (!_pc) return JSON.stringify({ ok: false, error: 'WebRTC not initialized' });
      await _pc.setRemoteDescription(new RTCSessionDescription({ sdp, type: type || 'offer' }));
      const answer = await _pc.createAnswer();
      await _pc.setLocalDescription(answer);
      return JSON.stringify({ ok: true, sdp: answer.sdp, type: answer.type });
    },

    async setRemoteAnswer(sdp, type) {
      if (!_pc) return JSON.stringify({ ok: false, error: 'WebRTC not initialized' });
      await _pc.setRemoteDescription(new RTCSessionDescription({ sdp, type: type || 'answer' }));
      return JSON.stringify({ ok: true });
    },

    async addIceCandidate(candidateJson) {
      if (!_pc) return false;
      try {
        const candidate = JSON.parse(candidateJson);
        await _pc.addIceCandidate(new RTCIceCandidate(candidate));
        return true;
      } catch (_) {
        return false;
      }
    },

    setMuted(muted) {
      _muted = Boolean(muted);
      if (_localStream) {
        for (const track of _localStream.getAudioTracks()) {
          track.enabled = !_muted;
        }
      }
      return _muted;
    },

    hangup() {
      cleanup();
    },
  };
})();
