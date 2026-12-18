import 'dart:math';

import 'country_bank.dart';
import 'normalize.dart';

/// مهلة رد المتشكك فيه على تحدي «أشك» (قرار أحمد 2026-12-18).
const int challengeSecondsDefault = 15;

enum BotDifficulty { easy, medium, hard }

extension BotDifficultyLabel on BotDifficulty {
  String get label => switch (this) {
    BotDifficulty.easy => 'سهل',
    BotDifficulty.medium => 'متوسط',
    BotDifficulty.hard => 'صعب',
  };
}

class PlayerConfig {
  const PlayerConfig({
    required this.name,
    this.isBot = false,
    this.difficulty = BotDifficulty.medium,
  });

  final String name;
  final bool isBot;
  final BotDifficulty difficulty;
}

class Player {
  Player(this.id, this.config);

  final int id;
  final PlayerConfig config;
  int quarters = 0;

  String get name => config.name;
  bool get isBot => config.isBot;
  BotDifficulty get difficulty => config.difficulty;
  bool get isFullMonkey => quarters >= 4;
  bool get isActive => !isFullMonkey;
}

enum GamePhase { playing, challenge, finished }

enum GameEventType {
  letterAdded,
  countryClosed,
  timeout,
  challengeStarted,
  challengeAnswered, // المتشكك فيه جاب دولة صح
  challengeFailed, // المتشكك فيه معرفش
  monkeyTrap, // قرد كامل وقّع حد رد عليه ورجع
  gameOver,
}

/// حدث واحد حصل في اللعبة، الواجهة بتعرضه للاعبين.
class GameEvent {
  const GameEvent(
    this.type, {
    this.actorId,
    this.targetId,
    this.country,
    this.letter,
  });

  final GameEventType type;

  /// اللي عمل الحركة (قفّل / شك / وقّع...).
  final int? actorId;

  /// اللي خد الربع أو اللي اتشك فيه أو اللي رد على القرد.
  final int? targetId;

  final Country? country;
  final String? letter;
}

/// محرك لعبة «ربع قرد» — دول بس، على قواعد أحمد المؤكدة.
/// نقي وقابل للاختبار: مفيش واجهة ولا مؤقتات هنا، الوقت
/// مسؤولية الواجهة وبتنده [timeout] لما يخلص.
class GameEngine {
  GameEngine({
    required this.bank,
    required List<PlayerConfig> configs,
    this.turnSeconds = 10,
    this.challengeSeconds = challengeSecondsDefault,
    this.comebackWithBots = false,
    int? starterIndex,
    Random? random,
  }) : players = [
         for (var i = 0; i < configs.length; i++) Player(i, configs[i]),
       ],
       _random = random {
    if (configs.length < 3 || configs.length > 8) {
      throw ArgumentError('عدد اللاعبين لازم يكون من 3 لـ 8');
    }
    // أول لاعب يبدأ بأول حرف عشوائي كل جيم (قرار أحمد 2026-12-18)
    // لما يتبعت random؛ من غيره يبدأ أول لاعب (للاختبارات).
    currentIndex = starterIndex ?? random?.nextInt(configs.length) ?? 0;
    if (currentIndex < 0 || currentIndex >= configs.length) {
      throw ArgumentError('البادئ بره عدد اللاعبين');
    }
  }

  final Random? _random;

  final CountryBank bank;
  final List<Player> players;
  final int turnSeconds;
  final int challengeSeconds;

  /// الأونلاين: رجوع القرد بالشات شغال بين البشر حتى لو في بوتات.
  final bool comebackWithBots;

  GamePhase phase = GamePhase.playing;

  /// الحروف اللي اتبنت في الكلمة الحالية (موحّدة).
  String letters = '';

  int currentIndex = 0;

  /// آخر لاعب زوّد حرف (هو اللي بيتحاسب لو حد شك).
  int? lastPlayerId;

  int? challengerId;
  int? challengedId;
  int? winnerId;

  /// دول اتقفلت أو اتقالت في تحدي، ما تتكررش في نفس الجيم.
  final Set<String> usedCountries = {};

  final List<GameEvent> history = [];

  Player get current => players[currentIndex];
  List<Player> get activePlayers => players.where((p) => p.isActive).toList();
  int get activeCount => activePlayers.length;
  List<Player> get fullMonkeys => players.where((p) => p.isFullMonkey).toList();
  bool get isFinished => phase == GamePhase.finished;
  Player? get winner => winnerId == null ? null : players[winnerId!];

