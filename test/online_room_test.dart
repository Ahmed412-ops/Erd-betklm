import 'dart:math';

import 'package:erd_betklm/data/countries_data.dart';
import 'package:erd_betklm/engine/country_bank.dart';
import 'package:erd_betklm/engine/game_engine.dart';
import 'package:erd_betklm/online/room_logic.dart';
import 'package:flutter_test/flutter_test.dart';

/// عشوائية ثابتة للاختبارات القديمة: صاحب الغرفة يبدأ.
class _ZeroRandom implements Random {
  @override
  int nextInt(int max) => 0;
  @override
  double nextDouble() => 0;
  @override
  bool nextBool() => false;
}

void main() {
  final bank = CountryBank(allCountries);
  const now = 1000000;

  RoomData lobbyWith3() {
    var room = createRoom(
      code: 'ABC123',
      hostUid: 'host',
      hostName: 'أحمد',
      nowMs: now,
    );
    room = joinRoom(room, uid: 'p2', name: 'سارة', nowMs: now);
    room = joinRoom(room, uid: 'p3', name: 'كريم', nowMs: now);
    room = setReady(room, uid: 'p2', ready: true);
    room = setReady(room, uid: 'p3', ready: true);
    return room;
  }

  RoomData started() => startGame(
    lobbyWith3(),
    actorUid: 'host',
    nowMs: now,
    bank: bank,
    random: _ZeroRandom(),
  );

  RoomData move(RoomData room, String actor, RoomMove m, {int at = now}) =>
      applyMove(
        room,
        actorUid: actor,
        move: m,
        expectedVersion: room.version,
        nowMs: at,
        bank: bank,
      );

  group('اللوبي', () {
    test('كود الغرفة 6 حروف من غير ملخبطات', () {
      final code = generateRoomCode(Random(7));
      expect(code.length, 6);
      expect(code.contains(RegExp(r'[01IO]')), isFalse);
    });

    test('الانضمام والجاهزية والبدء', () {
      final room = started();
      expect(room.status, RoomStatus.playing);
      expect(room.players.length, 3);
      expect(room.deadlineMs, now + 10000);
    });

    test('البادئ عشوائي ومتزامن في حالة الغرفة', () {
      final starters = <int>{};
      for (var seed = 0; seed < 40; seed++) {
        final room = startGame(
          lobbyWith3(),
          actorUid: 'host',
          nowMs: now,
          bank: bank,
          random: Random(seed),
        );
        // البادئ محفوظ في لقطة المحرك، فأي جهاز يسترجع نفس البادئ.
        final restored = RoomData.fromJson(room.toJson());
        expect(
          restored.engine(bank).currentIndex,
          room.engine(bank).currentIndex,
        );
        starters.add(room.engine(bank).currentIndex);
      }
      expect(starters.length, greaterThan(1));
      expect(starters.any((i) => i != 0), isTrue);
    });

    test('ما يبدأش بأقل من 3 أو حد مش جاهز', () {
      var room = createRoom(
        code: 'X1',
        hostUid: 'host',
        hostName: 'أحمد',
        nowMs: now,
      );
      room = joinRoom(room, uid: 'p2', name: 'سارة', nowMs: now);
      expect(
        () => startGame(
          room,
          actorUid: 'host',
          nowMs: now,
          bank: bank,
          random: _ZeroRandom(),
        ),
        throwsA(isA<RoomException>()),
      );
      room = joinRoom(room, uid: 'p3', name: 'كريم', nowMs: now);
      expect(
        () => startGame(
          room,
          actorUid: 'host',
          nowMs: now,
          bank: bank,
          random: _ZeroRandom(),
        ),
        throwsA(isA<RoomException>()),
      );
    });

    test('البوتات تكمل العدد لحد 8 وصاحب الغرفة بس يضيف', () {
      var room = lobbyWith3();
      expect(
        () => addBot(room, actorUid: 'p2', difficulty: BotDifficulty.easy),
        throwsA(isA<RoomException>()),
      );
      for (var i = 0; i < 5; i++) {
        room = addBot(room, actorUid: 'host', difficulty: BotDifficulty.hard);
      }
      expect(room.players.length, 8);
      expect(
        () => addBot(room, actorUid: 'host', difficulty: BotDifficulty.easy),
        throwsA(isA<RoomException>()),
      );
    });

    test('طرد من اللوبي وخروج صاحب الغرفة ينقل الملكية', () {
      var room = lobbyWith3();
      room = removePlayer(room, actorUid: 'host', targetUid: 'p3');
      expect(room.players.length, 2);
      room = removePlayer(room, actorUid: 'host', targetUid: 'host');
      expect(room.hostUid, 'p2');
    });
  });

  group('مزامنة الحركات', () {
    test('حرف من صاحب الدور بس، والنسخة القديمة تترفض', () {
      final room = started();
      expect(
        () => move(room, 'p2', const LetterMove('م')),
        throwsA(isA<RoomException>()),
      );
      final after = move(room, 'host', const LetterMove('م'));
      expect(after.version, room.version + 1);
      expect(after.engine(bank).letters, 'م');
      // نفس الحركة بنفس النسخة القديمة ما تتكررش.
      expect(
        () => applyMove(
          after,
          actorUid: 'p2',
          move: const LetterMove('ص'),
          expectedVersion: room.version,
          nowMs: now,
          bank: bank,
        ),
        throwsA(isA<RoomException>()),
      );
    });

    test('تقفيل مصر يوقّع اللي بعدك زي المحلي بالظبط', () {
      var room = started();
      room = move(room, 'host', const LetterMove('م'));
      room = move(room, 'p2', const LetterMove('ص'));
      room = move(room, 'p3', const LetterMove('ر'));
      final engine = room.engine(bank);
      expect(engine.players[0].quarters, 1); // اللي بعد p3 هو host
      expect(engine.current.id, 0);
      expect(engine.letters, '');
    });

    test('أشك والرد في الوقت وكسبان التحدي يبدأ', () {
      var room = started();
      room = move(room, 'host', const LetterMove('ز'));
      room = move(room, 'p2', const LetterMove('خ'));
      room = move(room, 'p3', const ChallengeMove());
      // الرد من غير صاحب الحق يترفض.
      expect(
        () => move(room, 'host', const AnswerMove('زخرفة')),
        throwsA(isA<RoomException>()),
      );
      room = move(room, 'p2', const AnswerMove(null));
      final engine = room.engine(bank);
      expect(engine.players[1].quarters, 1);
      expect(engine.current.id, 2); // المتشكك يبدأ
    });

    test('التايم أوت ما يتقبلش قبل الوقت + الهامش', () {
      final room = started();
      expect(
        () => move(room, 'p2', const TimeoutMove(), at: now + 5000),
        throwsA(isA<RoomException>()),
      );
      final after = move(
        room,
        'p2',
        const TimeoutMove(),
        at: now + 10000 + timeoutGraceMs,
      );
      expect(after.engine(bank).players[0].quarters, 1);
      expect(after.engine(bank).current.id, 0); // نفس اللاعب يبدأ
    });

    test('صاحب الغرفة يحرّك البوت وغيره لا', () {
      var room = createRoom(
        code: 'B1',
        hostUid: 'host',
        hostName: 'أحمد',
        nowMs: now,
      );
      room = addBot(room, actorUid: 'host', difficulty: BotDifficulty.easy);
      room = addBot(room, actorUid: 'host', difficulty: BotDifficulty.easy);
      room = startGame(
        room,
        actorUid: 'host',
        nowMs: now,
        bank: bank,
        random: _ZeroRandom(),
      );
      room = move(room, 'host', const LetterMove('م'));
      // الدور على بوت: صاحب الغرفة يلعب بداله.
      final after = move(room, 'host', const LetterMove('ص'));
      expect(after.engine(bank).letters, 'مص');
    });
  });

  group('الشات ورجوع القرد', () {
    /// غرفة فيها host قرد كامل (4 أرباع) وp2 وp3 نشطين وp4 نشط.
    RoomData monkeyRoom({int replierQuarters = 0}) {
      var room = createRoom(
        code: 'M1',
        hostUid: 'host',
        hostName: 'أحمد',
        nowMs: now,
      );
      room = joinRoom(room, uid: 'p2', name: 'سارة', nowMs: now);
      room = joinRoom(room, uid: 'p3', name: 'كريم', nowMs: now);
      room = joinRoom(room, uid: 'p4', name: 'منى', nowMs: now);
      for (final uid in ['p2', 'p3', 'p4']) {
        room = setReady(room, uid: uid, ready: true);
      }
      room = startGame(
        room,
        actorUid: 'host',
        nowMs: now,
        bank: bank,
        random: _ZeroRandom(),
      );
      final engine = room.engine(bank);
      engine.players[0].quarters = 4;
      engine.players[1].quarters = replierQuarters;
      engine.currentIndex = 1;
      return room.copyWith(engineJson: engine.toJson());
    }

    test('الرد على رسالة القرد الكامل يوقّع اللي رد ويرجع القرد', () {
      final room = monkeyRoom();
      expect(
        isTrapReply(room, senderUid: 'p2', replyToUid: 'host', bank: bank),
        isTrue,
      );
      final after = move(
        room,
        'p2',
        const TrapMove(monkeyUid: 'host', replierUid: 'p2'),
      );
      final engine = after.engine(bank);
      expect(engine.players[0].quarters, 3);
      expect(engine.players[1].quarters, 1);
      expect(engine.current.id, 0); // القرد الراجع يبدأ
    });

    test('تبديل الأماكن لو اللي رد كان عنده 3 أرباع', () {
      final room = monkeyRoom(replierQuarters: 3);
      final after = move(
        room,
        'p2',
        const TrapMove(monkeyUid: 'host', replierUid: 'p2'),
      );
      final engine = after.engine(bank);
      expect(engine.players[0].quarters, 3);
      expect(engine.players[1].quarters, 4);
      expect(engine.players[1].isFullMonkey, isTrue);
    });

    test('الرد العادي على لاعب نشط مش وقعة', () {
      final room = monkeyRoom();
      expect(
        isTrapReply(room, senderUid: 'p2', replyToUid: 'p3', bank: bank),
        isFalse,
      );
      expect(
        isTrapReply(room, senderUid: 'p2', replyToUid: null, bank: bank),
        isFalse,
      );
    });

    test('آخر اتنين نشطين مفيش رجوع', () {
      var room = monkeyRoom();
      final engine = room.engine(bank);
      engine.players[3].quarters = 4; // بقى نشطين اتنين بس
      room = room.copyWith(engineJson: engine.toJson());
      expect(
        isTrapReply(room, senderUid: 'p2', replyToUid: 'host', bank: bank),
        isFalse,
      );
    });
  });

  group('الانقطاع والخروج', () {
    test('اللي يخرج أثناء اللعب يتحول لبوت والجيم يكمل', () {
      var room = started();
      room = removePlayer(room, actorUid: 'p2', targetUid: 'p2');
      expect(room.players[1].left, isTrue);
      expect(room.players[1].playsAsBot, isTrue);
      room = move(room, 'host', const LetterMove('م'));
      // صاحب الغرفة يلعب بدال اللي خرج.
      final after = move(room, 'host', const LetterMove('ص'));
      expect(after.engine(bank).letters, 'مص');
    });

    test('خروج صاحب الغرفة ينقل الملكية', () {
      var room = started();
      room = removePlayer(room, actorUid: 'host', targetUid: 'host');
      expect(room.hostUid, 'p2');
    });

    test('استلام الملكية لو صاحب الغرفة انقطع', () {
      var room = started();
      // لسه حاضر: ما ينفعش حد ياخد الملكية.
      room = claimHostIfStale(room, uid: 'p2', nowMs: now + 5000);
      expect(room.hostUid, 'host');
      room = claimHostIfStale(room, uid: 'p2', nowMs: now + 60000);
      expect(room.hostUid, 'p2');
    });

    test('حالة الغرفة بتتسلسل وترجع زي ما هي', () {
      var room = started();
      room = move(room, 'host', const LetterMove('م'));
      final restored = RoomData.fromJson(room.toJson());
      expect(restored.version, room.version);
      expect(restored.engine(bank).letters, 'م');
      expect(restored.memberUids, ['host', 'p2', 'p3']);
    });
  });

  group('الوقعة الصوتية وشهادة الكل', () {
    /// host قرد كامل، وp2/p3/p4 نشطين (شهود الوقعة على p2: p3 وp4).
    RoomData voiceMonkeyRoom({int replierQuarters = 0, int active = 3}) {
      var room = createRoom(
        code: 'V1',
        hostUid: 'host',
        hostName: 'أحمد',
        nowMs: now,
      );
      room = joinRoom(room, uid: 'p2', name: 'سارة', nowMs: now);
      room = joinRoom(room, uid: 'p3', name: 'كريم', nowMs: now);
      room = joinRoom(room, uid: 'p4', name: 'منى', nowMs: now);
      for (final uid in ['p2', 'p3', 'p4']) {
        room = setReady(room, uid: uid, ready: true);
      }
      room = startGame(
        room,
        actorUid: 'host',
        nowMs: now,
        bank: bank,
        random: _ZeroRandom(),
      );
      final engine = room.engine(bank);
      engine.players[0].quarters = 4;
      engine.players[1].quarters = replierQuarters;
      if (active == 2) engine.players[3].quarters = 4; // p4 قرد كمان
      engine.currentIndex = 1;
      return room.copyWith(engineJson: engine.toJson());
    }

    RoomData claim(RoomData room, {int at = now + 4000}) => startVoiceTrapClaim(
      room,
      monkeyUid: 'host',
      replierUid: 'p2',
      nowMs: at,
      bank: bank,
    );

    test('إجماع الشهود يرجع القرد واللي وقع يزيد ربع', () {
      var room = claim(voiceMonkeyRoom());
      expect(room.trapClaim!.witnessUids, ['p3', 'p4']);
      // الحركات واقفة أثناء الشهادة.
      expect(
        () => move(room, 'p2', const LetterMove('م')),
        throwsA(isA<RoomException>()),
      );
      room = voteVoiceTrap(
        room,
        witnessUid: 'p3',
        yes: true,
        nowMs: now + 5000,
        bank: bank,
      );
      expect(room.trapClaim, isNotNull); // لسه مستني p4
      room = voteVoiceTrap(
        room,
        witnessUid: 'p4',
        yes: true,
        nowMs: now + 6000,
        bank: bank,
      );
      expect(room.trapClaim, isNull);
      final engine = room.engine(bank);
      expect(engine.players[0].quarters, 3);
      expect(engine.players[1].quarters, 1);
      expect(engine.current.id, 0); // القرد الراجع يبدأ
      expect(room.deadlineMs, now + 6000 + 10000);
    });

    test('رفض شاهد واحد يفشل الادعاء والمؤقت يكمل من حيث وقف', () {
      var room = claim(voiceMonkeyRoom()); // اتبعت بعد 4 ثواني من الدور
      room = voteVoiceTrap(
        room,
        witnessUid: 'p3',
        yes: false,
        nowMs: now + 9000,
        bank: bank,
      );
      expect(room.trapClaim, isNull);
      expect(room.engine(bank).players[0].quarters, 4); // لسه قرد كامل
      // كان فاضل 6 ثواني في الدور، بيكملوا من لحظة الفشل.
      expect(room.deadlineMs, now + 9000 + 6000);
    });

    test('انتهاء مهلة الشهادة من غير إجماع يفشل الادعاء', () {
      var room = claim(voiceMonkeyRoom());
      room = voteVoiceTrap(
        room,
        witnessUid: 'p3',
        yes: true,
        nowMs: now + 5000,
        bank: bank,
      );
      // قبل المهلة مفيش حاجة تحصل.
      final early = expireVoiceTrapClaim(room, nowMs: now + 10000);
      expect(early.trapClaim, isNotNull);
      room = expireVoiceTrapClaim(
        room,
        nowMs: now + 4000 + trapClaimSeconds * 1000 + 1,
      );
      expect(room.trapClaim, isNull);
      expect(room.engine(bank).players[0].quarters, 4);
    });

    test('فاضل اتنين نشطين والشهود موجودين: الرجوع شغال أونلاين', () {
      var room = claim(voiceMonkeyRoom(active: 2));
      // الشهود: p3 النشط وp4 القرد الكامل التاني.
      expect(room.trapClaim!.witnessUids, ['p3', 'p4']);
      room = voteVoiceTrap(
        room,
        witnessUid: 'p3',
        yes: true,
        nowMs: now + 5000,
        bank: bank,
      );
      room = voteVoiceTrap(
        room,
        witnessUid: 'p4',
        yes: true,
        nowMs: now + 5000,
        bank: bank,
      );
      final engine = room.engine(bank);
      expect(engine.players[0].quarters, 3);
      expect(engine.players[1].quarters, 1);
    });

    test('تبديل الأماكن لو اللي وقع كان عنده 3 أرباع', () {
      var room = claim(voiceMonkeyRoom(replierQuarters: 3));
      for (final witness in ['p3', 'p4']) {
        room = voteVoiceTrap(
          room,
          witnessUid: witness,
          yes: true,
          nowMs: now + 5000,
          bank: bank,
        );
      }
      final engine = room.engine(bank);
      expect(engine.players[0].quarters, 3);
      expect(engine.players[1].isFullMonkey, isTrue);
    });

    test('مفيش شهود بشر: الادعاء ما يتبعتش أصلًا', () {
      var room = createRoom(
        code: 'V2',
        hostUid: 'host',
        hostName: 'أحمد',
        nowMs: now,
      );
      room = joinRoom(room, uid: 'p2', name: 'سارة', nowMs: now);
      room = addBot(room, actorUid: 'host', difficulty: BotDifficulty.easy);
      room = setReady(room, uid: 'p2', ready: true);
      room = startGame(
        room,
        actorUid: 'host',
        nowMs: now,
        bank: bank,
        random: _ZeroRandom(),
      );
      final engine = room.engine(bank);
      engine.players[0].quarters = 4;
      engine.currentIndex = 1;
      room = room.copyWith(engineJson: engine.toJson());
      expect(() => claim(room), throwsA(isA<RoomException>()));
    });

    test('ادعاء واحد في المرة وتهدئة بعد الفشل ومنع الشهادة المكررة', () {
      var room = claim(voiceMonkeyRoom());
      expect(() => claim(room), throwsA(isA<RoomException>()));
      // اللي وقع والقرد مش شهود.
      expect(
        () => voteVoiceTrap(
          room,
          witnessUid: 'p2',
          yes: true,
          nowMs: now + 5000,
          bank: bank,
        ),
        throwsA(isA<RoomException>()),
      );
      room = voteVoiceTrap(
        room,
        witnessUid: 'p3',
        yes: true,
        nowMs: now + 5000,
        bank: bank,
      );
      expect(
        () => voteVoiceTrap(
          room,
          witnessUid: 'p3',
          yes: true,
          nowMs: now + 5000,
          bank: bank,
        ),
        throwsA(isA<RoomException>()),
      );
      room = voteVoiceTrap(
        room,
        witnessUid: 'p4',
        yes: false,
        nowMs: now + 6000,
        bank: bank,
      );
      // تهدئة: ما يقدرش يدّعي على طول بعد الفشل.
      expect(() => claim(room, at: now + 7000), throwsA(isA<RoomException>()));
      final later = claim(room, at: now + 6000 + trapCooldownMs + 1);
      expect(later.trapClaim, isNotNull);
    });

    test('حالة الادعاء بتتسلسل وترجع زي ما هي', () {
      final room = claim(voiceMonkeyRoom());
      final restored = RoomData.fromJson(room.toJson());
      expect(restored.trapClaim!.monkeyUid, 'host');
      expect(restored.trapClaim!.witnessUids, ['p3', 'p4']);
    });
  });
}
