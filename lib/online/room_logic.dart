import 'dart:math';

import '../engine/country_bank.dart';
import '../engine/game_engine.dart';

/// منطق غرف الأونلاين النقي: من غير Firebase، عشان يتختبر
/// بمحاكاة. خدمة Firestore بتطبق نفس الدوال دي جوه transaction
/// على مستند الغرفة، فكل الأجهزة تشوف نفس النتيجة.

enum RoomStatus { lobby, playing, finished }

class RoomException implements Exception {
  RoomException(this.message);
  final String message;
  @override
  String toString() => message;
}

class RoomPlayer {
  const RoomPlayer({
    required this.uid,
    required this.name,
    this.isBot = false,
    this.difficulty = BotDifficulty.medium,
    this.ready = false,
    this.left = false,
    this.lastSeenMs = 0,
  });

  final String uid;
  final String name;
  final bool isBot;
  final BotDifficulty difficulty;
  final bool ready;

  /// خرج من الجيم: بيتحول لبوت مؤقت عشان الجيم ما يبوظش.
  final bool left;
  final int lastSeenMs;

  bool get playsAsBot => isBot || left;

  RoomPlayer copyWith({
    bool? isBot,
    bool? ready,
    bool? left,
    int? lastSeenMs,
    String? name,
  }) => RoomPlayer(
    uid: uid,
    name: name ?? this.name,
    isBot: isBot ?? this.isBot,
    difficulty: difficulty,
    ready: ready ?? this.ready,
    left: left ?? this.left,
    lastSeenMs: lastSeenMs ?? this.lastSeenMs,
  );

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'name': name,
    'isBot': isBot,
    'difficulty': difficulty.name,
    'ready': ready,
    'left': left,
    'lastSeenMs': lastSeenMs,
  };

  factory RoomPlayer.fromJson(Map<String, dynamic> json) => RoomPlayer(
    uid: json['uid'] as String,
    name: json['name'] as String,
    isBot: json['isBot'] as bool? ?? false,
    difficulty: BotDifficulty.values.byName(
      json['difficulty'] as String? ?? 'medium',
    ),
    ready: json['ready'] as bool? ?? false,
    left: json['left'] as bool? ?? false,
    lastSeenMs: (json['lastSeenMs'] as num?)?.toInt() ?? 0,
  );
}

/// مراحل ادعاء الوقعة الصوتية (قرار أحمد 2026-12-23):
/// تصويت الشهود بالأغلبية، ثم عرض النتيجة، ولو تعادل العملة
/// بتلف على الشاشة كاملة وتحسم، وبعدها تتطبق النتيجة على الجيم.
enum TrapClaimPhase { voting, result, coinFlip }

/// ادعاء وقعة صوتية شغال: القرد الكامل بيقول إن لاعب نشط رد
/// عليه بالمايك، وباقي البشر الموجودين (ما عدا اللي وقع والقرد
/// المدعي) بيصوّتوا، والأغلبية من الأصوات اللي اتصوّتت فعلًا
/// تحسم. التعادل تحسمه عملة وشين ثابتين من غير اختيار:
/// قرد يرجّع القرد يلعب، وموزة تفشّل الادعاء.
class TrapClaim {
  const TrapClaim({
    required this.monkeyUid,
    required this.replierUid,
    required this.witnessUids,
    this.votes = const {},
    required this.createdMs,
    required this.expiresMs,
    required this.remainingMs,
    this.phase = TrapClaimPhase.voting,
    this.outcome,
    this.phaseExpiresMs = 0,
    this.coinResultMonkey,
  });

  final String monkeyUid;
  final String replierUid;
  final List<String> witnessUids;

  /// uid الشاهد -> صوّت بنعم ولا لا. العرض بيبين العدد بس،
  /// من غير أسماء مين قال ايه.
  final Map<String, bool> votes;
  final int createdMs;

  /// نهاية مهلة التصويت.
  final int expiresMs;

  /// وقت الدور المتبقي لحظة الادعاء؛ المؤقت واقف أثناء التصويت
  /// والعرض والعملة، وبيكمل من هنا لو الادعاء فشل.
  final int remainingMs;