  /// رجوع القرد الكامل بالكلام شغال في لعب البشر على نفس
  /// الموبايل بس؛ في وضع البوتات القرد الكامل بيطلع نهائي.
  bool get allowComeback =>
      (comebackWithBots || players.every((p) => !p.isBot)) &&
      activeCount >= 3 &&
      !isFinished;

  bool get canChallenge =>
      phase == GamePhase.playing &&
      letters.isNotEmpty &&
      lastPlayerId != null &&
      lastPlayerId != current.id;

  int _nextActiveIndex(int fromIndex, {bool includeFrom = false}) {
    for (var step = includeFrom ? 0 : 1; step <= players.length; step++) {
      final idx = (fromIndex + step) % players.length;
      if (players[idx].isActive) return idx;
    }
    return fromIndex;
  }

  /// يدي ربع للاعب ويرجع true لو الجيم خلص بسببها.
  bool _awardQuarter(Player player) {
    player.quarters++;
    if (activeCount <= 1) {
      phase = GamePhase.finished;
      winnerId = activePlayers.isEmpty ? null : activePlayers.first.id;
      history.add(GameEvent(GameEventType.gameOver, actorId: winnerId));
      return true;
    }
    return false;
  }

  void _resetWord(int starterIndex) {
    letters = '';
    lastPlayerId = null;
    challengerId = null;
    challengedId = null;
    phase = GamePhase.playing;
    currentIndex = starterIndex;
  }

  /// اللاعب الحالي يزوّد حرف. لو الحرف قفّل دولة كاملة ومفيش
  /// دولة أطول بتكملها، اللي بعده ياخد ربع ويبدأ كلمة جديدة.
  GameEvent addLetter(String rawLetter) {
    if (phase != GamePhase.playing) {
      throw StateError('مش وقت إضافة حروف دلوقتي');
    }
    final letter = normalizeArabic(rawLetter);
    if (letter.length != 1) {
      throw ArgumentError('لازم حرف واحد بس');
    }
    final actor = current;
    letters += letter;
    lastPlayerId = actor.id;

    final exact = bank.exact(letters);
    final closes =
        exact != null &&
        !usedCountries.contains(exact.normalizedPlay) &&
        !bank.hasLongerExtension(letters, usedCountries);
    if (!closes) {
      final event = GameEvent(
        GameEventType.letterAdded,
        actorId: actor.id,
        letter: letter,
      );
      history.add(event);
      currentIndex = _nextActiveIndex(currentIndex);
      return event;
    }

    // تقفيل هجومي: اللي بعدك يلبس ربع ويبدأ هو.
    usedCountries.add(exact.normalizedPlay);
    final victimIndex = _nextActiveIndex(currentIndex);
    final victim = players[victimIndex];
    final event = GameEvent(
      GameEventType.countryClosed,
      actorId: actor.id,
      targetId: victim.id,
      country: exact,
      letter: letter,
    );
    history.add(event);
    if (_awardQuarter(victim)) return event;
    // لو اللي هيبدأ بقى قرد كامل، اللي بعده النشط هو اللي يبدأ.
    final starter = victim.isActive
        ? victimIndex
        : _nextActiveIndex(victimIndex);
    _resetWord(starter);
    return event;
  }

  /// اللاعب الحالي يشك في اللي قبله.
  GameEvent challenge() {
    if (!canChallenge) {
      throw StateError('مفيش حد يتشك فيه دلوقتي');
    }
    challengerId = current.id;
    challengedId = lastPlayerId;
    phase = GamePhase.challenge;
    final event = GameEvent(
      GameEventType.challengeStarted,
      actorId: challengerId,
      targetId: challengedId,
    );
    history.add(event);
    return event;
  }

  /// حسم التحدي بإجابة المتشكك فيه (null أو فاضية = معرفش/الوقت خلص).
  /// كسبان التحدي يبدأ الكلمة الجديدة والخسران ياخد ربع.
  GameEvent resolveChallenge(String? answer) {
    if (phase != GamePhase.challenge) {
      throw StateError('مفيش تحدي شغال');
    }
    final challenger = players[challengerId!];
    final challenged = players[challengedId!];
    final country = (answer == null || answer.trim().isEmpty)
        ? null
        : bank.validateAnswer(answer, letters, usedCountries);

    if (country != null) {
      // الشك غلط: المتشكك ياخد ربع، والمتشكك فيه يبدأ.
      usedCountries.add(country.normalizedPlay);
      final event = GameEvent(
        GameEventType.challengeAnswered,
        actorId: challenged.id,
        targetId: challenger.id,
        country: country,
      );
      history.add(event);
      if (_awardQuarter(challenger)) return event;
      _resetWord(challenged.id);
      return event;
    }

    // الشك صح: المتشكك فيه ياخد ربع، والمتشكك يبدأ.
    final event = GameEvent(
      GameEventType.challengeFailed,
      actorId: challenger.id,
      targetId: challenged.id,
    );
    history.add(event);
    if (_awardQuarter(challenged)) return event;
    _resetWord(challenger.id);
    return event;
  }

