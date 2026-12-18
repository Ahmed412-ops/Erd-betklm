import 'dart:math';

import 'package:erd_betklm/data/countries_data.dart';
import 'package:erd_betklm/engine/country_bank.dart';
import 'package:erd_betklm/engine/game_engine.dart';
import 'package:erd_betklm/engine/normalize.dart';
import 'package:flutter_test/flutter_test.dart';

GameEngine makeGame({int players = 4, bool bots = false}) {
  return GameEngine(
    bank: CountryBank(allCountries),
    configs: [
      for (var i = 0; i < players; i++)
        PlayerConfig(name: 'لاعب${i + 1}', isBot: bots && i > 0),
    ],
  );
}

void playLetters(GameEngine e, String letters) {
  for (final ch in letters.split('')) {
    e.addLetter(ch);
  }
}

void main() {
  group('قائمة الدول والتوحيد', () {
    test('195 دولة من غير تكرار بعد التوحيد', () {
      expect(allCountries.length, 195);
      final plays = allCountries.map((c) => c.normalizedPlay).toSet();
      expect(plays.length, 195);
    });

    test('ال التعريف بتتشال وألمانيا بألف أصلية', () {
      final bank = CountryBank(allCountries);
      expect(bank.exact('سعودية')?.display, 'السعودية');
      expect(bank.exact('يمن')?.display, 'اليمن');
      expect(bank.exact('المانيا')?.display, 'ألمانيا');
    });

    test('توحيد ة/ه وى/ي والهمزات والمسافات', () {
      expect(normalizeArabic('بوركينا فاسو'), 'بوركينافاسو');
      expect(normalizeArabic('أفريقيا الوسطى'), 'افريقياالوسطي');
      expect(normalizeArabic('الجزائر'), 'الجزاير');
      expect(normalizeArabic('سورية'), 'سوريه');
    });

    test('إجابة التحدي باسم العرض أو صيغة اللعب', () {
      final bank = CountryBank(allCountries);
      expect(bank.validateAnswer('السعودية', 'س', {})?.display, 'السعودية');
      expect(bank.validateAnswer('سعودية', 'س', {})?.display, 'السعودية');
      expect(bank.validateAnswer('ألمانيا', 'ا', {})?.display, 'ألمانيا');
      expect(bank.validateAnswer('مصر', 'س', {}), isNull);
      expect(bank.validateAnswer('مصر', 'م', {'مصر'}), isNull);
    });
  });

  group('سير اللعب', () {
    test('تقفل مصر: اللي بعدك ياخد ربع ويبدأ', () {
      final e = makeGame();
      playLetters(e, 'مص'); // لاعب1: م، لاعب2: ص
      final event = e.addLetter('ر'); // لاعب3 يقفّل مصر
      expect(event.type, GameEventType.countryClosed);
      expect(event.country?.display, 'مصر');
      // اللي بعد المقفّل (لاعب4) خد الربع وبدأ
      expect(e.players[3].quarters, 1);
      expect(e.current.id, 3);
      expect(e.letters, '');
    });

    test('مالي ما تقفلش لأن ماليزيا بتكملها', () {
      final e = makeGame();
      playLetters(e, 'مالي');
      expect(e.letters, 'مالي');
      expect(e.players.every((p) => p.quarters == 0), isTrue);
      // نكمل ماليزيا فتقفل على اللي بعد المقفّل
      playLetters(e, 'زيا');
      expect(e.letters, '');
      expect(e.players.fold<int>(0, (s, p) => s + p.quarters), 1);
    });

    test('الدولة ما تتكررش: مصر التانية ما تقفلش', () {
      final e = makeGame();
      playLetters(e, 'مصر'); // تقفل، ربع للاعب4، يبدأ لاعب4
      expect(e.usedCountries, contains('مصر'));
      playLetters(e, 'مصر');
      // الحروف فضلت ومفيش ربع جديد من تقفيل
      expect(e.letters, 'مصر');
      expect(e.players.fold<int>(0, (s, p) => s + p.quarters), 1);
    });

    test('الوقت يخلص: ربع ونفس اللاعب يبدأ', () {
      final e = makeGame();
      e.addLetter('م');
      final current = e.current.id;
      final event = e.timeout();
      expect(event.type, GameEventType.timeout);
      expect(e.players[current].quarters, 1);
      expect(e.current.id, current);
      expect(e.letters, '');
    });
  });

  group('تحدي أشك', () {
    test('شك صح: المتشكك فيه ياخد ربع والمتشكك يبدأ', () {
      final e = makeGame();
      playLetters(e, 'زخ'); // لاعب1 ز، لاعب2 خ، الدور لاعب3
      e.challenge();
      final event = e.resolveChallenge(null);
      expect(event.type, GameEventType.challengeFailed);
      expect(e.players[1].quarters, 1);
      expect(e.current.id, 2);
    });

    test('شك غلط: المتشكك ياخد ربع والمتشكك فيه يبدأ', () {
      final e = makeGame();
      playLetters(e, 'فنز'); // الدور على لاعب4
      e.challenge();
      final event = e.resolveChallenge('فنزويلا');
      expect(event.type, GameEventType.challengeAnswered);
      expect(e.players[3].quarters, 1);
      expect(e.current.id, 2); // لاعب3 اللي اتشك فيه
      expect(e.usedCountries, contains('فنزويلا'));
    });

    test('إجابة ما بتبدأش بالحروف تعتبر فشل', () {
      final e = makeGame();
      playLetters(e, 'فنز');
      e.challenge();
      final event = e.resolveChallenge('مصر');
      expect(event.type, GameEventType.challengeFailed);
    });

    test('مفيش شك من غير حروف', () {
      final e = makeGame();
      expect(e.canChallenge, isFalse);
      expect(() => e.challenge(), throwsStateError);
    });
  });

  group('القرد الكامل والنهاية', () {
    test('اللي هيبدأ بقى قرد كامل: اللي بعده النشط يبدأ', () {
      final e = makeGame();
      e.players[0].quarters = 3;
      // لاعب2 يبدأ ويقفّل مصر مع لاعب3 ولاعب4، الربع يروح للاعب1
      e.currentIndex = 1;
      playLetters(e, 'مصر');
      expect(e.players[0].quarters, 4);
      expect(e.current.id, 1); // لاعب2 يبدأ لأنه اللي بعد القرد
      expect(e.isFinished, isFalse);
    });

    test('رجوع القرد: ينزل ل3 ويبدأ، واللي رد يزيد ربع', () {
      final e = makeGame();
      e.players[3].quarters = 4;
      e.addLetter('م');
      final event = e.monkeyTrap(monkeyId: 3, replierId: 0);
      expect(event.type, GameEventType.monkeyTrap);
      expect(e.players[3].quarters, 3);
      expect(e.players[0].quarters, 1);
      expect(e.current.id, 3);
      expect(e.letters, '');
    });

    test('تبديل الأماكن: اللي رد كان 3 يبقى هو القرد الكامل', () {
      final e = makeGame();
      e.players[3].quarters = 4;
      e.players[0].quarters = 3;
      e.monkeyTrap(monkeyId: 3, replierId: 0);
      expect(e.players[0].quarters, 4);
      expect(e.players[3].quarters, 3);
      expect(e.current.id, 3);
      expect(e.activeCount, 3);
    });

    test('آخر اتنين: مفيش رجوع واللي يكمل قرد يخسر', () {
      final e = makeGame(players: 3);
      e.players[2].quarters = 4;
      expect(e.allowComeback, isFalse);
      e.players[1].quarters = 3;
      e.currentIndex = 1;
      e.timeout();
      expect(e.isFinished, isTrue);
      expect(e.winner?.id, 0);
    });

    test('في وضع البوتات مفيش رجوع للقرد', () {
      final e = makeGame(bots: true);
      e.players[3].quarters = 4;
      expect(e.allowComeback, isFalse);
      expect(() => e.monkeyTrap(monkeyId: 3, replierId: 0), throwsStateError);
    });

    test('البادئ عشوائي مش ثابت على أول لاعب، والريماتش بيجدده', () {
      GameEngine seeded(int seed) => GameEngine(
        bank: CountryBank(allCountries),
        configs: [
          for (var i = 0; i < 4; i++) PlayerConfig(name: 'لاعب${i + 1}'),
        ],
        random: Random(seed),
      );
      final starters = {
        for (var seed = 0; seed < 40; seed++) seeded(seed).currentIndex,
      };
      // مش دايمًا أول لاعب، وكل البادئين جوه عدد اللاعبين.
      expect(starters.length, greaterThan(1));
      expect(starters.every((i) => i >= 0 && i < 4), isTrue);
      expect(starters.any((i) => i != 0), isTrue);
      // نفس البذرة = نفس البادئ (قابلية إعادة الإنتاج).
      expect(seeded(7).currentIndex, seeded(7).currentIndex);
      // الريماتش بيختار من جديد بنفس مولّد العشوائية.
      final e = seeded(3);
      final rematchStarters = <int>{};
      for (var i = 0; i < 20; i++) {
        e.restart();
        rematchStarters.add(e.currentIndex);
      }
      expect(rematchStarters.length, greaterThan(1));
    });

    test('إعادة اللعب بتصفّر كل حاجة', () {
      final e = makeGame();
      playLetters(e, 'مصر');
      e.restart();
      expect(e.players.every((p) => p.quarters == 0), isTrue);
      expect(e.usedCountries, isEmpty);
      expect(e.current.id, 0);
      expect(e.phase, GamePhase.playing);
    });
  });
}
