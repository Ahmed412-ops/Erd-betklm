import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../data/countries_data.dart';
import '../engine/country_bank.dart';
import '../engine/game_engine.dart';
import 'room_logic.dart';
import 'room_logic.dart' as logic;

/// خدمة غرف الأونلاين على Firestore.
/// كل حركة بتتطبق جوه transaction على مستند الغرفة باستخدام
/// نفس منطق [logic.applyMove] النقي، فمفيش حركتين يعدّوا في نفس الوقت
/// ولا حركة قديمة تبوّظ الحالة.
class RoomService {
  RoomService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final CountryBank _bank = CountryBank(allCountries);
  final Random _random = Random.secure();

  String get uid => _auth.currentUser!.uid;

  CollectionReference<Map<String, dynamic>> get _rooms =>
      _db.collection('rooms');

  /// دخول مجهول سريع من غير حسابات.
  Future<void> signIn() async {
    if (_auth.currentUser == null) {
      await _auth.signInAnonymously();
    }
  }

  Future<RoomData> createRoom({
    required String name,
    int turnSeconds = 10,
  }) async {
    await signIn();
    for (var attempt = 0; attempt < 8; attempt++) {
      final code = logic.generateRoomCode(_random);
      final ref = _rooms.doc(code);
      final room = logic.createRoom(
        code: code,
        hostUid: uid,
        hostName: name,
        nowMs: DateTime.now().millisecondsSinceEpoch,
        turnSeconds: turnSeconds,
      );
      try {
        await _db.runTransaction((tx) async {
          final snap = await tx.get(ref);
          if (snap.exists) throw RoomException('الكود مستخدم');
          tx.set(ref, {
            ...room.toJson(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        });
        return room;
      } on RoomException {
        continue; // كود متكرر، جرّب غيره
      }
    }
    throw RoomException('معرفناش نعمل غرفة، حاول تاني');
  }

  Future<RoomData> joinRoom({
    required String code,
    required String name,
  }) async {
    await signIn();
    final ref = _rooms.doc(code.trim().toUpperCase());
    return _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw RoomException('مفيش غرفة بالكود ده');
      final room = RoomData.fromJson(snap.data()!);
      final joined = logic.joinRoom(
        room,
        uid: uid,
        name: name,
        nowMs: DateTime.now().millisecondsSinceEpoch,
      );
      tx.update(ref, {
        ...joined.toJson(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return joined;
    });
  }

  Stream<RoomData?> watchRoom(String code) => _rooms
      .doc(code)
      .snapshots()
      .map((snap) => snap.exists ? RoomData.fromJson(snap.data()!) : null);

  /// تعديل لوبي/حضور بسيط جوه transaction.
  Future<void> mutate(
    String code,
    RoomData Function(RoomData room) change,
  ) async {
    final ref = _rooms.doc(code);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw RoomException('الغرفة مش موجودة');
      final room = RoomData.fromJson(snap.data()!);
      final next = change(room);
      if (identical(next, room)) return;
      tx.update(ref, {
        ...next.toJson(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> addBot(String code, BotDifficulty difficulty) => mutate(
    code,
    (room) => logic.addBot(room, actorUid: uid, difficulty: difficulty),
  );

  Future<void> kick(String code, String targetUid) => mutate(
    code,
    (room) => logic.removePlayer(room, actorUid: uid, targetUid: targetUid),
  );

  Future<void> leave(String code) => mutate(
    code,
    (room) => logic.removePlayer(room, actorUid: uid, targetUid: uid),
  );

  Future<void> setReady(String code, bool ready) =>
      mutate(code, (room) => logic.setReady(room, uid: uid, ready: ready));

  Future<void> heartbeat(String code) => mutate(
    code,
    (room) => logic.touchPresence(
      room,
      uid: uid,
      nowMs: DateTime.now().millisecondsSinceEpoch,
    ),
  );

  Future<void> claimHostIfStale(String code) => mutate(
    code,
    (room) => logic.claimHostIfStale(
      room,
      uid: uid,
      nowMs: DateTime.now().millisecondsSinceEpoch,
    ),
  );

  Future<void> startGame(String code) => mutate(
    code,
    (room) => logic.startGame(
      room,
      actorUid: uid,
      nowMs: DateTime.now().millisecondsSinceEpoch,
      bank: _bank,
    ),
  );

  Future<void> backToLobby(String code) =>
      mutate(code, (room) => logic.backToLobby(room, actorUid: uid));

  /// حركة لعب واحدة (حرف/شك/رد/تايم أوت) بحماية النسخة.
  Future<void> move(String code, RoomMove move, int expectedVersion) => mutate(
    code,
    (room) => logic.applyMove(
      room,
      actorUid: uid,
      move: move,
      expectedVersion: expectedVersion,
      nowMs: DateTime.now().millisecondsSinceEpoch,
      bank: _bank,
    ),
  );

  /// ادعاء وقعة صوتية من القرد الكامل + تصويت الشهود بالأغلبية،
  /// والتعادل تحسمه عملة: قرد يرجع وموزة ما يرجعش.
  Future<void> startVoiceTrapClaim(String code, String replierUid) => mutate(
    code,
    (room) => logic.startVoiceTrapClaim(
      room,
      monkeyUid: uid,
      replierUid: replierUid,
      nowMs: DateTime.now().millisecondsSinceEpoch,
      bank: _bank,
    ),
  );

  Future<void> voteVoiceTrap(String code, bool yes) => mutate(
    code,
    (room) => logic.voteVoiceTrap(
      room,
      witnessUid: uid,
      yes: yes,
      nowMs: DateTime.now().millisecondsSinceEpoch,
      bank: _bank,
      random: _random,
    ),
  );

  /// تقدّم مرحلة الادعاء بعد انتهاء مهلتها (حسم التصويت
  /// أو تطبيق النتيجة) — أي عضو يقدر يندهها.
  Future<void> expireVoiceTrapClaim(String code) => mutate(
    code,
    (room) => logic.expireVoiceTrapClaim(
      room,
      nowMs: DateTime.now().millisecondsSinceEpoch,
      bank: _bank,
      random: _random,
    ),
  );

  // ---------- إشارة الصوت (WebRTC signaling) ----------
  // كل إشارة مستند في rooms/{code}/signals موجه للاعب واحد،
  // والمستلم بيمسحه بعد ما يعالجه.

  Future<void> sendSignal(
    String code, {
    required String toUid,
    required String type,
    required Map<String, dynamic> payload,
  }) async {
    await _rooms.doc(code).collection('signals').add({
      'from': uid,
      'to': toUid,
      'type': type,
      'payload': payload,
      'createdMs': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Stream<List<({String id, Map<String, dynamic> data})>> watchSignals(
    String code,
  ) => _rooms
      .doc(code)
      .collection('signals')
      .where('to', isEqualTo: uid)
      .snapshots()
      .map(
        (snap) => [for (final doc in snap.docs) (id: doc.id, data: doc.data())],
      );

  Future<void> deleteSignal(String code, String signalId) =>
      _rooms.doc(code).collection('signals').doc(signalId).delete();
}

/// تهيئة Firebase بأمان: لو فشلت (مفيش نت/إعدادات) المود المحلي
/// يفضل شغال والأونلاين بس هو اللي يتعطل برسالة واضحة.
Future<bool> tryInitFirebase() async {
  try {
    await Firebase.initializeApp().timeout(const Duration(seconds: 8));
    return true;
  } catch (_) {
    return false;
  }
}
