import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../data/countries_data.dart';
import '../../engine/bot.dart';
import '../../engine/country_bank.dart';
import '../../engine/game_engine.dart';
import '../../online/room_logic.dart';
import '../../online/room_service.dart';
import '../../online/voice_service.dart';
import '../../audio/game_audio.dart';
import '../app_theme.dart';
import '../trap_coin.dart';
import '../widgets/common.dart';
import '../widgets/monkey_claim.dart';
import 'claim_banner.dart';
import 'lobby_view.dart';
import 'online_finished_view.dart';
import 'online_game_view.dart';
import 'voice_bar.dart';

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
      builder: (context) => const VoicePromptDialog(),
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
          (
            uid: room.players[i].uid,
            target: ClaimTarget(
              name: room.players[i].name,
              quarters: engine.players[i].quarters,
              colorIndex: i,
            ),
          ),
    ];
    if (targets.isEmpty) return;
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        fullscreenDialog: true,
        builder: (context) => OnlineClaimPage(
          monkeyName: room.playerByUid(_uid)?.name ?? widget.myName,
          targets: [for (final t in targets) t.target],
          onClose: () => Navigator.pop(context),
          onConfirm: (i) => Navigator.pop(context, targets[i].uid),
        ),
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
            Scaffold(body: SafeArea(child: _roomBody(room))),
            // عملة التعادل على الشاشة كاملة والبورد مضلّم وراها.
            if (room?.trapClaim?.phase == TrapClaimPhase.coinFlip)
              TrapCoinOverlay(
                key: ValueKey('coin-${room!.trapClaim!.createdMs}'),
                resultMonkey: room.trapClaim!.coinResultMonkey ?? true,
                yesCount: room.trapClaim!.yesCount,
                noCount: room.trapClaim!.noCount,
                phaseExpiresMs: room.trapClaim!.phaseExpiresMs,
                totalMs: trapCoinFlipMs,
                monkeyName: room.playerByUid(room.trapClaim!.monkeyUid)?.name,
                replierName: room.playerByUid(room.trapClaim!.replierUid)?.name,
              ),
          ],
        );
      },
    );
  }

  Widget _roomBody(RoomData? room) {
    final header = RoomHeader(code: widget.code, onLeave: _leave);
    if (room == null) {
      return Column(
        children: [
          header,
          const Expanded(child: Center(child: CircularProgressIndicator())),
        ],
      );
    }
    final lobby = room.status == RoomStatus.lobby;
    final voiceBar = VoiceBar(
      room: room,
      voice: _voice.state.value,
      onStart: () => _voice.start(),
      onToggleMute: () => _voice.toggleMute(),
    );
    final error = _error == null
        ? null
        : RoomErrorCard(
            message: _error!,
            onDismiss: () => setState(() => _error = null),
          );
    final playing = room.status == RoomStatus.playing;
    // وقت كتابة رد «أشك» كيبورد الموبايل واخد نص الشاشة، فالراس
    // وشريط الصوت بيستخبوا عشان الحروف والخانة يفضلوا باينين.
    final typing = playing && MediaQuery.viewInsetsOf(context).bottom > 0;
    return Column(
      children: [
        // اللوبي ليه راس خاص بيه.
        if (!lobby && !typing) header,
        if (error != null && !playing) error,
        Expanded(
          // المفتاح بيحافظ على خانة الرد (والتركيز) لما الراس يستخبى.
          key: const ValueKey('room-body'),
          child: switch (room.status) {
            RoomStatus.lobby => LobbyView(
              room: room,
              myUid: _uid,
              isHost: _isHost,
              onLeave: _leave,
              voiceBar: voiceBar,
              onKick: (uid) =>
                  _guard(() => widget.service.kick(widget.code, uid)),
              onAddBot: (d) =>
                  _guard(() => widget.service.addBot(widget.code, d)),
              onStart: () =>
                  _guard(() => widget.service.startGame(widget.code)),
              onSetReady: (ready) =>
                  _guard(() => widget.service.setReady(widget.code, ready)),
            ),
            // الخطأ فوق البورد مش جنبه، فالحروف ما بتصغرش بسببه.
            RoomStatus.playing => Stack(
              children: [
                Positioned.fill(child: _gameView(room)),
                if (error != null)
                  Positioned(top: 0, left: 0, right: 0, child: error),
              ],
            ),
            RoomStatus.finished => OnlineFinishedView(
              engine: room.engine(_bank),
              isHost: _isHost,
              onBackToLobby: () =>
                  _guard(() => widget.service.backToLobby(widget.code)),
            ),
          },
        ),
        if (room.trapClaim != null &&
            room.trapClaim!.phase != TrapClaimPhase.coinFlip)
          ClaimBanner(
            room: room,
            myUid: _uid,
            onVote: (yes) =>
                _guard(() => widget.service.voteVoiceTrap(widget.code, yes)),
          ),
        if (!lobby && !typing)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: voiceBar,
          ),
      ],
    );
  }

  Widget _gameView(RoomData room) {
    final engine = room.engine(_bank);
    return OnlineGameView(
      room: room,
      engine: engine,
      myUid: _uid,
      speakingUids: _voice.state.value.speakingUids,
      answerController: _answerController,
      onClaimTrap: () => _claimTrap(room, engine),
      onLetter: (letter) => _guard(
        () =>
            widget.service.move(widget.code, LetterMove(letter), room.version),
      ),
      onChallenge: () => _guard(
        () => widget.service.move(
          widget.code,
          const ChallengeMove(),
          room.version,
        ),
      ),
      onSubmitAnswer: (answer) => _submitAnswer(room, answer),
    );
  }

  void _submitAnswer(RoomData room, String? answer) {
    _answerController.clear();
    _guard(
      () => widget.service.move(widget.code, AnswerMove(answer), room.version),
    );
  }
}