  final TrapClaimPhase phase;

  /// نتيجة محسومة في مرحلة العرض: true الوقعة اتحسبت.
  final bool? outcome;

  /// نهاية المرحلة الحالية (عرض النتيجة/رمي العملة).
  final int phaseExpiresMs;

  /// وش العملة اللي هتقع عليه: true قرد وfalse موزة، متحدد مرة واحدة في حالة
  /// الغرفة فكل الشاشات تشوف نفس النتيجة حتى بعد refresh.
  final bool? coinResultMonkey;

  int get yesCount => votes.values.where((v) => v).length;
  int get noCount => votes.values.where((v) => !v).length;

  /// النتيجة النهائية بعد العملة: وش القرد يعني القرد يرجع يلعب،
  /// ووش الموزة يعني الادعاء فشل. مفيش اختيار للمدعي.
  bool? get coinOutcome => coinResultMonkey;

  TrapClaim copyWith({
    Map<String, bool>? votes,
    TrapClaimPhase? phase,
    bool? outcome,
    int? phaseExpiresMs,
    bool? coinResultMonkey,
  }) => TrapClaim(
    monkeyUid: monkeyUid,
    replierUid: replierUid,
    witnessUids: witnessUids,
    votes: votes ?? this.votes,
    createdMs: createdMs,
    expiresMs: expiresMs,
    remainingMs: remainingMs,
    phase: phase ?? this.phase,
    outcome: outcome ?? this.outcome,
    phaseExpiresMs: phaseExpiresMs ?? this.phaseExpiresMs,
    coinResultMonkey: coinResultMonkey ?? this.coinResultMonkey,
  );

  Map<String, dynamic> toJson() => {
    'monkeyUid': monkeyUid,
    'replierUid': replierUid,
    'witnessUids': witnessUids,
    'votes': votes,
    'createdMs': createdMs,
    'expiresMs': expiresMs,
    'remainingMs': remainingMs,
    'phase': phase.name,
    'outcome': outcome,
    'phaseExpiresMs': phaseExpiresMs,
    'coinResultMonkey': coinResultMonkey,
  };

  factory TrapClaim.fromJson(Map<String, dynamic> json) => TrapClaim(
    monkeyUid: json['monkeyUid'] as String,
    replierUid: json['replierUid'] as String,
    witnessUids: (json['witnessUids'] as List).cast<String>(),
    votes: ((json['votes'] as Map?) ?? {}).cast<String, bool>(),
    createdMs: (json['createdMs'] as num).toInt(),
    expiresMs: (json['expiresMs'] as num).toInt(),
    remainingMs: (json['remainingMs'] as num).toInt(),
    // غرف/نسخ أقدم ما عندهاش الحقول دي: الادعاء يعتبر لسه بيتصوّت.
    // مرحلة اختيار العملة من نسخة أقدم بتتقرأ كرمية عملة،
    // ونتيجتها تتحدد مرة واحدة عند أول تقدّم للادعاء.
    phase: json['phase'] == 'coinChoice'
        ? TrapClaimPhase.coinFlip
        : TrapClaimPhase.values.firstWhere(
            (p) => p.name == json['phase'],
            orElse: () => TrapClaimPhase.voting,
          ),
    outcome: json['outcome'] as bool?,
    phaseExpiresMs: (json['phaseExpiresMs'] as num?)?.toInt() ?? 0,
    coinResultMonkey: json['coinResultMonkey'] as bool?,
  );
}

class RoomData {
  const RoomData({
    required this.code,
    required this.hostUid,
    required this.status,
    required this.players,
    this.engineJson,
    this.version = 0,
    this.deadlineMs = 0,
    this.turnSeconds = 10,
    this.createdMs = 0,
    this.trapClaim,
    this.trapCooldownUntilMs = 0,
    this.trapCooldownMonkeyUid,
  });

  final String code;
  final String hostUid;
  final RoomStatus status;
  final List<RoomPlayer> players;

  /// لقطة حالة المحرك (GameEngine.toJson) أثناء اللعب.
  final Map<String, dynamic>? engineJson;

  /// بيزيد مع كل حركة؛ الحماية من الحركات المكررة/القديمة.
  final int version;

