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

/// عشوائية بنتائج جاهزة بالترتيب لاختبارات العملة.
class _QueueRandom implements Random {
  _QueueRandom(this._bools);
  final List<bool> _bools;
  var _i = 0;
  @override
  int nextInt(int max) => 0;
  @override
  double nextDouble() => 0;
  @override
  bool nextBool() => _bools[_i++];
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

  group('الوقعة الصوتية وتصويت الأغلبية والعملة', () {
    /// host قرد كامل، وp2 اللي وقع، والباقي شهود.
    /// [witnesses] عدد الشهود (p3..)، و[active] النشطين الكليين.
    RoomData voiceMonkeyRoom({
      int replierQuarters = 0,
      int active = 3,
      int witnesses = 2,
    }) {
      var room = createRoom(
        code: 'V1',
        hostUid: 'host',
        hostName: 'أحمد',
        nowMs: now,
      );
      room = joinRoom(room, uid: 'p2', name: 'سارة', nowMs: now);
      for (var i = 0; i < witnesses; i++) {
        room = joinRoom(
          room,
          uid: 'p${3 + i}',
          name: 'شاهد${3 + i}',
          nowMs: now,
        );
      }
      for (var i = 0; i < witnesses; i++) {
        room = setReady(room, uid: 'p${3 + i}', ready: true);
      }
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

    RoomData vote(
      RoomData room,
      String uid,
      bool yes, {
      int at = now + 5000,
      Random? random,
    }) => voteVoiceTrap(
      room,
      witnessUid: uid,
      yes: yes,
      nowMs: at,
      bank: bank,
      random: random,
    );

    /// تطبيق النتيجة بعد انتهاء عرضها/رمية العملة.
    RoomData settle(RoomData room, {Random? random}) {
      final c = room.trapClaim!;
      return expireVoiceTrapClaim(
        room,
        nowMs: c.phaseExpiresMs + 1,
        bank: bank,
        random: random,
      );
    }

    test('أغلبية نعم تنجح رغم صوت لا، والنتيجة تتعرض قبل التطبيق', () {
      var room = claim(voiceMonkeyRoom(witnesses: 3));
      expect(room.trapClaim!.witnessUids, ['p3', 'p4', 'p5']);
      // الحركات واقفة أثناء التصويت.
      expect(
        () => move(room, 'p2', const LetterMove('م')),
        throwsA(isA<RoomException>()),
      );
      room = vote(room, 'p3', true);
      room = vote(room, 'p4', false, at: now + 6000);
      expect(room.trapClaim!.phase, TrapClaimPhase.voting); // لسه p5 يحسم
      room = vote(room, 'p5', true, at: now + 7000);
      // النتيجة اتحسمت وبتتعرض (نعم 2 — لا 1) قبل ما تتطبق.
      expect(room.trapClaim!.phase, TrapClaimPhase.result);
      expect(room.trapClaim!.outcome, isTrue);
      expect(room.trapClaim!.yesCount, 2);
      expect(room.trapClaim!.noCount, 1);
      expect(room.engine(bank).players[0].quarters, 4); // لسه ما اتطبقتش
      final appliedAt = room.trapClaim!.phaseExpiresMs + 1;
      room = settle(room);
      expect(room.trapClaim, isNull);
      final engine = room.engine(bank);
      expect(engine.players[0].quarters, 3);
      expect(engine.players[1].quarters, 1);
      expect(engine.current.id, 0); // القرد الراجع يبدأ
      expect(room.deadlineMs, appliedAt + 10000);
    });

    test('أغلبية لا تفشل والمؤقت يكمل من حيث وقف مع تهدئة', () {
      var room = claim(voiceMonkeyRoom(witnesses: 3)); // بعد 4 ثواني من الدور
      room = vote(room, 'p3', false);
      room = vote(room, 'p4', true, at: now + 6000);
      room = vote(room, 'p5', false, at: now + 7000);
      expect(room.trapClaim!.phase, TrapClaimPhase.result);
      expect(room.trapClaim!.outcome, isFalse);
      final appliedAt = room.trapClaim!.phaseExpiresMs + 1;
      room = settle(room);
      expect(room.trapClaim, isNull);
      expect(room.engine(bank).players[0].quarters, 4); // لسه قرد كامل
      // كان فاضل 6 ثواني في الدور، بيكملوا من لحظة التطبيق.
      expect(room.deadlineMs, appliedAt + 6000);
      expect(room.trapCooldownMonkeyUid, 'host');
      expect(room.trapCooldownUntilMs, appliedAt + trapCooldownMs);
    });

    test('سكوت شاهد ما يبوّظش أغلبية نعم', () {
      var room = claim(voiceMonkeyRoom()); // شاهدين p3 وp4
      room = vote(room, 'p3', true);
      // p4 ساكت لحد انتهاء المهلة: مش بيتحسب ضد.
      room = expireVoiceTrapClaim(
        room,
        nowMs: now + 4000 + trapClaimSeconds * 1000 + 1,
        bank: bank,
      );
      expect(room.trapClaim!.phase, TrapClaimPhase.result);
      expect(room.trapClaim!.outcome, isTrue);
      expect(room.trapClaim!.yesCount, 1);
      expect(room.trapClaim!.noCount, 0);
      room = settle(room);
      expect(room.engine(bank).players[0].quarters, 3);
      expect(room.engine(bank).players[1].quarters, 1);
    });

    test('صفر أصوات يفشل الادعاء', () {
      var room = claim(voiceMonkeyRoom());
      // قبل المهلة مفيش حاجة تحصل.
      final early = expireVoiceTrapClaim(room, nowMs: now + 10000, bank: bank);
      expect(early.trapClaim!.phase, TrapClaimPhase.voting);
      room = expireVoiceTrapClaim(
        room,
        nowMs: now + 4000 + trapClaimSeconds * 1000 + 1,
        bank: bank,
      );
      expect(room.trapClaim!.phase, TrapClaimPhase.result);
      expect(room.trapClaim!.outcome, isFalse);
      room = settle(room);
      expect(room.trapClaim, isNull);
      expect(room.engine(bank).players[0].quarters, 4);
    });

    test('حسم مبكر لما الأصوات الباقية مستحيل تقلب النتيجة', () {
      var room = claim(voiceMonkeyRoom(witnesses: 3));
      room = vote(room, 'p3', true);
      expect(room.trapClaim!.phase, TrapClaimPhase.voting);
      room = vote(room, 'p4', true, at: now + 6000);
      // 2 نعم ولسه صوت واحد: مستحيل تتقلب، تخلص فورًا.
      expect(room.trapClaim!.phase, TrapClaimPhase.result);
      expect(room.trapClaim!.outcome, isTrue);

      var room2 = claim(voiceMonkeyRoom(witnesses: 3));
      room2 = vote(room2, 'p3', false);
      room2 = vote(room2, 'p4', false, at: now + 6000);
      expect(room2.trapClaim!.phase, TrapClaimPhase.result);
      expect(room2.trapClaim!.outcome, isFalse);
    });

    test('تعادل يدخل العملة من غير اختيار ووش القرد يرجّع القرد', () {
      var room = claim(voiceMonkeyRoom());
      room = vote(room, 'p3', true);
      // العملة وقعت قرد.
      room = vote(
        room,
        'p4',
        false,
        at: now + 6000,
        random: _QueueRandom([true]),
      );
      expect(room.trapClaim!.phase, TrapClaimPhase.coinFlip);
      expect(room.trapClaim!.yesCount, 1);
      expect(room.trapClaim!.noCount, 1);
      expect(room.trapClaim!.phaseExpiresMs, now + 6000 + trapCoinFlipMs);
      expect(room.trapClaim!.coinResultMonkey, isTrue);
      expect(room.trapClaim!.coinOutcome, isTrue);
      expect(room.engine(bank).players[0].quarters, 4); // لسه ما اتطبقتش
      room = settle(room);
      expect(room.trapClaim, isNull);
      expect(room.engine(bank).players[0].quarters, 3);
      expect(room.engine(bank).players[1].quarters, 1);
    });

    test('تعادل ووش الموزة يفشل الادعاء مع تهدئة', () {
      var room = claim(voiceMonkeyRoom());
      room = vote(room, 'p3', false);
      // العملة وقعت موزة.
      room = vote(
        room,
        'p4',
        true,
        at: now + 6000,
        random: _QueueRandom([false]),
      );
      expect(room.trapClaim!.phase, TrapClaimPhase.coinFlip);
      expect(room.trapClaim!.coinOutcome, isFalse);
      final appliedAt = room.trapClaim!.phaseExpiresMs + 1;
      room = settle(room);
      expect(room.trapClaim, isNull);
      expect(room.engine(bank).players[0].quarters, 4);
      expect(room.deadlineMs, appliedAt + 6000); // الدور يكمل من حيث وقف
      expect(room.trapCooldownUntilMs, appliedAt + trapCooldownMs);
    });

    test('نتيجة العملة ثابتة عند إعادة القراءة والتقدّم المتكرر', () {
      var room = claim(voiceMonkeyRoom());
      room = vote(room, 'p3', true);
      room = vote(
        room,
        'p4',
        false,
        at: now + 6000,
        random: _QueueRandom([false]),
      );
      // إعادة النداء قبل نهاية الرمية ما تغيّرش النتيجة.
      final again = expireVoiceTrapClaim(
        room,
        nowMs: now + 6100,
        bank: bank,
        random: _QueueRandom([true]),
      );
      expect(identical(again, room), isTrue);
      // ثابتة عند إعادة القراءة من JSON (refresh/دخول متأخر).
      final restored = RoomData.fromJson(room.toJson());
      expect(restored.trapClaim!.phase, TrapClaimPhase.coinFlip);
      expect(restored.trapClaim!.coinResultMonkey, isFalse);
      expect(restored.trapClaim!.coinOutcome, isFalse);
      room = settle(restored);
      expect(room.engine(bank).players[0].quarters, 4);
    });

    test('ادعاء قديم في مرحلة اختيار عملة يكمل كرمية محسومة مرة واحدة', () {
      var room = claim(voiceMonkeyRoom());
      room = vote(room, 'p3', true);
      room = vote(
        room,
        'p4',
        false,
        at: now + 6000,
        random: _QueueRandom([true]),
      );
      // محاكاة JSON من النسخة اللي فيها اختيار: مرحلة coinChoice
      // وحقول اختيار، من غير نتيجة عملة.
      final json = room.toJson();
      final claimJson = (json['trapClaim'] as Map).cast<String, dynamic>()
        ..['phase'] = 'coinChoice'
        ..['coinChoiceMonkey'] = false
        ..['coinChoiceRandom'] = false
        ..remove('coinResultMonkey');
      json['trapClaim'] = claimJson;
      final restored = RoomData.fromJson(json);
      expect(restored.trapClaim!.phase, TrapClaimPhase.coinFlip);
      expect(restored.trapClaim!.coinResultMonkey, isNull);
      final settledCoin = expireVoiceTrapClaim(
        restored,
        nowMs: now + 7000,
        bank: bank,
        random: _QueueRandom([true]),
      );
      expect(settledCoin.trapClaim!.coinResultMonkey, isTrue);
      expect(
        settledCoin.trapClaim!.phaseExpiresMs,
        now + 7000 + trapCoinFlipMs,
      );
      // تقدّم متكرر ما يغيّرش الوش المحسوم.
      final again = expireVoiceTrapClaim(
        settledCoin,
        nowMs: now + 7100,
        bank: bank,
        random: _QueueRandom([false]),
      );
      expect(identical(again, settledCoin), isTrue);
    });

    test('فاضل اتنين نشطين والشهود موجودين: الرجوع شغال أونلاين', () {
      var room = claim(voiceMonkeyRoom(active: 2));
      // الشهود: p3 النشط وp4 القرد الكامل التاني.
      expect(room.trapClaim!.witnessUids, ['p3', 'p4']);
      room = vote(room, 'p3', true);
      room = vote(room, 'p4', true, at: now + 6000);
      expect(room.trapClaim!.outcome, isTrue);
      room = settle(room);
      final engine = room.engine(bank);
      expect(engine.players[0].quarters, 3);
      expect(engine.players[1].quarters, 1);
    });

    test('تبديل الأماكن لو اللي وقع كان عنده 3 أرباع', () {
      var room = claim(voiceMonkeyRoom(replierQuarters: 3));
      room = vote(room, 'p3', true);
      room = vote(room, 'p4', true, at: now + 6000);
      room = settle(room);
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

    test('ادعاء واحد في المرة وتهدئة بعد الفشل ومنع التصويت المكرر', () {
      var room = claim(voiceMonkeyRoom());
      expect(() => claim(room), throwsA(isA<RoomException>()));
      // اللي وقع والقرد مش شهود.
      expect(() => vote(room, 'p2', true), throwsA(isA<RoomException>()));
      expect(() => vote(room, 'host', true), throwsA(isA<RoomException>()));
      room = vote(room, 'p3', true);
      expect(() => vote(room, 'p3', true), throwsA(isA<RoomException>()));
      // تعادل -> عملة وقعت موزة: فشل.
      room = vote(
        room,
        'p4',
        false,
        at: now + 6000,
        random: _QueueRandom([false]),
      );
      final appliedAt = room.trapClaim!.phaseExpiresMs + 1;
      room = settle(room);
      // تهدئة: ما يقدرش يدّعي على طول بعد الفشل.
      expect(
        () => claim(room, at: appliedAt + 1000),
        throwsA(isA<RoomException>()),
      );
      final later = claim(room, at: appliedAt + trapCooldownMs + 1);
      expect(later.trapClaim, isNotNull);
    });

    test('ادعاء من نسخة أقدم من غير حقول المراحل ما يكسرش', () {
      var room = claim(voiceMonkeyRoom());
      room = vote(room, 'p3', true);
      final json = room.toJson();
      final claimJson = (json['trapClaim'] as Map).cast<String, dynamic>()
        ..remove('phase')
        ..remove('outcome')
        ..remove('phaseExpiresMs')
        ..remove('coinResultMonkey');
      json['trapClaim'] = claimJson;
      final restored = RoomData.fromJson(json);
      expect(restored.trapClaim!.phase, TrapClaimPhase.voting);
      expect(restored.trapClaim!.yesCount, 1);
      expect(restored.trapClaim!.witnessUids, ['p3', 'p4']);
    });

    test('حالة الادعاء بتتسلسل وترجع زي ما هي', () {
      final room = claim(voiceMonkeyRoom());
      final restored = RoomData.fromJson(room.toJson());
      expect(restored.trapClaim!.monkeyUid, 'host');
      expect(restored.trapClaim!.witnessUids, ['p3', 'p4']);
      expect(restored.trapClaim!.phase, TrapClaimPhase.voting);
    });
  });
}
