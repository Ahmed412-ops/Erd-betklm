import 'dart:math';

import 'game_engine.dart';
import 'normalize.dart';

sealed class BotAction {
  const BotAction();
}

class BotLetter extends BotAction {
  const BotLetter(this.letter);
  final String letter;
}

class BotChallenge extends BotAction {
  const BotChallenge();
}

/// عقل البوت: بيختار حروف من دول حقيقية، يبلف أحيانًا حسب
/// المستوى، ويشك لما الحروف ما توصّلش لأي دولة.
class BotBrain {
  BotBrain({Random? random}) : _random = random ?? Random();

  final Random _random;

  double _bluffChance(BotDifficulty d) => switch (d) {
    BotDifficulty.easy => 0.30,
    BotDifficulty.medium => 0.12,
    BotDifficulty.hard => 0.03,
  };

  double _catchBluffChance(BotDifficulty d) => switch (d) {
    BotDifficulty.easy => 0.40,
    BotDifficulty.medium => 0.75,
    BotDifficulty.hard => 0.97,
  };

  double _falseChallengeChance(BotDifficulty d) => switch (d) {
    BotDifficulty.easy => 0.10,
    BotDifficulty.medium => 0.03,
    BotDifficulty.hard => 0.0,
  };

  double _answerChance(BotDifficulty d) => switch (d) {
    BotDifficulty.easy => 0.45,
    BotDifficulty.medium => 0.78,
    BotDifficulty.hard => 0.96,
  };

  BotAction decide(GameEngine engine, Player bot) {
    final possible = engine.bank.startingWith(
      engine.letters,
      engine.usedCountries,
    );

    if (engine.letters.isNotEmpty && possible.isEmpty) {
      // اللي قبله بيراوغ: نشك ولا نكمل بلف؟
      if (engine.canChallenge &&
          _random.nextDouble() < _catchBluffChance(bot.difficulty)) {
        return const BotChallenge();
      }
      return BotLetter(_randomLetter());
    }

    if (engine.canChallenge &&
        _random.nextDouble() < _falseChallengeChance(bot.difficulty)) {
      return const BotChallenge();
    }

    // بلف مقصود أحيانًا، بس مش في أول حرف من الكلمة غالبًا.
    if (engine.letters.isNotEmpty &&
        _random.nextDouble() < _bluffChance(bot.difficulty)) {
      return BotLetter(_randomLetter());
    }

    final nextLetters = <String>{
      for (final c in possible)
        for (final form in c.forms)
          if (form.startsWith(engine.letters) &&
              form.length > engine.letters.length)
            form[engine.letters.length],
    }.toList();
    if (nextLetters.isEmpty) return BotLetter(_randomLetter());

    switch (bot.difficulty) {
      case BotDifficulty.easy:
        return BotLetter(nextLetters[_random.nextInt(nextLetters.length)]);
      case BotDifficulty.medium:
        // يفضّل يقفّل الدولة لو يقدر (حركة هجومية).
        final closing = nextLetters
            .where((l) => _closes(engine, engine.letters + l))
            .toList();
        if (closing.isNotEmpty && _random.nextDouble() < 0.7) {
          return BotLetter(closing[_random.nextInt(closing.length)]);
        }
        return BotLetter(nextLetters[_random.nextInt(nextLetters.length)]);
      case BotDifficulty.hard:
        // تقييم: تقفيل = مكسب كبير، وتجنّب حرف يخلي اللي بعدك
        // يقفّل عليك، وفضّل الحروف اللي بتسيب احتمالات كتير.
        String? best;
        var bestScore = double.negativeInfinity;
        for (final letter in nextLetters) {
          final next = engine.letters + letter;
          var score = _random.nextDouble() * 4;
          if (_closes(engine, next)) {
            score += 100;
          } else {
            final after = engine.bank.startingWith(next, engine.usedCountries);
            score += after.length.clamp(0, 20).toDouble();
            final opponentCanClose = after.any(
              (c) => c.forms.any(
                (f) =>
                    f.startsWith(next) &&
                    f.length == next.length + 1 &&
                    _closes(engine, f),
              ),
            );
            if (opponentCanClose) score -= 35;
          }
          if (score > bestScore) {
            bestScore = score;
            best = letter;
          }
        }
        return BotLetter(best!);
    }
  }

  bool _closes(GameEngine engine, String letters) {
    final exact = engine.bank.exact(letters);
    return exact != null &&
        !engine.usedCountries.contains(exact.normalizedPlay) &&
        !engine.bank.hasLongerExtension(letters, engine.usedCountries);
  }

  String _randomLetter() =>
      keyboardLetters[_random.nextInt(keyboardLetters.length)];

  /// رد البوت على تحدي «أشك»: دولة صح باحتمالية حسب المستوى،
  /// أو null لو معرفش (كان بيراوغ أو نسي).
  String? answerChallenge(GameEngine engine, Player bot) {
    final possible = engine.bank.startingWith(
      engine.letters,
      engine.usedCountries,
    );
    if (possible.isEmpty) return null;
    if (_random.nextDouble() > _answerChance(bot.difficulty)) return null;
    // الأقصر أسهل في التذكر غالبًا.
    possible.sort(
      (a, b) => a.normalizedPlay.length.compareTo(b.normalizedPlay.length),
    );
    final pool = possible.take(3).toList();
    final chosen = pool[_random.nextInt(pool.length)];
    // الرد بصيغة بتبدأ بالحروف فعلًا (ممكن تكون الاسم الدارج).
    return engine.bank.formFor(chosen, engine.letters) ?? chosen.display;
  }
}