  /// نهاية وقت الدور الحالي (epoch ms)؛ التايم أوت بيتحسب عليه
  /// مع هامش سماح لفرق الساعات بين الأجهزة.
  final int deadlineMs;
  final int turnSeconds;
  final int createdMs;

  /// ادعاء وقعة صوتية شغال (تصويت/نتيجة/عملة)، لو موجود.
  final TrapClaim? trapClaim;

  /// تهدئة بعد ادعاء فاشل عشان القرد ما يزعجش الشلة بادعاءات متكررة.
  final int trapCooldownUntilMs;
  final String? trapCooldownMonkeyUid;

  List<String> get memberUids => [
    for (final p in players)
      if (!p.isBot) p.uid,
  ];

  RoomPlayer? playerByUid(String uid) {
    for (final p in players) {
      if (p.uid == uid) return p;
    }
    return null;
  }

  int indexOfUid(String uid) => players.indexWhere((p) => p.uid == uid);

  RoomData copyWith({
    String? hostUid,
    RoomStatus? status,
    List<RoomPlayer>? players,
    Map<String, dynamic>? engineJson,
    int? version,
    int? deadlineMs,
    int? turnSeconds,
    TrapClaim? trapClaim,
    bool clearTrapClaim = false,
    int? trapCooldownUntilMs,
    String? trapCooldownMonkeyUid,
  }) => RoomData(
    code: code,
    hostUid: hostUid ?? this.hostUid,
    status: status ?? this.status,
    players: players ?? this.players,
    engineJson: engineJson ?? this.engineJson,
    version: version ?? this.version,
    deadlineMs: deadlineMs ?? this.deadlineMs,
    turnSeconds: turnSeconds ?? this.turnSeconds,
    createdMs: createdMs,
    trapClaim: clearTrapClaim ? null : (trapClaim ?? this.trapClaim),
    trapCooldownUntilMs: trapCooldownUntilMs ?? this.trapCooldownUntilMs,
    trapCooldownMonkeyUid: trapCooldownMonkeyUid ?? this.trapCooldownMonkeyUid,
  );

  Map<String, dynamic> toJson() => {
    'code': code,
    'hostUid': hostUid,
    'status': status.name,
    'players': [for (final p in players) p.toJson()],
    'memberUids': memberUids,
    'engine': engineJson,
    'version': version,
    'deadlineMs': deadlineMs,
    'turnSeconds': turnSeconds,
    'createdMs': createdMs,
    'trapClaim': trapClaim?.toJson(),
    'trapCooldownUntilMs': trapCooldownUntilMs,
    'trapCooldownMonkeyUid': trapCooldownMonkeyUid,
  };

  factory RoomData.fromJson(Map<String, dynamic> json) => RoomData(
    code: json['code'] as String,
    hostUid: json['hostUid'] as String,
    status: RoomStatus.values.byName(json['status'] as String),
    players: [
      for (final p in (json['players'] as List))
        RoomPlayer.fromJson((p as Map).cast<String, dynamic>()),
    ],
    engineJson: (json['engine'] as Map?)?.cast<String, dynamic>(),
    version: (json['version'] as num?)?.toInt() ?? 0,
    deadlineMs: (json['deadlineMs'] as num?)?.toInt() ?? 0,
    turnSeconds: (json['turnSeconds'] as num?)?.toInt() ?? 10,
    createdMs: (json['createdMs'] as num?)?.toInt() ?? 0,
    trapClaim: json['trapClaim'] == null
        ? null
        : TrapClaim.fromJson(
            (json['trapClaim'] as Map).cast<String, dynamic>(),
          ),
    trapCooldownUntilMs: (json['trapCooldownUntilMs'] as num?)?.toInt() ?? 0,
    trapCooldownMonkeyUid: json['trapCooldownMonkeyUid'] as String?,
  );

