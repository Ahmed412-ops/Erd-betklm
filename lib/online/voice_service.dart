import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';

import 'room_service.dart';

/// إعدادات خوادم الاتصال الصوتي.
///
/// STUN العام بيكفي أغلب الشبكات. بعض الشبكات (NAT صعب، زي
/// شبكات موبايل معينة) الصوت بينها ما بيوصلش من غير خادم TURN
/// وسيط؛ لو حصل كده ضيف بيانات TURN هنا (خدمة مدفوعة أو خادم
/// خاص) بالشكل:
/// {'urls': 'turn:example.com:3478', 'username': '...', 'credential': '...'}
const List<Map<String, dynamic>> turnServers = [];

const Map<String, dynamic> _iceConfig = {
  'iceServers': [
    {'urls': 'stun:stun.l.google.com:19302'},
    {'urls': 'stun:stun1.l.google.com:19302'},
    ...turnServers,
  ],
  'sdpSemantics': 'unified-plan',
};

enum VoiceStatus {
  /// لسه ما اتفتحش أو اللاعب اختار يلعب من غير صوت.
  off,

  /// بيجهز المايك والاتصالات.
  starting,

  /// المايك مفتوح والصوت شغال (أو بيحاول يوصل).
  on,

  /// إذن المايك مرفوض: بيسمع بس، واللعب شغال عادي.
  listenOnly,

  /// الصوت فشل عنده، واللعب شغال عادي من غيره.
  failed,
}

class VoiceState {
  const VoiceState({
    this.status = VoiceStatus.off,
    this.muted = false,
    this.speakingUids = const {},
    this.connectedUids = const {},
  });

  final VoiceStatus status;
  final bool muted;

  /// مين بيتكلم دلوقتي (شامل صاحب الجهاز لو مايكه مفتوح).
  final Set<String> speakingUids;

  /// مين الاتصال الصوتي معاه قائم فعلًا.
  final Set<String> connectedUids;

  VoiceState copyWith({
    VoiceStatus? status,
    bool? muted,
    Set<String>? speakingUids,
    Set<String>? connectedUids,
  }) => VoiceState(
    status: status ?? this.status,
    muted: muted ?? this.muted,
    speakingUids: speakingUids ?? this.speakingUids,
    connectedUids: connectedUids ?? this.connectedUids,
  );
}

class _Peer {
  _Peer(this.pc);
  final RTCPeerConnection pc;
  bool remoteSet = false;
  final List<RTCIceCandidate> pendingCandidates = [];
  int restartAttempts = 0;
  Timer? restartTimer;
}

/// مكالمة صوتية مفتوحة بين بشر الغرفة (mesh): كل جهاز متصل
/// بكل جهاز تاني مباشرة، وإشارة الاتصال بتعدي على Firestore.
/// البوتات مالهمش صوت. أي فشل صوتي ما بيوقعش اللعب.
class VoiceRoom {
  VoiceRoom({required this.service, required this.code, required this.myUid});

  final RoomService service;
  final String code;
  final String myUid;

  final ValueNotifier<VoiceState> state = ValueNotifier(const VoiceState());
  final Map<String, _Peer> _peers = {};
  MediaStream? _localStream;
  StreamSubscription<dynamic>? _signalSub;
  Timer? _statsTimer;
  bool _disposed = false;
  Set<String> _wantedPeers = {};

  bool get _active =>
      state.value.status == VoiceStatus.on ||
      state.value.status == VoiceStatus.listenOnly ||
      state.value.status == VoiceStatus.starting;

  /// فتح المايك وبدء الاتصالات. إذن المايك بيطلب هنا بعد ما
  /// الواجهة تشرح بالعربي؛ الرفض بيخليه يسمع بس.
  Future<void> start() async {
    if (_active || _disposed) return;
    state.value = state.value.copyWith(status: VoiceStatus.starting);
    try {
      final permission = await Permission.microphone.request();
      if (permission.isGranted) {
        _localStream = await navigator.mediaDevices.getUserMedia({
          'audio': {
            'echoCancellation': true,
            'noiseSuppression': true,
            'autoGainControl': true,
          },
          'video': false,
        });
        state.value = state.value.copyWith(status: VoiceStatus.on);
      } else {
        state.value = state.value.copyWith(status: VoiceStatus.listenOnly);
      }
      try {
        await Helper.setSpeakerphoneOn(true);
      } catch (_) {
        // إخراج الصوت الافتراضي هيشتغل.
      }
      _signalSub ??= service
          .watchSignals(code)
          .listen(_onSignals, onError: (_) {});
      _statsTimer ??= Timer.periodic(
        const Duration(milliseconds: 500),
        (_) => _pollSpeaking(),
      );
      await _syncPeers();
    } catch (_) {
      state.value = state.value.copyWith(status: VoiceStatus.failed);
    }
  }

