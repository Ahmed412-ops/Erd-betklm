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
import 'trap_coin.dart';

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
                spacing: 9,
                runSpacing: 9,
                children: [
                  for (final seconds in turnSecondOptions)
                    DesignChip(
                      label: seconds == 60 ? 'دقيقة' : '${arNum(seconds)} ث',
                      selected:
                          (_turnSeconds ?? widget.settings.turnSeconds) ==
                          seconds,
                      onTap: () {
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
                decoration: const InputDecoration(labelText: 'اسمك في اللعبة'),
              ),
              const SizedBox(height: 18),
              ChunkyButton(
                label: 'اعمل غرفة جديدة',
                icon: Icons.add_circle,
                fontSize: 21,
                onPressed: _busy
                    ? null
                    : () => _run(
                        (s) => s.createRoom(
                          name: _name,
                          turnSeconds:
                              _turnSeconds ?? widget.settings.turnSeconds,
                        ),
                      ),
              ),
              const SizedBox(height: 28),
              const Divider(),
              const SizedBox(height: 12),
              TextField(
                controller: _codeController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'كود الغرفة (٦ حروف)',
                  hintText: 'مثال: K7QX2M',
                ),
              ),
              const SizedBox(height: 18),
              ChunkyButton(
                label: 'ادخل الغرفة',
                icon: Icons.login,
                background: AppColors.mustard,
                foreground: AppColors.ink,
                fontSize: 21,
                onPressed: _busy
                    ? null
                    : () => _run(
                        (s) =>
                            s.joinRoom(code: _codeController.text, name: _name),
                      ),
              ),
              if (_busy) ...[
                const SizedBox(height: 20),
                const Center(child: CircularProgressIndicator()),
              ],
              if (_error != null) ...[
                const SizedBox(height: 20),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.coralDark,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// شاشة الغرفة: لوبي ثم لعب ثم نتيجة. الكلام صوتي بالمايك بس،
/// مفيش شات كتابة (قرار أحمد 2026-12-19).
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
  late final FeedbackFx _fx;

  Timer? _heartbeat;
  Timer? _ticker;
  RoomData? _room;
  int _botActingVersion = -1;
  int _timeoutTriedVersion = -1;
  int _announcedVersion = -1;
  String? _error;
  late final VoiceRoom _voice;
  bool _voicePrompted = false;
  int _claimExpireTriedVersion = -1;
  String? _claimPhaseKey;
  Set<String> _knownUids = {};
  Set<String> _knownReady = {};
  bool _lobbySeen = false;
  bool _winAnnounced = false;

  String get _uid => widget.service.uid;
  bool get _isHost => _room?.hostUid == _uid;

  @override
  void initState() {
    super.initState();
    _fx = FeedbackFx(widget.settings);
    // أونلاين من غير موسيقى خالص من دخول الغرفة (قرار أحمد
    // 2026-12-23): المايك مفتوح والكلام هو الأساس.
    GameAudio.instance.setInOnlineRoom(true);
    _voice = VoiceRoom(service: widget.service, code: widget.code, myUid: _uid);
    _voice.state.addListener(() {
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
    // الخروج من الغرفة يرجّع الموسيقى المحلية لو مفتوحة في الإعدادات.
    GameAudio.instance.setInOnlineRoom(false);
    _voice.dispose();
    _heartbeat?.cancel();
    _ticker?.cancel();
    _answerController.dispose();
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
    _maybeClaimFx(room);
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

  /// صوت/اهتزاز لحظات الادعاء الجديدة: تعادل، رمية عملة،
  /// ونتيجة التصويت. نجاح الوقعة صوته بييجي مع حدث المحرك.
  void _maybeClaimFx(RoomData room) {
    final claim = room.trapClaim;
    final key = claim == null ? null : '${claim.createdMs}-${claim.phase.name}';
    if (key == _claimPhaseKey) return;
    _claimPhaseKey = key;
    if (claim == null) return;
    switch (claim.phase) {
      case TrapClaimPhase.voting:
        break;
      case TrapClaimPhase.result:
        if (claim.outcome ?? false) {
          _fx.ready();
        } else {
          _fx.challengeFail();
        }
      case TrapClaimPhase.coinFlip:
        _fx.coinFlip();
        // صوت النتيجة مع وقوع العملة واستقرارها، مش مع تطبيقها.
        final settleMs =
            claim.phaseExpiresMs -
            trapCoinFlipMs +
            trapCoinSpinMs -
            DateTime.now().millisecondsSinceEpoch;
        Future.delayed(Duration(milliseconds: settleMs.clamp(0, 10000)), () {
          if (!mounted) return;
          if (claim.coinOutcome ?? false) {
            // العملة جابت قرد: ضحكة قرد صغيرة مع الاستقرار.
            _fx.monkeyLaugh();
          } else {
            _fx.challengeFail();
          }
        });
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
      // مؤقت الدور واقف أثناء التصويت والعرض والعملة؛ بعد مهلة
      // المرحلة الحالية أي عضو يقدّم الادعاء للخطوة اللي بعدها.
      final claim = room.trapClaim!;
      final deadlineMs = claim.phase == TrapClaimPhase.voting
          ? claim.expiresMs
          : claim.phaseExpiresMs;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (nowMs > deadlineMs && _claimExpireTriedVersion != room.version) {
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
              'اختار اللي رد عليك، وباقي اللي في الغرفة هيصوّتوا: '
              'الأغلبية تحسم، ولو تعادلت الأصوات العملة تحسمها: '
              'قرد يعني ترجع تلعب، وموزة يعني ما ترجعش.',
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
        return Stack(
          children: [
            Scaffold(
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
                                  onPressed: () =>
                                      setState(() => _error = null),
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
                          if (room.trapClaim != null &&
                              room.trapClaim!.phase != TrapClaimPhase.coinFlip)
                            _claimBanner(room),
                          _voiceBar(room),
                        ],
                      ),
                    ),
            ),
            // عملة التعادل على الشاشة كاملة والبورد مضلّم وراها.
            if (room?.trapClaim?.phase == TrapClaimPhase.coinFlip)
              TrapCoinOverlay(
                key: ValueKey('coin-${room!.trapClaim!.createdMs}'),
                resultMonkey: room.trapClaim!.coinResultMonkey ?? true,
                yesCount: room.trapClaim!.yesCount,
                noCount: room.trapClaim!.noCount,
                phaseExpiresMs: room.trapClaim!.phaseExpiresMs,
                totalMs: trapCoinFlipMs,
              ),
          ],
        );
      },
    );
  }

  // ---------- اللوبي ----------
  Widget _lobbyView(RoomData room) {
    final me = room.playerByUid(_uid);
    final meReady = me?.ready ?? false;
    final readyCount = room.players.where((p) => p.ready || p.isBot).length;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // كارت غامق فيه كود الغرفة الحقيقي ٦ حروف مع نسخ.
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                  decoration: BoxDecoration(
                    color: AppColors.ink,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: AppColors.ink, width: 3),
                    boxShadow: const [
                      BoxShadow(color: AppColors.mustard, offset: Offset(0, 6)),
                    ],
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'كود الغرفة',
                        style: TextStyle(
                          color: AppColors.mustard,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          room.code,
                          style: const TextStyle(
                            color: AppColors.cream,
                            fontSize: 46,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 6,
                            height: 1.1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ChunkyButton(
                        label: 'انسخ الكود وابعته لصحابك',
                        icon: Icons.copy,
                        background: AppColors.mustard,
                        foreground: AppColors.ink,
                        fontSize: 17,
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: room.code),
                          );
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('الكود اتنسخ، ابعته لصحابك'),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'لازم ٣ لاعبين على الأقل، والبوتات تقدر تكمل العدد لحد ٨.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.inkSoft,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < room.players.length; i++)
                  _lobbyRow(room, room.players[i], i),
                if (room.players.length < 8)
                  DashedBox(
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.hourglass_empty, color: AppColors.inkSoft),
                          SizedBox(width: 8),
                          Text(
                            'مكان فاضي — مستنيين لاعب...',
                            style: TextStyle(
                              color: AppColors.inkSoft,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_isHost) ...[
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 9,
                    runSpacing: 9,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final d in BotDifficulty.values)
                        DesignChip(
                          label: 'ضيف بوت ${d.label}',
                          icon: Icons.smart_toy,
                          onTap: room.players.length >= 8
                              ? null
                              : () => _guard(
                                  () => widget.service.addBot(widget.code, d),
                                ),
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
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
            child: _isHost
                ? ChunkyButton(
                    label:
                        'ابدأ الجيم (${arNum(readyCount)} من ${arNum(room.players.length)} جاهزين)',
                    icon: Icons.play_arrow,
                    fontSize: 20,
                    onPressed: room.players.length < 3
                        ? null
                        : () => _guard(
                            () => widget.service.startGame(widget.code),
                          ),
                  )
                : ChunkyButton(
                    label: meReady ? 'أنا جاهز ✅' : 'دوس لما تجهز',
                    icon: meReady ? Icons.check_circle : Icons.hourglass_empty,
                    background: meReady ? AppColors.mint : AppColors.creamCard,
                    foreground: AppColors.ink,
                    fontSize: 20,
                    onPressed: () => _guard(
                      () => widget.service.setReady(widget.code, !meReady),
                    ),
                  ),
          ),
      ],
    );
  }

  Widget _lobbyRow(RoomData room, RoomPlayer p, int index) {
    final isHost = p.uid == room.hostUid;
    final status = p.isBot
        ? 'بوت ${p.difficulty.label}'
        : (p.ready ? 'جاهز ✅' : 'بيستنى...');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.creamCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.ink, width: 2.5),
        boxShadow: const [
          BoxShadow(color: AppColors.ink, offset: Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          PlayerAvatar(
            name: p.name,
            colorIndex: index,
            size: 52,
            badge: isHost ? 'مضيف' : (p.uid == _uid ? 'أنت' : null),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  status,
                  style: const TextStyle(
                    color: AppColors.inkSoft,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          if (_isHost && p.uid != _uid)
            IconButton(
              icon: const Icon(Icons.close, color: AppColors.coralDark),
              tooltip: p.isBot ? 'شيل البوت' : 'اطرد',
              onPressed: () =>
                  _guard(() => widget.service.kick(widget.code, p.uid)),
            ),
        ],
      ),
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
              SizedBox(
                width: 58,
                height: 58,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 58,
                      height: 58,
                      child: CircularProgressIndicator(
                        value: (remainingMs / totalMs).clamp(0.0, 1.0),
                        strokeWidth: 8,
                        color: remainingMs <= 3000
                            ? AppColors.coral
                            : AppColors.mustardDark,
                        backgroundColor: AppColors.ink.withValues(alpha: 0.12),
                      ),
                    ),
                    Text(
                      arNum((remainingMs / 1000).ceil()),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: inChallenge ? AppColors.coral : AppColors.mustard,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.ink, width: 2.5),
                    boxShadow: const [
                      BoxShadow(color: AppColors.ink, offset: Offset(0, 4)),
                    ],
                  ),
                  child: Text(
                    inChallenge
                        ? 'حد قال أشك! ${engine.players[engine.challengerId!].name} شك في ${engine.players[engine.challengedId!].name}'
                        : myTurn
                        ? 'الدور عليك!'
                        : 'الدور على ${engine.current.name}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: inChallenge ? Colors.white : AppColors.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // حروف الكلمة ثابتة فوق الكيبورد على طول، بره أي تمرير،
        // فما تتغطاش ولا تتقص في أي حالة (دوري/دور غيري/تحدي/شهادة).
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: inChallenge ? Colors.white : AppColors.creamCard,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: AppColors.ink, width: 2.5),
            boxShadow: const [
              BoxShadow(color: AppColors.ink, offset: Offset(0, 4)),
            ],
          ),
          child: _lettersDisplay(engine.letters),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _lastEventText(room, engine),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                if (myIndex >= 0 &&
                    engine.players[myIndex].isFullMonkey &&
                    !inChallenge &&
                    room.trapClaim == null) ...[
                  const SizedBox(height: 12),
                  ChunkyButton(
                    label: 'وقعته! رد عليا 🐒',
                    icon: Icons.record_voice_over,
                    background: AppColors.coral,
                    foreground: Colors.white,
                    onPressed: () => _claimTrap(room, engine),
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
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        // أثناء تصويت الوقعة اللعب واقف، فالكيبورد يختفي
        // عشان سؤال التصويت وزراريه يبانوا بالكامل.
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
      height: 126,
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
            width: 86,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: isCurrent
                  ? AppColors.mustard.withValues(alpha: 0.35)
                  : AppColors.creamCard,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isCurrent ? AppColors.mustardDark : AppColors.ink,
                width: isCurrent ? 3.5 : 2,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PlayerAvatar(
                  name: p.name,
                  colorIndex: i,
                  size: 46,
                  isFullMonkey: p.isFullMonkey,
                  highlight: isCurrent,
                  badge: rp.isBot ? 'بوت' : null,
                ),
                const SizedBox(height: 5),
                Text(
                  '${_voice.state.value.speakingUids.contains(rp.uid) ? '🎙️ ' : ''}'
                  '${p.name}${rp.left ? ' 🚪' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                QuarterDots(quarters: p.quarters),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _lettersDisplay(String letters) =>
      LettersDisplay(letters: letters, big: true);

  Widget _challengePanel(RoomData room, GameEngine engine, bool iAmChallenged) {
    final challenged = engine.players[engine.challengedId!];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.coral,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.ink, width: 3),
        boxShadow: const [
          BoxShadow(color: AppColors.ink, offset: Offset(0, 5)),
        ],
      ),
      child: Column(
        children: [
          const Text(
            'حد قال أشك!',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'يا ${challenged.name}، قول دولة بتبدأ بـ«${engine.letters}» '
            'في ${arNum(engine.challengeSeconds)} ثانية!',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          if (!iAmChallenged)
            const Text(
              'مستنيين الرد... 🤔',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            )
          else ...[
            TextField(
              controller: _answerController,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (v) => _submitAnswer(room, v),
              decoration: const InputDecoration(labelText: 'اسم الدولة'),
            ),
            const SizedBox(height: 14),
            ChunkyButton(
              label: 'دي الدولة',
              onPressed: () => _submitAnswer(room, _answerController.text),
            ),
            const SizedBox(height: 12),
            ChunkyButton(
              label: 'مش عارف',
              background: AppColors.creamCard,
              foreground: AppColors.ink,
              onPressed: () => _submitAnswer(room, null),
            ),
          ],
        ],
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
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      decoration: const BoxDecoration(
        color: Color(0xFFFBEBC8),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: AppColors.ink, width: 2.5)),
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
              mainAxisSpacing: 7,
              crossAxisSpacing: 7,
              childAspectRatio: 1.12,
            ),
            itemBuilder: (context, i) {
              final letter = keyboardLetters[i];
              return Material(
                color: myTurn
                    ? AppColors.creamCard
                    : AppColors.creamCard.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: myTurn
                      ? () => _guard(
                          () => widget.service.move(
                            widget.code,
                            LetterMove(letter),
                            room.version,
                          ),
                        )
                      : null,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.creamCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.ink, width: 2.2),
                      boxShadow: const [
                        BoxShadow(color: AppColors.ink, offset: Offset(0, 3)),
                      ],
                    ),
                    child: Text(
                      letter,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        color: AppColors.ink,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ChunkyButton(
              label: 'أشك!',
              icon: Icons.search,
              background: AppColors.coral,
              foreground: Colors.white,
              fontSize: 22,
              onPressed: myTurn && engine.canChallenge
                  ? () => _guard(
                      () => widget.service.move(
                        widget.code,
                        const ChallengeMove(),
                        room.version,
                      ),
                    )
                  : null,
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
    return Container(
      color: AppColors.mustard,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '🎉 🍌 🎊 🍌 🎉',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 30),
            ),
            const SizedBox(height: 10),
            const Text(
              '👑',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 64),
            ),
            Text(
              engine.winner == null ? 'خلص الجيم' : engine.winner!.name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.w900,
                color: AppColors.ink,
                height: 1.15,
              ),
            ),
            const Text(
              'كسب الجيم والباقيين بقوا قرود كاملة 🐒',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.creamCard,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.ink, width: 2.5),
                boxShadow: const [
                  BoxShadow(color: AppColors.ink, offset: Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  Text(
                    arNum(engine.usedCountries.length),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Text(
                    'دول اتلعبت',
                    style: TextStyle(
                      color: AppColors.inkSoft,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            for (var i = 0; i < standings.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.creamCard,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.ink, width: 2.5),
                ),
                child: Row(
                  children: [
                    Text(
                      arNum(i + 1),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 12),
                    PlayerAvatar(
                      name: standings[i].name,
                      colorIndex: standings[i].id,
                      size: 46,
                      isFullMonkey: standings[i].isFullMonkey,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        standings[i].name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Text(
                      standings[i].isFullMonkey
                          ? 'قرد كامل'
                          : '${arNum(standings[i].quarters)} ربع',
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 10),
                    QuarterDots(quarters: standings[i].quarters),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            if (_isHost)
              ChunkyButton(
                label: 'جيم تاني بنفس الشلة',
                icon: Icons.replay,
                fontSize: 21,
                onPressed: () =>
                    _guard(() => widget.service.backToLobby(widget.code)),
              )
            else
              const Text(
                'صاحب الغرفة يقدر يبدأ جيم تاني.',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            const SizedBox(height: 14),
            ChunkyButton(
              label: 'الرئيسية',
              background: AppColors.creamCard,
              foreground: AppColors.ink,
              onPressed: _leave,
            ),
          ],
        ),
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
            : 'المايك مفتوح (${arNum(voice.connectedUids.length)}/${arNum(humans - 1)} متصل)',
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
      decoration: const BoxDecoration(
        color: Color(0xFFFBEBC8),
        border: Border(top: BorderSide(color: AppColors.ink, width: 2)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          IconButton(
            onPressed: action,
            icon: Icon(icon, color: AppColors.ink),
            tooltip: label,
            style: IconButton.styleFrom(
              backgroundColor: voice.status == VoiceStatus.on && !voice.muted
                  ? AppColors.mint
                  : AppColors.creamCard,
              side: const BorderSide(color: AppColors.ink, width: 2.2),
            ),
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

  // ---------- بانر ادعاء الوقعة: تصويت ثم نتيجة/عملة ----------
  Widget _claimBanner(RoomData room) {
    final claim = room.trapClaim!;
    final monkeyName = room.playerByUid(claim.monkeyUid)?.name ?? 'القرد';
    final replierName = room.playerByUid(claim.replierUid)?.name ?? 'لاعب';
    final now = DateTime.now().millisecondsSinceEpoch;
    final counts =
        'نعم: ${arNum(claim.yesCount)} — لا: ${arNum(claim.noCount)}';

    final (String text, List<Widget> actions) = switch (claim.phase) {
      TrapClaimPhase.voting => _votingBanner(
        claim,
        monkeyName,
        replierName,
        now,
      ),
      TrapClaimPhase.result => (
        (claim.outcome ?? false)
            ? 'نتيجة التصويت: $counts ✅ الوقعة اتحسبت! '
                  '$monkeyName راجع مكان $replierName.'
            : 'نتيجة التصويت: $counts ❌ الادعاء ما عدّاش، '
                  'والجيم هيكمل من حيث وقف.',
        [const Text('مؤقت الدور واقف')],
      ),
      TrapClaimPhase.coinFlip => ('', const <Widget>[]),
    };

    return MaterialBanner(
      backgroundColor: AppColors.mustard.withValues(alpha: 0.45),
      leading: const Icon(Icons.gavel),
      content: Text(text),
      actions: actions,
    );
  }

  (String, List<Widget>) _votingBanner(
    TrapClaim claim,
    String monkeyName,
    String replierName,
    int now,
  ) {
    final iAmWitness = claim.witnessUids.contains(_uid);
    final iVoted = claim.votes.containsKey(_uid);
    final secondsLeft = ((claim.expiresMs - now) / 1000).ceil().clamp(0, 99);
    return (
      '🐒 $monkeyName بيقول إن $replierName رد عليه بالمايك! '
          'الشهود صوّتوا: ${arNum(claim.votes.length)}/${arNum(claim.witnessUids.length)} '
          '(${arNum(secondsLeft)} ث) — الأغلبية تحسم ومؤقت الدور واقف.',
      [
        if (iAmWitness && !iVoted) ...[
          TextButton(
            onPressed: () =>
                _guard(() => widget.service.voteVoiceTrap(widget.code, false)),
            child: const Text('لا، ما ردش'),
          ),
          FilledButton(
            onPressed: () =>
                _guard(() => widget.service.voteVoiceTrap(widget.code, true)),
            child: const Text('أيوه، رد عليه'),
          ),
        ] else
          Text(
            _uid == claim.replierUid
                ? 'التصويت شغال عليك 👀'
                : _uid == claim.monkeyUid
                ? 'مستني نتيجة التصويت...'
                : 'صوّتت خلاص ✅',
          ),
      ],
    );
  }
}