  /// محرك مسترجع من اللقطة على إعدادات لاعبين الغرفة.
  /// [random] بيستخدم بس عند بدء جيم جديد لاختيار البادئ،
  /// وبيتحفظ في لقطة الحالة فكل الأجهزة تشوف نفس البادئ.
  GameEngine engine(CountryBank bank, {Random? random}) {
    final engine = GameEngine(
      bank: bank,
      configs: [
        for (final p in players)
          PlayerConfig(
            name: p.name,
            isBot: p.playsAsBot,
            difficulty: p.difficulty,
          ),
      ],
      turnSeconds: turnSeconds,
      challengeSeconds: challengeSecondsDefault,
      comebackWithBots: true,
      random: random,
    );
    if (engineJson != null) engine.restore(engineJson!);
    return engine;
  }
}

/// كود غرفة قصير من غير حروف بتتلخبط (0/O و1/I).
String generateRoomCode(Random random) {
  const chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  return List.generate(6, (_) => chars[random.nextInt(chars.length)]).join();
}

const botNames = [
  'قرد الشلة',
  'أبو ربع',
  'سريع البديهة',
  'المراوغ',
  'حكيم الغابة',
  'زعيم القرود',
  'البلاف',
];

RoomData createRoom({
  required String code,
  required String hostUid,
  required String hostName,
  required int nowMs,
  int turnSeconds = 10,
}) => RoomData(
  code: code,
  hostUid: hostUid,
  status: RoomStatus.lobby,
  players: [
    RoomPlayer(uid: hostUid, name: hostName, ready: true, lastSeenMs: nowMs),
  ],
  turnSeconds: turnSeconds,
  createdMs: nowMs,
);

RoomData joinRoom(
  RoomData room, {
  required String uid,
  required String name,
  required int nowMs,
}) {
  if (room.status != RoomStatus.lobby) {
    throw RoomException('الجيم بدأ خلاص في الغرفة دي');
  }
  final existing = room.playerByUid(uid);
  if (existing != null) {
    return room.copyWith(
      players: [
        for (final p in room.players)
          p.uid == uid ? p.copyWith(lastSeenMs: nowMs, left: false) : p,
      ],
    );
  }
  if (room.players.length >= 8) {
    throw RoomException('الغرفة كاملة (8 لاعبين)');
  }
  return room.copyWith(
    players: [
      ...room.players,
      RoomPlayer(uid: uid, name: name, lastSeenMs: nowMs),
    ],
    version: room.version + 1,
  );
}

void _requireHost(RoomData room, String uid) {
  if (room.hostUid != uid) throw RoomException('صاحب الغرفة بس يقدر يعمل كده');
}

RoomData addBot(
  RoomData room, {
  required String actorUid,
  required BotDifficulty difficulty,
}) {
  _requireHost(room, actorUid);
  if (room.status != RoomStatus.lobby) {
    throw RoomException('البوتات بتتضاف في اللوبي بس');
  }
  if (room.players.length >= 8) throw RoomException('الغرفة كاملة');
  final usedNames = room.players.map((p) => p.name).toSet();
  final name = botNames.firstWhere(
    (n) => !usedNames.contains(n),
    orElse: () => 'بوت ${room.players.length}',
  );
  return room.copyWith(
    players: [
      ...room.players,
      RoomPlayer(
        uid: 'bot-${room.version}-${room.players.length}',
        name: name,
        isBot: true,
        difficulty: difficulty,
        ready: true,
      ),
    ],
    version: room.version + 1,
  );
}

RoomData removePlayer(
  RoomData room, {
  required String actorUid,
  required String targetUid,
}) {
  if (actorUid != targetUid) _requireHost(room, actorUid);
  if (room.status == RoomStatus.lobby) {
    final players = room.players.where((p) => p.uid != targetUid).toList();
    if (players.isEmpty) throw RoomException('الغرفة فضيت');
    var hostUid = room.hostUid;
    if (hostUid == targetUid) {
      hostUid = players.firstWhere((p) => !p.isBot).uid;
    }
    return room.copyWith(
      players: players,
      hostUid: hostUid,
      version: room.version + 1,
    );
  }
  // أثناء اللعب: اللي يخرج يتحول لبوت والجيم يكمل،
  // ولو صاحب الغرفة خرج الملكية بتتنقل لأول بشري موجود.
  final players = [
    for (final p in room.players)
      p.uid == targetUid ? p.copyWith(left: true) : p,
  ];
  var hostUid = room.hostUid;
  if (hostUid == targetUid) {
    final next = players.where((p) => !p.playsAsBot).firstOrNull;
    if (next != null) hostUid = next.uid;
  }
  return room.copyWith(
    players: players,
    hostUid: hostUid,
    version: room.version + 1,
  );
}