/// صفحة «وقعته!» للقرد الكامل: مين رد عليه، وتحت الزرار شرح
/// التصويت والعملة.
class OnlineClaimPage extends StatelessWidget {
  const OnlineClaimPage({
    super.key,
    required this.monkeyName,
    required this.targets,
    required this.onClose,
    required this.onConfirm,
  });

  final String monkeyName;
  final List<ClaimTarget> targets;
  final VoidCallback onClose;

  /// بياخد مكان اللاعب المختار في [targets].
  final ValueChanged<int> onConfirm;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: MonkeyClaimPicker(
                monkeyName: monkeyName,
                targets: targets,
                initialTarget: null,
                onClose: onClose,
                onConfirm: onConfirm,
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: Text(
                'باقي اللي في الغرفة هيصوّتوا والأغلبية تحسم. لو الأصوات '
                'تعادلت العملة تحسمها: قرد يعني ترجع تلعب، '
                'وموزة يعني ما ترجعش.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// راس رفيع وقت اللعب والنتيجة: خروج، الكود، ونسخ.
class RoomHeader extends StatelessWidget {
  const RoomHeader({super.key, required this.code, required this.onLeave});

  final String code;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
      child: Row(
        spacing: 12,
        children: [
          SquareIconButton(
            icon: Icons.chevron_left_rounded,
            onPressed: onLeave,
            tooltip: 'اخرج من الغرفة',
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  spacing: 8,
                  children: [
                    Text('غرفة', style: displayStyle(24)),
                    Text(
                      code,
                      textDirection: TextDirection.ltr,
                      style: displayStyle(24).copyWith(letterSpacing: 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SquareIconButton(
            icon: Icons.copy_rounded,
            onPressed: () => copyRoomCode(context, code),
            tooltip: 'انسخ الكود',
          ),
        ],
      ),
    );
  }
}

/// رسالة خطأ من الغرفة.
class RoomErrorCard extends StatelessWidget {
  const RoomErrorCard({
    super.key,
    required this.message,
    required this.onDismiss,
  });

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
      child: CreamCard(
        borderColor: AppColors.coralDark,
        padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 8, 4),
        child: Row(
          spacing: 10,
          children: [
            const Icon(Icons.error_outline_rounded, color: AppColors.coralDark),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: AppColors.coralDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(onPressed: onDismiss, child: const Text('تمام')),
          ],
        ),
      ),
    );
  }
}

/// شرح المايك قبل طلب الإذن. بيرجّع true لو اختار يفتحه.
class VoicePromptDialog extends StatelessWidget {
  const VoicePromptDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.mic, size: 40, color: AppColors.green),
      title: const Text('المايك مفتوح في الغرفة', textAlign: TextAlign.center),
      content: const Text(
        'في الأونلاين الكلام صوتي: المايك هيبقى مفتوح طول الجيم '
        'عشان تسمعوا بعض والقرد الكامل يستفزكم بصوته. '
        'تقدر تكتم المايك في أي وقت، ولو رفضت هتسمع بس '
        'واللعب هيكمل عادي.',
        textAlign: TextAlign.center,
      ),
      actions: [
        SizedBox(
          width: double.maxFinite,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              ChunkyButton(
                label: 'افتح المايك',
                onPressed: () => Navigator.pop(context, true),
              ),
              OutlineButton2(
                label: 'العب من غير صوت',
                onPressed: () => Navigator.pop(context, false),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