  /// تحديث قائمة البشر الموجودين في الغرفة (من غيري ومن غير بوتات).
  Future<void> syncPeers(Set<String> humanUids) async {
    _wantedPeers = humanUids.difference({myUid});
    if (_active) await _syncPeers();
  }

  Future<void> _syncPeers() async {
    for (final uid in _peers.keys.toList()) {
      if (!_wantedPeers.contains(uid)) await _closePeer(uid);
    }
    for (final uid in _wantedPeers) {
      if (!_peers.containsKey(uid)) await _createPeer(uid);
    }
  }

  Future<void> _createPeer(String peerUid) async {
    try {
      final pc = await createPeerConnection(_iceConfig);
      final peer = _Peer(pc);
      _peers[peerUid] = peer;
      final local = _localStream;
      if (local != null) {
        for (final track in local.getAudioTracks()) {
          await pc.addTrack(track, local);
        }
      } else {
        // بيسمع بس: خط صوت استقبال فقط.
        await pc.addTransceiver(
          kind: RTCRtpMediaType.RTCRtpMediaTypeAudio,
          init: RTCRtpTransceiverInit(direction: TransceiverDirection.RecvOnly),
        );
      }
      pc.onIceCandidate = (candidate) {
        service
            .sendSignal(
              code,
              toUid: peerUid,
              type: 'candidate',
              payload: {
                'candidate': candidate.candidate,
                'sdpMid': candidate.sdpMid,
                'sdpMLineIndex': candidate.sdpMLineIndex,
              },
            )
            .catchError((_) {});
      };
      pc.onIceConnectionState = (iceState) {
        _refreshConnected();
        if (iceState == RTCIceConnectionState.RTCIceConnectionStateFailed ||
            iceState ==
                RTCIceConnectionState.RTCIceConnectionStateDisconnected) {
          _scheduleRestart(peerUid);
        }
      };
      pc.onConnectionState = (_) => _refreshConnected();
      // اللي uid بتاعه أصغر هو اللي يبدأ العرض، عشان ما يحصلش
      // عرضين متقابلين في نفس الوقت.
      if (myUid.compareTo(peerUid) < 0) {
        await _sendOffer(peerUid);
      }
    } catch (_) {
      _peers.remove(peerUid);
    }
  }

  Future<void> _sendOffer(String peerUid, {bool iceRestart = false}) async {
    final peer = _peers[peerUid];
    if (peer == null) return;
    try {
      final offer = await peer.pc.createOffer({
        'offerToReceiveAudio': true,
        if (iceRestart) 'iceRestart': true,
      });
      await peer.pc.setLocalDescription(offer);
      await service.sendSignal(
        code,
        toUid: peerUid,
        type: 'offer',
        payload: {'sdp': offer.sdp, 'type': offer.type},
      );
    } catch (_) {}
  }

  void _scheduleRestart(String peerUid) {
    final peer = _peers[peerUid];
    if (peer == null || _disposed) return;
    if (peer.restartAttempts >= 3) return;
    peer.restartTimer?.cancel();
    peer.restartTimer = Timer(const Duration(seconds: 3), () async {
      if (_disposed || !_peers.containsKey(peerUid)) return;
      peer.restartAttempts++;
      if (myUid.compareTo(peerUid) < 0) {
        await _sendOffer(peerUid, iceRestart: true);
      } else {
        // الطرف التاني هو اللي هيعيد العرض؛ لو ما حصلش،
        // بنقفل ونفتح الاتصال من جديد.
        await _closePeer(peerUid);
        if (_wantedPeers.contains(peerUid)) await _createPeer(peerUid);
      }
    });
  }