RoomData setReady(RoomData room, {required String uid, required bool ready}) {
  return room.copyWith(
    players: [
      for (final p in room.players) p.uid == uid ? p.copyWith(ready: ready) : p,
    ],
    version: room.version + 1,
  );
}

RoomData touchPresence(
  RoomData room, {
  required String uid,
  required int nowMs,
}) {
  return room.copyWith(
    players: [
      for (final p in room.players)
        p.uid == uid ? p.copyWith(lastSeenMs: nowMs) : p,
    ],
  );
}

/// لو صاحب الغرفة انقطع، أي عضو يقدر يستلم الملكية عشان
/// البوتات والتايم أوت يفضلوا شغالين.
RoomData claimHostIfStale(
  RoomData room, {
  required String uid,
  required int nowMs,
  int staleAfterMs = 25000,
}) {
  final host = room.playerByUid(room.hostUid);
  final stale =
      host == null || host.left || nowMs - host.lastSeenMs > staleAfterMs;
  if (!stale || room.hostUid == uid) return room;
  if (room.playerByUid(uid) == null) throw RoomException('مش عضو في الغرفة');
  return room.copyWith(hostUid: uid, version: room.version + 1);
}

RoomData startGame(
  RoomData room, {
  required String actorUid,
  required int nowMs,
  required CountryBank bank,
  Random? random,
}) {
  _requireHost(room, actorUid);
  if (room.status != RoomStatus.lobby) {
    throw RoomException('الجيم شغال أصلًا');
  }
  if (room.players.length < 3) {
    throw RoomException('لازم 3 لاعبين على الأقل (ضيف بوتات لو ناقص)');
  }
  final notReady = room.players.where((p) => !p.isBot && !p.ready);
  if (notReady.isNotEmpty) {
    throw RoomException('لسه في لاعبين مش جاهزين');
  }
  final engine = room.engine(bank, random: random ?? Random());
  return room.copyWith(
    status: RoomStatus.playing,
    engineJson: engine.toJson(),
    version: room.version + 1,
    deadlineMs: nowMs + room.turnSeconds * 1000,
  );
}

sealed class RoomMove {
  const RoomMove();
}

class LetterMove extends RoomMove {
  const LetterMove(this.letter);
  final String letter;
}

class ChallengeMove extends RoomMove {
  const ChallengeMove();
}

class AnswerMove extends RoomMove {
  const AnswerMove(this.answer);
  final String? answer;
}

class TimeoutMove extends RoomMove {
  const TimeoutMove();
}

/// هامش سماح قبل قبول التايم أوت عشان فرق ساعات الأجهزة.
const timeoutGraceMs = 1500;