  /// وقت اللاعب الحالي خلص: ياخد ربع وهو نفسه يبدأ من جديد
  /// (إلا لو بقى قرد كامل، ساعتها اللي بعده النشط يبدأ).
  GameEvent timeout() {
    if (phase != GamePhase.playing) {
      throw StateError('مفيش دور شغال');
    }
    final actor = current;
    final event = GameEvent(
      GameEventType.timeout,
      actorId: actor.id,
      targetId: actor.id,
    );
    history.add(event);
    if (_awardQuarter(actor)) return event;
    final starter = actor.isActive ? actor.id : _nextActiveIndex(actor.id);
    _resetWord(starter);
    return event;
  }

  /// قرد كامل وقّع لاعب نشط رد عليه: القرد ينزل ل3 ويرجع
  /// ويبدأ كلمة جديدة، واللي رد يزيد ربع (ممكن يبقى هو القرد).
  ///
  /// [witnessedVoice] للأونلاين بس (قرار أحمد 2026-12-17): الوقعة
  /// الصوتية بشهادة كل الموجودين بتشتغل حتى لو فاضل اتنين نشطين،
  /// لأن الشهود بيحسموا إن الرد حصل فعلًا. الوقعة النصية في الشات
  /// والمحلي لسه محتاجين 3 نشطين على الأقل.
  GameEvent monkeyTrap({
    required int monkeyId,
    required int replierId,
    bool witnessedVoice = false,
  }) {
    final allowed = witnessedVoice
        ? (comebackWithBots || players.every((p) => !p.isBot)) &&
              activeCount >= 2 &&
              !isFinished
        : allowComeback;
    if (!allowed) {
      throw StateError('رجوع القرد مش متاح دلوقتي');
    }
    if (phase != GamePhase.playing) {
      throw StateError('استنى لما التحدي يخلص');
    }
    final monkey = players[monkeyId];
    final replier = players[replierId];
    if (!monkey.isFullMonkey) {
      throw ArgumentError('اللاعب ده مش قرد كامل');
    }
    if (!replier.isActive) {
      throw ArgumentError('اللي رد لازم يكون لاعب نشط');
    }
    monkey.quarters = 3;
    replier.quarters++;
    final event = GameEvent(
      GameEventType.monkeyTrap,
      actorId: monkey.id,
      targetId: replier.id,
    );
    history.add(event);
    _resetWord(monkey.id);
    return event;
  }

  /// حفظ الحالة كاملة (للمزامنة أونلاين عبر Firestore).
  Map<String, dynamic> toJson() => {
    'phase': phase.name,
    'letters': letters,
    'currentIndex': currentIndex,
    'lastPlayerId': lastPlayerId,
    'challengerId': challengerId,
    'challengedId': challengedId,
    'winnerId': winnerId,
    'quarters': [for (final p in players) p.quarters],
    'usedCountries': usedCountries.toList(),
    'lastEvent': history.isEmpty
        ? null
        : {
            'type': history.last.type.name,
            'actorId': history.last.actorId,
            'targetId': history.last.targetId,
            'country': history.last.country?.display,
            'letter': history.last.letter,
          },
  };

  /// استرجاع حالة محفوظة على نفس إعدادات اللاعبين.
  void restore(Map<String, dynamic> json) {
    phase = GamePhase.values.byName(json['phase'] as String);
    letters = json['letters'] as String? ?? '';
    currentIndex = (json['currentIndex'] as num).toInt();
    lastPlayerId = (json['lastPlayerId'] as num?)?.toInt();
    challengerId = (json['challengerId'] as num?)?.toInt();
    challengedId = (json['challengedId'] as num?)?.toInt();
    winnerId = (json['winnerId'] as num?)?.toInt();
    final quarters = (json['quarters'] as List).cast<num>();
    for (var i = 0; i < players.length && i < quarters.length; i++) {
      players[i].quarters = quarters[i].toInt();
    }
    usedCountries
      ..clear()
      ..addAll((json['usedCountries'] as List).cast<String>());
  }

  /// جيم جديد بنفس اللاعبين.
  void restart() {
    for (final p in players) {
      p.quarters = 0;
    }
    usedCountries.clear();
    history.clear();
    winnerId = null;
    // ريماتش: بادئ عشوائي جديد.
    _resetWord(_random?.nextInt(players.length) ?? 0);
  }
}
