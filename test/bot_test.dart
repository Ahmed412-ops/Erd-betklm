import 'dart:math';

import 'package:erd_betklm/data/countries_data.dart';
import 'package:erd_betklm/engine/bot.dart';
import 'package:erd_betklm/engine/country_bank.dart';
import 'package:erd_betklm/engine/game_engine.dart';
import 'package:flutter_test/flutter_test.dart';

GameEngine botGame(BotDifficulty difficulty) {
  return GameEngine(
    bank: CountryBank(allCountries),
    configs: [
      const PlayerConfig(name: 'أنت'),
      PlayerConfig(name: 'بوت1', isBot: true, difficulty: difficulty),
      PlayerConfig(name: 'بوت2', isBot: true, difficulty: difficulty),
      PlayerConfig(name: 'بوت3', isBot: true, difficulty: difficulty),
    ],
  );
}

void main() {
  test('البوت الصعب بيشك لما الحروف ما توصّلش لدولة', () {
    final e = botGame(BotDifficulty.hard);
    final brain = BotBrain(random: Random(7));
    e.addLetter('ز');
    e.addLetter('خ'); // زخ: مفيش دولة
    // الدور على بوت2
    var challenged = false;
    for (var i = 0; i < 20 && !challenged; i++) {
      challenged = brain.decide(e, e.current) is BotChallenge;
    }
    expect(challenged, isTrue);
  });

  test('البوت بيرد على أشك بدولة صح أو يفشل من غير ما يكسر', () {
    final e = botGame(BotDifficulty.hard);
    final brain = BotBrain(random: Random(3));
    e.addLetter('ف');
    e.addLetter('ن');
    e.addLetter('ز');
    e.challenge();
    final answer = brain.answerChallenge(e, e.players[2]);
    if (answer != null) {
      expect(
        e.bank.validateAnswer(answer, e.letters, e.usedCountries),
        isNotNull,
      );
    }
  });

  test('جيم كامل بوتات ضد بعض بيخلص من غير أخطاء', () {
    for (final difficulty in BotDifficulty.values) {
      final e = GameEngine(
        bank: CountryBank(allCountries),
        configs: [
          for (var i = 0; i < 4; i++)
            PlayerConfig(
              name: 'بوت${i + 1}',
              isBot: true,
              difficulty: difficulty,
            ),
        ],
      );
      final brain = BotBrain(random: Random(42));
      var guard = 0;
      while (!e.isFinished && guard++ < 5000) {
        if (e.phase == GamePhase.challenge) {
          final challenged = e.players[e.challengedId!];
          e.resolveChallenge(brain.answerChallenge(e, challenged));
        } else {
          switch (brain.decide(e, e.current)) {
            case BotLetter(:final letter):
              e.addLetter(letter);
            case BotChallenge():
              e.challenge();
          }
        }
      }
      expect(
        e.isFinished,
        isTrue,
        reason: 'الجيم لازم يخلص بمستوى $difficulty',
      );
      expect(e.winner, isNotNull);
    }
  });
}