/// تطبيق حركة واحدة على الغرفة مع التحقق من صاحب الحق فيها.
/// [expectedVersion] بيمنع الحركات المكررة أو المبنية على حالة قديمة.
RoomData applyMove(
  RoomData room, {
  required String actorUid,
  required RoomMove move,
  required int expectedVersion,
  required int nowMs,
  required CountryBank bank,
}) {
  if (room.status != RoomStatus.playing) {
    throw RoomException('الجيم مش شغال');
  }
  if (room.trapClaim != null) {
    throw RoomException('استنى تصويت الشهود على الوقعة يخلص الأول');
  }
  if (expectedVersion != room.version) {
    throw RoomException('الحالة اتغيرت، حدّث وحاول تاني');
  }
  final actor = room.playerByUid(actorUid);
  if (actor == null || actor.isBot) {
    throw RoomException('مش عضو في الغرفة');
  }
  final engine = room.engine(bank);

  bool isHostDrivingBot(int playerIndex) =>
      actorUid == room.hostUid && room.players[playerIndex].playsAsBot;

  switch (move) {
    case LetterMove(:final letter):
      if (engine.current.id != room.indexOfUid(actorUid) &&
          !isHostDrivingBot(engine.current.id)) {
        throw RoomException('مش دورك');
      }
      engine.addLetter(letter);
    case ChallengeMove():
      if (engine.current.id != room.indexOfUid(actorUid) &&
          !isHostDrivingBot(engine.current.id)) {
        throw RoomException('مش دورك');
      }
      engine.challenge();
    case AnswerMove(:final answer):
      if (engine.phase != GamePhase.challenge) {
        throw RoomException('مفيش تحدي شغال');
      }
      if (engine.challengedId != room.indexOfUid(actorUid) &&
          !isHostDrivingBot(engine.challengedId!)) {
        throw RoomException('الرد على المتشكك فيه بس');
      }
      engine.resolveChallenge(answer);
    case TimeoutMove():
      if (nowMs < room.deadlineMs + timeoutGraceMs) {
        throw RoomException('الوقت لسه ما خلصش');
      }
      if (engine.phase == GamePhase.challenge) {
        engine.resolveChallenge(null);
      } else {
        engine.timeout();
      }
  }

  final finished = engine.isFinished;
  return room.copyWith(
    status: finished ? RoomStatus.finished : RoomStatus.playing,
    engineJson: engine.toJson(),
    version: room.version + 1,
    deadlineMs: finished
        ? 0
        : nowMs +
              (engine.phase == GamePhase.challenge
                      ? engine.challengeSeconds
                      : engine.turnSeconds) *
                  1000,
  );
}

/// مهلة تصويت الشهود على ادعاء الوقعة الصوتية.
const trapClaimSeconds = 15;

/// مدة عرض نتيجة التصويت (نعم/لا) قبل ما الجيم يكمل.
const trapResultShowMs = 3500;

/// مدة مرحلة العملة كلها: لف حوالي 3.2 ثانية بتتباطأ ثم لحظة
/// استقرار وعرض النتيجة قبل تطبيقها وكشف البورد.
const trapCoinFlipMs = 4600;

/// تهدئة القرد بعد ادعاء فاشل قبل ما يدّعي تاني.
const trapCooldownMs = 30000;

/// بدء ادعاء وقعة صوتية: القرد الكامل بيختار اللي رد عليه بالمايك،
/// وباقي البشر الموجودين ما عداه واللي وقع بيبقوا شهود بيصوّتوا
/// بالأغلبية. مؤقت الدور بيقف طول التصويت والعرض والعملة.
/// بيشتغل حتى لو فاضل اتنين نشطين (قرار أحمد)،
/// بس لازم شاهد بشري واحد على الأقل وإلا الادعاء ما يتبعتش.
RoomData startVoiceTrapClaim(
  RoomData room, {
  required String monkeyUid,
  required String replierUid,
  required int nowMs,
  required CountryBank bank,
}) {
  if (room.status != RoomStatus.playing) {
    throw RoomException('الجيم مش شغال');
  }
  if (room.trapClaim != null) {
    throw RoomException('في ادعاء وقعة شغال، استنى الشهود يحسموه');
  }
  if (room.trapCooldownMonkeyUid == monkeyUid &&
      nowMs < room.trapCooldownUntilMs) {
    throw RoomException('استنى شوية قبل ما تدّعي وقعة تانية');
  }
  final monkeyIndex = room.indexOfUid(monkeyUid);
  final replierIndex = room.indexOfUid(replierUid);
  if (monkeyIndex < 0 || replierIndex < 0) {
    throw RoomException('لاعب مش موجود');
  }
  if (room.players[monkeyIndex].isBot ||
      room.players[replierIndex].isBot ||
      room.players[monkeyIndex].left ||
      room.players[replierIndex].left) {
    throw RoomException('الوقعة الصوتية بين البشر الموجودين بس');
  }
  final engine = room.engine(bank);
  if (engine.phase != GamePhase.playing) {
    throw RoomException('استنى لما التحدي يخلص');
  }
  if (!engine.players[monkeyIndex].isFullMonkey) {
    throw RoomException('القرد الكامل بس يقدر يدّعي وقعة');
  }
  if (!engine.players[replierIndex].isActive) {
    throw RoomException('اللي رد لازم يكون لاعب نشط');
  }
  final witnesses = [
    for (final p in room.players)
      if (!p.isBot && !p.left && p.uid != monkeyUid && p.uid != replierUid)
        p.uid,
  ];
  if (witnesses.isEmpty) {
    throw RoomException(
      'مفيش شهود بشر في الغرفة، الوقعة الصوتية محتاجة تصويت الشهود',
    );
  }
  final remaining = (room.deadlineMs - nowMs).clamp(0, 1 << 31);
  return room.copyWith(
    trapClaim: TrapClaim(
      monkeyUid: monkeyUid,
      replierUid: replierUid,
      witnessUids: witnesses,
      createdMs: nowMs,
      expiresMs: nowMs + trapClaimSeconds * 1000,
      remainingMs: remaining,
    ),
    version: room.version + 1,
  );
}