  Future<void> _onSignals(
    List<({String id, Map<String, dynamic> data})> signals,
  ) async {
    for (final signal in signals) {
      final from = signal.data['from'] as String?;
      final type = signal.data['type'] as String?;
      final payload =
          (signal.data['payload'] as Map?)?.cast<String, dynamic>() ?? {};
      // الإشارة بتتمسح بعد المعالجة عشان ما تتراكمش.
      service.deleteSignal(code, signal.id).catchError((_) {});
      if (from == null || type == null || !_wantedPeers.contains(from)) {
        continue;
      }
      try {
        if (!_peers.containsKey(from)) await _createPeer(from);
        final peer = _peers[from];
        if (peer == null) continue;
        switch (type) {
          case 'offer':
            await peer.pc.setRemoteDescription(
              RTCSessionDescription(
                payload['sdp'] as String?,
                payload['type'] as String?,
              ),
            );
            peer.remoteSet = true;
            await _flushCandidates(peer);
            final answer = await peer.pc.createAnswer({
              'offerToReceiveAudio': true,
            });
            await peer.pc.setLocalDescription(answer);
            await service.sendSignal(
              code,
              toUid: from,
              type: 'answer',
              payload: {'sdp': answer.sdp, 'type': answer.type},
            );
          case 'answer':
            await peer.pc.setRemoteDescription(
              RTCSessionDescription(
                payload['sdp'] as String?,
                payload['type'] as String?,
              ),
            );
            peer.remoteSet = true;
            peer.restartAttempts = 0;
            await _flushCandidates(peer);
          case 'candidate':
            final candidate = RTCIceCandidate(
              payload['candidate'] as String?,
              payload['sdpMid'] as String?,
              (payload['sdpMLineIndex'] as num?)?.toInt(),
            );
            if (peer.remoteSet) {
              await peer.pc.addCandidate(candidate);
            } else {
              peer.pendingCandidates.add(candidate);
            }
        }
      } catch (_) {
        // إشارة قديمة أو اتصال اتقفل؛ إعادة المحاولة هتظبطه.
      }
    }
  }

  Future<void> _flushCandidates(_Peer peer) async {
    for (final candidate in peer.pendingCandidates) {
      try {
        await peer.pc.addCandidate(candidate);
      } catch (_) {}
    }
    peer.pendingCandidates.clear();
  }

  void _refreshConnected() {
    if (_disposed) return;
    final connected = <String>{
      for (final entry in _peers.entries)
        if (entry.value.pc.iceConnectionState ==
                RTCIceConnectionState.RTCIceConnectionStateConnected ||
            entry.value.pc.iceConnectionState ==
                RTCIceConnectionState.RTCIceConnectionStateCompleted)
          entry.key,
    };
    state.value = state.value.copyWith(connectedUids: connected);
  }

  /// مؤشر مين بيتكلم من إحصائيات مستوى الصوت.
  Future<void> _pollSpeaking() async {
    if (_disposed || !_active) return;
    final speaking = <String>{};
    for (final entry in _peers.entries) {
      try {
        final stats = await entry.value.pc.getStats();
        for (final report in stats) {
          final values = report.values;
          final level = (values['audioLevel'] as num?)?.toDouble();
          if (level == null || level < 0.02) continue;
          if (report.type == 'inbound-rtp') speaking.add(entry.key);
          if (report.type == 'media-source' && !state.value.muted) {
            speaking.add(myUid);
          }
        }
      } catch (_) {}
    }
    if (!_disposed) {
      state.value = state.value.copyWith(speakingUids: speaking);
    }
  }

  void toggleMute() {
    final muted = !state.value.muted;
    for (final track in _localStream?.getAudioTracks() ?? []) {
      track.enabled = !muted;
    }
    state.value = state.value.copyWith(muted: muted);
  }

  Future<void> _closePeer(String peerUid) async {
    final peer = _peers.remove(peerUid);
    peer?.restartTimer?.cancel();
    try {
      await peer?.pc.close();
    } catch (_) {}
    _refreshConnected();
  }

  /// قفل كل الاتصالات (خروج من الغرفة أو انتهاء الجيم).
  Future<void> stop() async {
    for (final uid in _peers.keys.toList()) {
      await _closePeer(uid);
    }
    state.value = state.value.copyWith(
      status: VoiceStatus.off,
      speakingUids: const {},
      connectedUids: const {},
    );
  }

  Future<void> dispose() async {
    _disposed = true;
    _statsTimer?.cancel();
    await _signalSub?.cancel();
    await stop();
    for (final track in _localStream?.getTracks() ?? []) {
      await track.stop();
    }
    await _localStream?.dispose();
    state.dispose();
  }
}
