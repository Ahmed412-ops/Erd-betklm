import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/countries_data.dart';
import '../engine/bot.dart';
import '../engine/country_bank.dart';
import '../engine/game_engine.dart';
import '../engine/normalize.dart';
import '../online/room_logic.dart';
import '../online/room_service.dart';
import '../online/voice_service.dart';
import '../audio/game_audio.dart';
import 'app_theme.dart';
import 'letters_display.dart';
import 'monkey_avatar.dart';

/// دخول الأونلاين: إنشاء غرفة خاصة أو انضمام بكود دعوة.
class OnlineEntryScreen extends StatefulWidget {
  const OnlineEntryScreen({
    super.key,
    required this.settings,
    required this.firebaseReady,
  });

  final GameSettings settings;
  final bool firebaseReady;

  @override
  State<OnlineEntryScreen> createState() => _OnlineEntryScreenState();
}

class _OnlineEntryScreenState extends State<OnlineEntryScreen> {
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  RoomService? _service;
  bool _busy = false;
  int? _turnSeconds;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  String get _name {
    final name = _nameController.text.trim();
    return name.isEmpty ? 'لاعب' : name;
  }

  Future<void> _run(
    Future<RoomData> Function(RoomService service) action,
  ) async {
    if (!widget.firebaseReady) {
      setState(
        () => _error =
            'الأونلاين مش متاح دلوقتي (Firebase ما اتهيأش). '
            'اتأكد من النت وحاول تاني، والمود المحلي شغال عادي.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _service ??= RoomService();
      final room = await action(_service!);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RoomScreen(
            service: _service!,
            code: room.code,
            myName: _name,
            settings: widget.settings,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is RoomException ? e.message : 'حصلت مشكلة: $e',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('العب أونلاين')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'غرف خاصة بكود دعوة: اعمل غرفة وابعت الكود لصحابك، '
                'أو ادخل بكود وصلك. البوتات تقدر تكمل العدد.',
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 20),
              const Text(
                'وقت الدور في الغرفة',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final seconds in turnSecondOptions)
                    ChoiceChip(
                      label: Text(
                        seconds == 60 ? 'دقيقة كاملة' : '$seconds ثانية',
                      ),
                      selected:
                          (_turnSeconds ?? widget.settings.turnSeconds) ==
                          seconds,
                      onSelected: (_) {
                        FeedbackFx(widget.settings).button();
                        setState(() => _turnSeconds = seconds);
                        widget.settings.setTurnSeconds(seconds);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'اسمك في اللعبة',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(
                        (s) => s.createRoom(
                          name: _name,
                          turnSeconds:
                              _turnSeconds ?? widget.settings.turnSeconds,
                        ),
                      ),
                icon: const Icon(Icons.add_circle),
                label: const Text('اعمل غرفة جديدة'),
              ),
              const SizedBox(height: 28),
              const Divider(),
              const SizedBox(height: 12),
              TextField(
                controller: _codeController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'كود الغرفة',
                  hintText: 'مثال: K7QX2M',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(
                        (s) =>
                            s.joinRoom(code: _codeController.text, name: _name),
                      ),
                icon: const Icon(Icons.login),
                label: const Text('ادخل الغرفة'),
              ),
              if (_busy) ...[
                const SizedBox(height: 20),
                const Center(child: CircularProgressIndicator()),
              ],
              if (_error != null) ...[
                const SizedBox(height: 20),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// شاشة الغرفة: لوبي ثم لعب ثم نتيجة، مع شات.
class RoomScreen extends StatefulWidget {
  const RoomScreen({
    super.key,
    required this.service,
    required this.code,
    required this.myName,
    required this.settings,
  });

  final RoomService service;
  final String code;
  final String myName;
  final GameSettings settings;

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  final CountryBank _bank = CountryBank(allCountries);
  final BotBrain _brain = BotBrain(random: Random());
  final TextEditingController _answerController = TextEditingController();
  final TextEditingController _chatController = TextEditingController();
  late final FeedbackFx _fx;

  Timer? _heartbeat;
  Timer? _ticker;
  RoomData? _room;
  int _botActingVersion = -1;
  int _timeoutTriedVersion = -1;
  int _announcedVersion = -1;
  ChatMessage? _replyTo;
  String? _error;
  late final VoiceRoom _voice;
  bool _voicePrompted = false;
  int _claimExpireTriedVersion = -1;
  Set<String> _knownUids = {};
  Set<String> _knownReady = {};
  bool _lobbySeen = false;
  bool _winAnnounced = false;
  String? _lastChatId;

  String get _uid => widget.service.uid;
  bool get _isHost => _room?.hostUid == _uid;

  @override
  void initState() {
    super.initState();
    _fx = FeedbackFx(widget.settings);
    _voice = VoiceRoom(service: widget.service, code: widget.code, myUid: _uid);
    _voice.state.addListener(() {
      final status = _voice.state.value.status;
      // الموسيقى تتوطى طول ما مكالمة الصوت شغالة.
      GameAudio.instance.setDucked(
        status == VoiceStatus.on || status == VoiceStatus.listenOnly,
      );
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _promptVoice());
    _heartbeat = Timer.periodic(const Duration(seconds: 5), (_) async {
      try {
        await widget.service.heartbeat(widget.code);
        await widget.service.claimHostIfStale(widget.code);
      } catch (_) {
        // انقطاع مؤقت؛ المحاولة الجاية بعد 5 ثواني.
      }
    });
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
      _maybeTimeout();
    });
  }

  @override
  void dispose() {
    GameAudio.instance.setDucked(false);
    _voice.dispose();
    _heartbeat?.cancel();
    _ticker?.cancel();
    _answerController.dispose();
    _chatController.dispose();
    super.dispose();
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
      if (mounted && _error != null) setState(() => _error = null);
    } on RoomException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'مشكلة اتصال، حاول تاني');
    }
  }

  void _onRoom(RoomData room) {
    _room = room;
    if (room.status == RoomStatus.lobby) {
      final uids = {for (final p in room.players) p.uid};
      final ready = {
        for (final p in room.players)
          if (p.ready) p.uid,
      };
      if (_lobbySeen) {
        if (uids.difference(_knownUids).any((u) => u != _uid)) _fx.join();
        if (ready.difference(_knownReady).any((u) => u != _uid)) {
          _fx.ready();
        }
      }
      _knownUids = uids;
      _knownReady = ready;
      _lobbySeen = true;
      _winAnnounced = false;
    }
    if (room.status == RoomStatus.finished && !_winAnnounced) {
      _winAnnounced = true;
      _fx.win();
    }
    _maybeBotMove(room);
    _maybeAnnounce(room);
    if (room.status == RoomStatus.finished) {
      _voice.stop();
    } else {
      _voice.syncPeers({
        for (final p in room.players)
          if (!p.isBot && !p.left) p.uid,
      });
    }
  }

  void _maybeAnnounce(RoomData room) {
    if (room.version == _announcedVersion) return;
    _announcedVersion = room.version;
    final event = room.engineJson?['lastEvent'] as Map?;
    if (event == null) return;
    final type = event['type'] as String?;
    final engine = room.engine(_bank);
    switch (type) {
      case 'letterAdded':
        _fx.letter(engine.letters.length);
      case 'challengeStarted':
        _fx.challenge();
      case 'countryClosed':
        _fx.closeCountry();
      case 'timeout':
        _fx.timeout();
      case 'challengeAnswered':
        _fx.challengeWin();
      case 'challengeFailed':
        _fx.challengeFail();
      case 'monkeyTrap':
        _fx.trap();
    }
    final targetId = (event['targetId'] as num?)?.toInt();
    if (targetId != null &&
        type != 'monkeyTrap' &&
        engine.players[targetId].isFullMonkey) {
      Future.delayed(const Duration(milliseconds: 450), _fx.fullMonkey);
    }
  }

  /// صاحب الغرفة بيحرّك البوتات (واللي خرجوا واتحولوا لبوتات).
  void _maybeBotMove(RoomData room) {
    if (!_isHost || room.status != RoomStatus.playing) return;
    if (room.trapClaim != null) return;
    if (_botActingVersion == room.version) return;
    final engine = room.engine(_bank);
    final actorIndex = engine.phase == GamePhase.challenge
        ? engine.challengedId!
        : engine.current.id;
    if (!room.players[actorIndex].playsAsBot) return;
    _botActingVersion = room.version;
    final version = room.version;
    Future.delayed(Duration(milliseconds: 1000 + Random().nextInt(1200)), () {
      if (!mounted || _room?.version != version) return;
      final fresh = _room!;
      final freshEngine = fresh.engine(_bank);
      final bot = freshEngine.players[actorIndex];
      if (freshEngine.phase == GamePhase.challenge) {
        final answer = _brain.answerChallenge(freshEngine, bot);
        _guard(
          () => widget.service.move(widget.code, AnswerMove(answer), version),
        );
      } else {
        switch (_brain.decide(freshEngine, bot)) {
          case BotLetter(:final letter):
            _guard(
              () =>
                  widget.service.move(widget.code, LetterMove(letter), version),
            );
          case BotChallenge():
            _guard(
              () => widget.service.move(
                widget.code,
                const ChallengeMove(),
                version,
              ),
            );
        }
      }
    });
  }

  /// أي عضو يقدر يعلن التايم أوت بعد انتهاء الوقت + هامش السماح،
  /// فانقطاع صاحب الدور ما يعلّقش الجيم.
  void _maybeTimeout() {
    final room = _room;
    if (room == null || room.status != RoomStatus.playing) return;
    if (room.trapClaim != null) {
      // مؤقت الدور واقف أثناء الشهادة؛ بعد المهلة أي عضو يفشل الادعاء.
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (nowMs > room.trapClaim!.expiresMs &&
          _claimExpireTriedVersion != room.version) {
        _claimExpireTriedVersion = room.version;
        _guard(() => widget.service.expireVoiceTrapClaim(widget.code));
      }
      return;
    }
    if (_timeoutTriedVersion == room.version) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now < room.deadlineMs + timeoutGraceMs) return;
    _timeoutTriedVersion = room.version;
    _guard(
      () => widget.service.move(widget.code, const TimeoutMove(), room.version),
    );
  }

  Future<void> _leave() async {
    await _voice.stop();
    await _guard(() => widget.service.leave(widget.code));
    if (mounted) Navigator.of(context).pop();
  }

  /// شرح عربي واضح قبل طلب إذن المايك من النظام.
  Future<void> _promptVoice() async {
    if (_voicePrompted || !mounted) return;
    _voicePrompted = true;
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('المايك مفتوح في الغرفة 🎙️'),
        content: const Text(
          'في الأونلاين الكلام صوتي: المايك هيبقى مفتوح طول الجيم '
          'عشان تسمعوا بعض والقرد الكامل يستفزكم بصوته. '
          'تقدر تكتم المايك في أي وقت، ولو رفضت هتسمع بس '
          'واللعب هيكمل عادي.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('العب من غير صوت'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('افتح المايك'),
          ),
        ],
      ),
    );
    if (open == true) await _voice.start();
  }

  /// القرد الكامل يدّعي إن لاعب نشط رد عليه بالمايك.
  Future<void> _claimTrap(RoomData room, GameEngine engine) async {
    final targets = [
      for (var i = 0; i < room.players.length; i++)
        if (!room.players[i].isBot &&
            !room.players[i].left &&
            engine.players[i].isActive)
          room.players[i],
    ];
    if (targets.isEmpty) return;
    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('وقعته! مين رد عليك؟ 🐒'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'اختار اللي رد عليك، وكل اللي في الغرفة لازم يشهدوا '
              'عشان الوقعة تتحسب وترجع مكانك.',
            ),
            const SizedBox(height: 12),
            for (final target in targets)
              ListTile(
                leading: const Icon(Icons.record_voice_over),
                title: Text(target.name),
                onTap: () => Navigator.pop(context, target.uid),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
        ],
      ),
    );
    if (chosen != null) {
      await _guard(
        () => widget.service.startVoiceTrapClaim(widget.code, chosen),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<RoomData?>(
      stream: widget.service.watchRoom(widget.code),
      builder: (context, snapshot) {
        final room = snapshot.data;
        if (room != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _onRoom(room);
          });
        }
        return Scaffold(
          appBar: AppBar(
            title: Text('غرفة ${widget.code}'),
            actions: [
              IconButton(
                icon: const Icon(Icons.copy),
                tooltip: 'انسخ الكود',
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: widget.code));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('الكود اتنسخ، ابعته لصحابك'),
                      ),
                    );
                  }
                },
              ),
              IconButton(
                icon: const Icon(Icons.exit_to_app),
                tooltip: 'اخرج من الغرفة',
                onPressed: _leave,
              ),
            ],
          ),
          body: room == null
              ? const Center(child: CircularProgressIndicator())
              : SafeArea(
                  child: Column(
                    children: [
                      if (_error != null)
                        MaterialBanner(
                          content: Text(_error!),
                          actions: [
                            TextButton(
                              onPressed: () => setState(() => _error = null),
                              child: const Text('تمام'),
                            ),
                          ],
                        ),
                      Expanded(
                        child: switch (room.status) {
                          RoomStatus.lobby => _lobbyView(room),
                          RoomStatus.playing => _gameView(room),
                          RoomStatus.finished => _finishedView(room),
                        },
                      ),
                      if (room.trapClaim != null) _claimBanner(room),
                      _voiceBar(room),
                      _chatBar(room, compact: room.trapClaim != null),
                    ],
                  ),
                ),
        );
      },
    );
  }

  // ---------- اللوبي ----------
  Widget _lobbyView(RoomData room) {
    final me = room.playerByUid(_uid);
    final meReady = me?.ready ?? false;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'كود الدعوة: ${room.code}',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.tealDark,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                const Text(
                  'ابعت الكود لصحابك عشان يدخلوا. لازم 3 لاعبين على الأقل، '
                  'والبوتات تقدر تكمل العدد لحد 8.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                for (final p in room.players)
                  Card(
                    child: ListTile(
                      leading: MonkeyAvatar(quarters: 0, size: 40),
                      title: Text(
                        '${p.name}${p.uid == _uid ? ' (انت)' : ''}'
                        '${p.uid == room.hostUid ? ' 👑' : ''}',
                      ),
                      subtitle: Text(
                        p.isBot
                            ? 'بوت ${p.difficulty.label}'
                            : (p.ready ? 'جاهز ✅' : 'لسه مش جاهز'),
                      ),
                      trailing: _isHost && p.uid != _uid
                          ? IconButton(
                              icon: const Icon(Icons.person_remove),
                              tooltip: p.isBot ? 'شيل البوت' : 'اطرد',
                              onPressed: () => _guard(
                                () => widget.service.kick(widget.code, p.uid),
                              ),
                            )
                          : null,
                    ),
                  ),
                if (_isHost) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final d in BotDifficulty.values)
                        OutlinedButton.icon(
                          onPressed: room.players.length >= 8
                              ? null
                              : () => _guard(
                                  () => widget.service.addBot(widget.code, d),
                                ),
                          icon: const Icon(Icons.smart_toy),
                          label: Text('ضيف بوت ${d.label}'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        // زرار البدء/الجاهزية ثابت تحت دايمًا، مش تحت التمرير.
        if (_isHost || me != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            decoration: BoxDecoration(
              color: AppColors.cream,
              border: Border(
                top: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
              ),
            ),
            child: _isHost
                ? FilledButton.icon(
                    onPressed: room.players.length < 3
                        ? null
                        : () => _guard(
                            () => widget.service.startGame(widget.code),
                          ),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('ابدأ الجيم'),
                  )
                : FilledButton.icon(
                    onPressed: () => _guard(
                      () => widget.service.setReady(widget.code, !meReady),
                    ),
                    icon: Icon(
                      meReady ? Icons.check_circle : Icons.hourglass_empty,
                    ),
                    label: Text(meReady ? 'أنا جاهز' : 'دوس لما تجهز'),
                  ),
          ),
      ],
    );
  }

  // ---------- اللعب ----------
  Widget _gameView(RoomData room) {
    final engine = room.engine(_bank);
    final myIndex = room.indexOfUid(_uid);
    final inChallenge = engine.phase == GamePhase.challenge;
    final myTurn = !inChallenge && engine.current.id == myIndex;
    final iAmChallenged = inChallenge && engine.challengedId == myIndex;
    final now = DateTime.now().millisecondsSinceEpoch;
    final remainingMs = room.trapClaim != null
        ? room.trapClaim!.remainingMs
        : (room.deadlineMs - now).clamp(0, 1 << 31);
    final totalMs =
        (inChallenge ? engine.challengeSeconds : engine.turnSeconds) * 1000;

    return Column(
      children: [
        _playersStrip(room, engine),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              const Icon(Icons.timer, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: LinearProgressIndicator(
                  value: (remainingMs / totalMs).clamp(0.0, 1.0),
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(8),
                  color: remainingMs <= 3000 ? Colors.red : AppColors.teal,
                  backgroundColor: AppColors.teal.withValues(alpha: 0.15),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(remainingMs / 1000).ceil()} ث',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                const SizedBox(height: 8),
                Text(
                  inChallenge
                      ? '${engine.players[engine.challengerId!].name} شك في '
                            '${engine.players[engine.challengedId!].name}!'
                      : myTurn
                      ? 'الدور عليك!'
                      : 'الدور على ${engine.current.name}',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                _lettersDisplay(engine.letters),
                const SizedBox(height: 8),
                _lastEventText(room, engine),
                if (myIndex >= 0 &&
                    engine.players[myIndex].isFullMonkey &&
                    !inChallenge &&
                    room.trapClaim == null) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => _claimTrap(room, engine),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.deepOrange.shade700,
                    ),
                    icon: const Icon(Icons.record_voice_over),
                    label: const Text('وقعته! رد عليا 🐒'),
                  ),
                ],
                if (inChallenge) ...[
                  const SizedBox(height: 16),
                  _challengePanel(room, engine, iAmChallenged),
                ],
              ],
            ),
          ),
        ),
        if (engine.fullMonkeys.isNotEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Text(
              '🐒 القرد الكامل بيتكلم... لو رديت عليه هيوقعك ويرجع مكانك!',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54, fontSize: 13),
            ),
          ),
        // أثناء شهادة الوقعة اللعب واقف، فالكيبورد يختفي
        // عشان سؤال الشهادة وزراريه يبانوا بالكامل.
        if (!inChallenge && room.trapClaim == null)
          _keyboard(room, engine, myTurn),
      ],
    );
  }

  Widget _lastEventText(RoomData room, GameEngine engine) {
    final event = room.engineJson?['lastEvent'] as Map?;
    if (event == null) return const SizedBox.shrink();
    String nameOf(Object? id) =>
        id == null ? '' : engine.players[(id as num).toInt()].name;
    final text = switch (event['type']) {
      'countryClosed' =>
        '🎯 ${nameOf(event['actorId'])} قفّل «${event['country']}» '
            'و${nameOf(event['targetId'])} لبس ربع!',
      'timeout' => '⏰ وقت ${nameOf(event['actorId'])} خلص ولبس ربع!',
      'challengeAnswered' =>
        '😏 الشك كان غلط، الدولة كانت «${event['country']}» '
            'و${nameOf(event['targetId'])} لبس ربع!',
      'challengeFailed' =>
        '🕵️ الشك في محله، ${nameOf(event['targetId'])} لبس ربع!',
      'monkeyTrap' =>
        '🐒 ${nameOf(event['targetId'])} رد على القرد ${nameOf(event['actorId'])} '
            'فوقع ورجع القرد مكانه!',
      _ => '',
    };
    if (text.isEmpty) return const SizedBox.shrink();
    return Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(fontWeight: FontWeight.bold),
    );
  }

  Widget _playersStrip(RoomData room, GameEngine engine) {
    return SizedBox(
      height: 116,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: engine.players.length,
        itemBuilder: (context, i) {
          final p = engine.players[i];
          final rp = room.players[i];
          final isCurrent =
              engine.phase == GamePhase.playing && engine.current.id == p.id;
          return Container(
            width: 84,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: isCurrent
                  ? AppColors.orange.withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isCurrent ? AppColors.orange : Colors.transparent,
                width: 2,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Opacity(
                  opacity: p.isFullMonkey ? 0.55 : 1,
                  child: MonkeyAvatar(
                    quarters: p.quarters,
                    size: 44,
                    isCurrent: isCurrent,
                  ),
                ),
                Text(
                  '${_voice.state.value.speakingUids.contains(rp.uid) ? '🎙️ ' : ''}'
                  '${p.name}${rp.left ? ' 🚪' : ''}${p.isFullMonkey ? ' 🐒' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                QuarterDots(quarters: p.quarters),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _lettersDisplay(String letters) => LettersDisplay(letters: letters);

  Widget _challengePanel(RoomData room, GameEngine engine, bool iAmChallenged) {
    final challenged = engine.players[engine.challengedId!];
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              'يا ${challenged.name}، قول دولة بتبدأ بـ«${engine.letters}» '
              'في ${engine.challengeSeconds} ثانية!',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            if (!iAmChallenged)
              const Text('مستنيين الرد... 🤔')
            else ...[
              TextField(
                controller: _answerController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (v) => _submitAnswer(room, v),
                decoration: const InputDecoration(
                  labelText: 'اسم الدولة',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () =>
                          _submitAnswer(room, _answerController.text),
                      child: const Text('دي الدولة'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _submitAnswer(room, null),
                      child: const Text('مش عارف'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _submitAnswer(RoomData room, String? answer) {
    _answerController.clear();
    _guard(
      () => widget.service.move(widget.code, AnswerMove(answer), room.version),
    );
  }

  Widget _keyboard(RoomData room, GameEngine engine, bool myTurn) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.tealDark.withValues(alpha: 0.06),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: keyboardLetters.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.15,
            ),
            itemBuilder: (context, i) {
              final letter = keyboardLetters[i];
              return FilledButton(
                onPressed: myTurn
                    ? () => _guard(
                        () => widget.service.move(
                          widget.code,
                          LetterMove(letter),
                          room.version,
                        ),
                      )
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.tealDark,
                  padding: EdgeInsets.zero,
                  textStyle: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                child: Text(letter),
              );
            },
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: myTurn && engine.canChallenge
                  ? () => _guard(
                      () => widget.service.move(
                        widget.code,
                        const ChallengeMove(),
                        room.version,
                      ),
                    )
                  : null,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade700,
              ),
              icon: const Icon(Icons.search),
              label: const Text('أشك!'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _finishedView(RoomData room) {
    final engine = room.engine(_bank);
    final standings = [...engine.players]
      ..sort((a, b) => a.quarters.compareTo(b.quarters));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '🏆',
            style: TextStyle(fontSize: 72),
            textAlign: TextAlign.center,
          ),
          Text(
            engine.winner == null
                ? 'خلص الجيم'
                : 'الفائز: ${engine.winner!.name}',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: AppColors.tealDark,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          for (final p in standings)
            Card(
              child: ListTile(
                leading: MonkeyAvatar(quarters: p.quarters, size: 44),
                title: Text(p.name),
                subtitle: Text(
                  p.isFullMonkey ? 'قرد كامل' : '${p.quarters} ربع',
                ),
                trailing: QuarterDots(quarters: p.quarters),
              ),
            ),
          const SizedBox(height: 20),
          if (_isHost)
            FilledButton.icon(
              onPressed: () =>
                  _guard(() => widget.service.backToLobby(widget.code)),
              icon: const Icon(Icons.replay),
              label: const Text('جيم تاني بنفس الشلة'),
            )
          else
            const Text(
              'صاحب الغرفة يقدر يبدأ جيم تاني.',
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
  }

  // ---------- الصوت والشهادة ----------
  Widget _voiceBar(RoomData room) {
    final voice = _voice.state.value;
    final humans = room.players.where((p) => !p.isBot && !p.left).length;
    final speakingNames = [
      for (final p in room.players)
        if (voice.speakingUids.contains(p.uid)) p.name,
    ];
    final (icon, label, action) = switch (voice.status) {
      VoiceStatus.off => (
        Icons.mic_off,
        'الصوت مقفول — دوس تفتح المايك',
        () => _voice.start(),
      ),
      VoiceStatus.starting => (Icons.mic, 'بيجهز الصوت...', null),
      VoiceStatus.on => (
        voice.muted ? Icons.mic_off : Icons.mic,
        voice.muted
            ? 'المايك مكتوم — دوس تتكلم'
            : 'المايك مفتوح (${voice.connectedUids.length}/${humans - 1} متصل)',
        () => _voice.toggleMute(),
      ),
      VoiceStatus.listenOnly => (
        Icons.hearing,
        'بتسمع بس (إذن المايك مرفوض) — دوس تحاول تاني',
        () => _voice.start(),
      ),
      VoiceStatus.failed => (
        Icons.mic_off,
        'الصوت مش شغال عندك، اللعب مكمل — دوس تحاول تاني',
        () => _voice.start(),
      ),
    };
    return Container(
      color: AppColors.tealDark.withValues(alpha: 0.08),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          IconButton.filledTonal(
            onPressed: action,
            icon: Icon(icon),
            tooltip: label,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              speakingNames.isEmpty
                  ? label
                  : '🎙️ بيتكلم دلوقتي: ${speakingNames.join('، ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _claimBanner(RoomData room) {
    final claim = room.trapClaim!;
    final monkeyName = room.playerByUid(claim.monkeyUid)?.name ?? 'القرد';
    final replierName = room.playerByUid(claim.replierUid)?.name ?? 'لاعب';
    final iAmWitness = claim.witnessUids.contains(_uid);
    final iVoted = claim.votes.containsKey(_uid);
    final now = DateTime.now().millisecondsSinceEpoch;
    final secondsLeft = ((claim.expiresMs - now) / 1000).ceil().clamp(0, 99);
    return MaterialBanner(
      backgroundColor: Colors.orange.shade100,
      leading: const Icon(Icons.gavel),
      content: Text(
        '🐒 $monkeyName بيقول إن $replierName رد عليه بالمايك! '
        'الشهود: ${claim.votes.length}/${claim.witnessUids.length} '
        'شهدوا ($secondsLeft ث). مؤقت الدور واقف.',
      ),
      actions: [
        if (iAmWitness && !iVoted) ...[
          TextButton(
            onPressed: () =>
                _guard(() => widget.service.voteVoiceTrap(widget.code, false)),
            child: const Text('لا، ما ردش'),
          ),
          FilledButton(
            onPressed: () =>
                _guard(() => widget.service.voteVoiceTrap(widget.code, true)),
            child: const Text('أشهد: أيوه رد'),
          ),
        ] else
          Text(
            _uid == claim.replierUid
                ? 'مستني شهادة الكل عليك 👀'
                : _uid == claim.monkeyUid
                ? 'مستني الشهود يحسموا...'
                : 'شهدت خلاص ✅',
          ),
      ],
    );
  }

  // ---------- الشات ----------
  Widget _chatBar(RoomData room, {bool compact = false}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        border: const Border(top: BorderSide(color: Colors.black12)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            // أثناء الشهادة الشات يتصغر عشان البانر يبان كله.
            height: compact ? 56 : 110,
            child: StreamBuilder<List<ChatMessage>>(
              stream: widget.service.watchChat(widget.code),
              builder: (context, snapshot) {
                final messages = snapshot.data ?? const <ChatMessage>[];
                if (messages.isNotEmpty && messages.last.id != _lastChatId) {
                  final isFirst = _lastChatId == null;
                  _lastChatId = messages.last.id;
                  if (!isFirst && messages.last.uid != _uid) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _fx.chat(),
                    );
                  }
                }
                if (messages.isEmpty) {
                  return const Center(
                    child: Text(
                      'الشات فاضي... القرد الكامل هيتكلم هنا 🐒',
                      style: TextStyle(color: Colors.black54),
                    ),
                  );
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  itemCount: messages.length,
                  itemBuilder: (context, i) {
                    final message = messages[messages.length - 1 - i];
                    final mine = message.uid == _uid;
                    return InkWell(
                      onTap: mine
                          ? null
                          : () => setState(() => _replyTo = message),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: RichText(
                          text: TextSpan(
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 14,
                            ),
                            children: [
                              TextSpan(
                                text: '${message.name}: ',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.tealDark,
                                ),
                              ),
                              if (message.replyToName != null)
                                TextSpan(
                                  text: '↩ ${message.replyToName} ',
                                  style: const TextStyle(color: Colors.black54),
                                ),
                              TextSpan(text: message.text),
                              if (message.trap)
                                const TextSpan(
                                  text: ' 🐒 وقع ورجع القرد!',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (_replyTo != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'بترد على ${_replyTo!.name}: «${_replyTo!.text}»',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _replyTo = null),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _chatController,
                    decoration: const InputDecoration(
                      hintText: 'اكتب رسالة... (دوس على رسالة عشان ترد عليها)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _sendChat(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sendChat,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _sendChat() {
    final text = _chatController.text.trim();
    if (text.isEmpty) return;
    final replyTo = _replyTo;
    _chatController.clear();
    setState(() => _replyTo = null);
    _guard(
      () => widget.service.sendChat(
        widget.code,
        name: widget.myName,
        text: text,
        replyTo: replyTo,
      ),
    );
  }
}