RoomData _failTrapClaim(RoomData room, {required int nowMs}) {
  final claim = room.trapClaim!;
  return room.copyWith(
    clearTrapClaim: true,
    trapCooldownUntilMs: nowMs + trapCooldownMs,
    trapCooldownMonkeyUid: claim.monkeyUid,
    // مؤقت الدور بيكمل من حيث وقف.
    deadlineMs: nowMs + claim.remainingMs,
    version: room.version + 1,
  );
}

/// تطبيق نتيجة محسومة على الجيم: نجاح الوقعة يرجّع القرد
/// بنفس قواعد المحرك ودور جديد، وفشلها يكمل الدور من حيث وقف
/// مع تهدئة قبل ادعاء تاني.
RoomData _applyTrapOutcome(
  RoomData room, {
  required int nowMs,
  required bool success,
  required CountryBank bank,
}) {
  if (!success) return _failTrapClaim(room, nowMs: nowMs);
  final claim = room.trapClaim!;
  final engine = room.engine(bank);
  engine.monkeyTrap(
    monkeyId: room.indexOfUid(claim.monkeyUid),
    replierId: room.indexOfUid(claim.replierUid),
    witnessedVoice: true,
  );
  final finished = engine.isFinished;
  return room.copyWith(
    status: finished ? RoomStatus.finished : RoomStatus.playing,
    engineJson: engine.toJson(),
    clearTrapClaim: true,
    version: room.version + 1,
    deadlineMs: finished ? 0 : nowMs + engine.turnSeconds * 1000,
  );
}

/// حسم التصويت من الأصوات اللي اتصوّتت فعلًا: صفر أصوات يفشل،
/// الأغلبية تحسم، والتعادل (صوت على الأقل لكل جهة) يدخل مرحلة
/// العملة. النتيجة بتتعرض الأول قبل ما تتطبق على الجيم.
RoomData _resolveTrapVotes(
  RoomData room, {
  required int nowMs,
  Random? random,
}) {
  final claim = room.trapClaim!;
  final yes = claim.yesCount;
  final no = claim.noCount;
  if (yes == no && yes > 0) {
    // تعادل: العملة تحسم فورًا من غير اختيار للمدعي، ووشها
    // بيتحدد هنا مرة واحدة جوه حالة الغرفة.
    final rng = random ?? Random.secure();
    return room.copyWith(
      trapClaim: claim.copyWith(
        phase: TrapClaimPhase.coinFlip,
        phaseExpiresMs: nowMs + trapCoinFlipMs,
        coinResultMonkey: rng.nextBool(),
      ),
      version: room.version + 1,
    );
  }
  return room.copyWith(
    trapClaim: claim.copyWith(
      phase: TrapClaimPhase.result,
      outcome: yes > no,
      phaseExpiresMs: nowMs + trapResultShowMs,
    ),
    version: room.version + 1,
  );
}

/// تصويت شاهد واحد. الأغلبية من الأصوات الفعلية تحسم (قرار
/// أحمد 2026-12-23 بدل الإجماع): الساكت لحد انتهاء المهلة مش
/// بيتحسب مع ولا ضد، ولو النتيجة اتحسمت حسابيًا قبل المهلة
/// (الأصوات الباقية مستحيل تقلبها) بتخلص فورًا.
RoomData voteVoiceTrap(
  RoomData room, {
  required String witnessUid,
  required bool yes,
  required int nowMs,
  required CountryBank bank,
  Random? random,
}) {
  final claim = room.trapClaim;
  if (claim == null) throw RoomException('مفيش ادعاء وقعة شغال');
  if (claim.phase != TrapClaimPhase.voting) {
    throw RoomException('التصويت خلص خلاص');
  }
  if (!claim.witnessUids.contains(witnessUid)) {
    throw RoomException('انت مش من شهود الوقعة دي');
  }
  if (claim.votes.containsKey(witnessUid)) {
    throw RoomException('صوّتت خلاص');
  }
  if (nowMs > claim.expiresMs) {
    // صوت متأخر بعد المهلة ما يتحسبش؛ الحسم بالأصوات اللي وصلت.
    return _resolveTrapVotes(room, nowMs: nowMs, random: random);
  }
  final votes = {...claim.votes, witnessUid: yes};
  final voted = claim.copyWith(votes: votes);
  final remaining = claim.witnessUids.length - votes.length;
  final decided =
      remaining == 0 ||
      voted.yesCount > voted.noCount + remaining ||
      voted.noCount > voted.yesCount + remaining;
  final next = room.copyWith(trapClaim: voted, version: room.version + 1);
  return decided ? _resolveTrapVotes(next, nowMs: nowMs, random: random) : next;
}

/// ادعاء قديم من نسخة فيها مرحلة اختيار عملة وصل لمرحلة الرمية
/// من غير نتيجة محسومة: الوش يتحدد هنا مرة واحدة وتبدأ الرمية.
RoomData _settleLegacyCoin(
  RoomData room, {
  required int nowMs,
  Random? random,
}) {
  final claim = room.trapClaim!;
  final rng = random ?? Random.secure();
  return room.copyWith(
    trapClaim: claim.copyWith(
      phaseExpiresMs: nowMs + trapCoinFlipMs,
      coinResultMonkey: rng.nextBool(),
    ),
    version: room.version + 1,
  );
}

/// تقدّم ادعاء الوقعة بعد انتهاء مهلة مرحلته الحالية. أي عضو
/// يقدر يندهها فالجيم ما يعلّقش لو حد انقطع: انتهاء التصويت
/// يحسم بالأصوات الفعلية (والتعادل يدخل العملة)،
/// وانتهاء عرض النتيجة/رمية العملة يطبّق النتيجة على الجيم.
RoomData expireVoiceTrapClaim(
  RoomData room, {
  required int nowMs,
  required CountryBank bank,
  Random? random,
}) {
  final claim = room.trapClaim;
  if (claim == null) return room;
  switch (claim.phase) {
    case TrapClaimPhase.voting:
      if (nowMs <= claim.expiresMs) return room;
      return _resolveTrapVotes(room, nowMs: nowMs, random: random);
    case TrapClaimPhase.result:
      if (nowMs <= claim.phaseExpiresMs) return room;
      return _applyTrapOutcome(
        room,
        nowMs: nowMs,
        success: claim.outcome ?? false,
        bank: bank,
      );
    case TrapClaimPhase.coinFlip:
      if (claim.coinResultMonkey == null) {
        return _settleLegacyCoin(room, nowMs: nowMs, random: random);
      }
      if (nowMs <= claim.phaseExpiresMs) return room;
      return _applyTrapOutcome(
        room,
        nowMs: nowMs,
        success: claim.coinOutcome ?? false,
        bank: bank,
      );
  }
}

/// رجوع للوبي بعد نهاية الجيم عشان جيم تاني بنفس الشلة.
RoomData backToLobby(RoomData room, {required String actorUid}) {
  _requireHost(room, actorUid);
  return RoomData(
    code: room.code,
    hostUid: room.hostUid,
    status: RoomStatus.lobby,
    players: [
      for (final p in room.players)
        p.copyWith(ready: p.isBot || p.uid == room.hostUid, left: false),
    ],
    version: room.version + 1,
    turnSeconds: room.turnSeconds,
    createdMs: room.createdMs,
  );
}
