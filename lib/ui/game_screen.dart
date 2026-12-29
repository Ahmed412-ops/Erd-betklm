import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/countries_data.dart';
import '../engine/bot.dart';
import '../engine/country_bank.dart';
import '../engine/game_engine.dart';
import 'app_theme.dart';
import 'letters_display.dart';
import 'widgets/avatars.dart';
import 'widgets/common.dart';
import 'widgets/game_widgets.dart';
import 'widgets/monkey_claim.dart';

/// اختيارات سؤال الخروج. القفل من غير اختيار = كمّل.
enum _ExitChoice { restart, leave }

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.configs, required this.settings});

  final List<PlayerConfig> configs;
  final GameSettings settings;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final GameEngine _engine;
  final BotBrain _brain = BotBrain(random: Random());
  late final FeedbackFx _fx;
  final TextEditingController _answerController = TextEditingController();

  Timer? _ticker;
  Timer? _botTimer;
  double _remaining = 0;
  double _total = 1;
  void Function()? _onExpire;
  int _turnToken = 0;
  bool _dialogOpen = false;
  bool _winAnnounced = false;

  /// كام مرة حد قال «أشك» في الجيم ده (لشاشة الفايز).
  int _challengesCount = 0;

  @override
  void initState() {
    super.initState();
    _fx = FeedbackFx(widget.settings);
    _engine = GameEngine(
      bank: CountryBank(allCountries),
      configs: widget.configs,
      turnSeconds: widget.settings.turnSeconds,
      challengeSeconds: challengeSecondsDefault,
      random: Random(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _scheduleTurn());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _botTimer?.cancel();
    _answerController.dispose();
    super.dispose();
  }

  // ---------- المؤقت ----------
  void _startCountdown(int seconds, void Function() onExpire) {
    _ticker?.cancel();
    _total = seconds.toDouble();
    _remaining = _total;
    _onExpire = onExpire;
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _dialogOpen) return;
      setState(() => _remaining -= 0.1);
      if (_remaining <= 0) {
        _ticker?.cancel();
        final callback = _onExpire;
        _onExpire = null;
        callback?.call();
      }
    });
  }

  void _stopCountdown() {
    _ticker?.cancel();
    _onExpire = null;
  }

  // ---------- سير الأدوار ----------
  void _scheduleTurn() {
    if (!mounted) return;
    _botTimer?.cancel();
    final token = ++_turnToken;
    setState(() {});
    if (_engine.isFinished) {
      _stopCountdown();
      if (!_winAnnounced) {
        _winAnnounced = true;
        _fx.win();
      }
      return;
    }
    if (_engine.phase == GamePhase.challenge) {
      final challenged = _engine.players[_engine.challengedId!];
      _answerController.clear();
      if (challenged.isBot) {
        _startCountdown(_engine.challengeSeconds, () {});
        _botTimer = Timer(
          Duration(milliseconds: 1400 + Random().nextInt(1400)),
          () {
            if (!mounted || token != _turnToken) return;
            _stopCountdown();
            final answer = _brain.answerChallenge(_engine, challenged);
            _handleEvent(_engine.resolveChallenge(answer));
          },
        );
      } else {
        _startCountdown(_engine.challengeSeconds, () {
          if (token != _turnToken) return;
          _handleEvent(_engine.resolveChallenge(null));
        });
      }
      return;
    }
    final current = _engine.current;
    if (current.isBot) {
      _startCountdown(_engine.turnSeconds, () {});
      _botTimer = Timer(
        Duration(milliseconds: 900 + Random().nextInt(900)),
        () {
          if (!mounted || token != _turnToken || _dialogOpen) return;
          _stopCountdown();
          switch (_brain.decide(_engine, current)) {
            case BotLetter(:final letter):
              _handleEvent(_engine.addLetter(letter));
            case BotChallenge():
              _handleEvent(_engine.challenge());
          }
        },
      );
    } else {
      _startCountdown(_engine.turnSeconds, () {
        if (token != _turnToken) return;
        _handleEvent(_engine.timeout());
      });
    }
  }

  Future<void> _handleEvent(GameEvent event) async {
    if (!mounted) return;
    setState(() {});
    switch (event.type) {
      case GameEventType.letterAdded:
        _fx.letter(_engine.letters.length);
        _scheduleTurn();
      case GameEventType.challengeStarted:
        _challengesCount++;
        _fx.challenge();
        _scheduleTurn();
      case GameEventType.gameOver:
        _scheduleTurn();
      case GameEventType.countryClosed:
        _fx.closeCountry();
        _maybeFullMonkey(event);
        await _announce(event);
        _scheduleTurn();
      case GameEventType.timeout:
        _fx.timeout();
        _maybeFullMonkey(event);
        await _announce(event);
        _scheduleTurn();
      case GameEventType.challengeAnswered:
        _fx.challengeWin();
        _maybeFullMonkey(event);
        await _announce(event);
        _scheduleTurn();
      case GameEventType.challengeFailed:
        _fx.challengeFail();
        _maybeFullMonkey(event);
        await _announce(event);
        _scheduleTurn();
      case GameEventType.monkeyTrap:
        _fx.trap();
        await _announce(event);
        _scheduleTurn();
    }
  }

  /// صوت القرد الكامل لما اللي لبس الربع يوصل لأربعة.
  void _maybeFullMonkey(GameEvent event) {
    final target = event.targetId;
    if (target != null && _engine.players[target].isFullMonkey) {
      Future.delayed(const Duration(milliseconds: 450), _fx.fullMonkey);
    }
  }

  String _name(int? id) => id == null ? '' : _engine.players[id].name;

  Future<void> _announce(GameEvent event) async {
    final (title, body, icon, accent) = switch (event.type) {
      GameEventType.countryClosed => (
        'اتقفلت!',
        '${_name(event.actorId)} قفّل «${event.country!.display}»، '
            'و${_name(event.targetId)} لبس ربع قرد ويبدأ كلمة جديدة.',
        Icons.flag_rounded,
        AppColors.coral,
      ),
      GameEventType.timeout => (
        'الوقت خلص!',
        '${_name(event.actorId)} لبس ربع قرد ويبدأ من جديد.',
        Icons.timer_rounded,
        AppColors.coral,
      ),
      GameEventType.challengeAnswered => (
        'الشك كان غلط!',
        '${_name(event.actorId)} كان قاصد «${event.country!.display}»، '
            'و${_name(event.targetId)} لبس ربع قرد.',
        Icons.check_rounded,
        AppColors.green,
      ),
      GameEventType.challengeFailed => (
        'الشك في محله!',
        '${_name(event.targetId)} معرفش يجيب دولة، ولبس ربع قرد. '
            '${_name(event.actorId)} يبدأ كلمة جديدة.',
        Icons.search_rounded,
        AppColors.coral,
      ),
      GameEventType.monkeyTrap => (
        'القرد اتكلم ووقّعه!',
        '${_name(event.targetId)} رد على ${_name(event.actorId)}، '
            'فالقرد رجع اللعب والدور يبدأ من عنده.',
        Icons.chat_bubble_rounded,
        AppColors.green,
      ),
      _ => ('', '', Icons.info_rounded, AppColors.coral),
    };
    if (title.isEmpty || _engine.isFinished) return;
    _dialogOpen = true;
    await showEventDialog(
      context,
      title: title,
      body: body,
      icon: icon,
      accent: accent,
    );
    _dialogOpen = false;
  }

  // ---------- أفعال البشر ----------
  void _onLetter(String letter) {
    if (_engine.phase != GamePhase.playing || _engine.current.isBot) return;
    _stopCountdown();
    _handleEvent(_engine.addLetter(letter));
  }

  void _onChallenge() {
    if (!_engine.canChallenge || _engine.current.isBot) return;
    _stopCountdown();
    _handleEvent(_engine.challenge());
  }

  void _submitAnswer(String? answer) {
    if (_engine.phase != GamePhase.challenge) return;
    _stopCountdown();
    _handleEvent(_engine.resolveChallenge(answer));
  }

  Future<void> _trapFlow() async {
    final monkeys = _engine.fullMonkeys;
    if (monkeys.isEmpty || !_engine.allowComeback) return;
    final targets = _engine.activePlayers;
    _dialogOpen = true;
    final picked = await showMonkeyClaimPage(
      context,
      monkeyNames: [for (final m in monkeys) m.name],
      targets: [
        for (final p in targets)
          ClaimTarget(name: p.name, quarters: p.quarters, colorIndex: p.id),
      ],
    );
    if (picked == null || !mounted) {
      _dialogOpen = false;
      return;
    }
    final monkeyId = monkeys[picked.monkey].id;
    final replierId = targets[picked.target].id;
    // تأكيد من لاعب تاني عشان محدش يدّعي كذب.
    final confirmed = await showMonkeyClaimConfirm(
      context,
      monkeyName: _name(monkeyId),
      replierName: _name(replierId),
    );
    _dialogOpen = false;
    if (confirmed != true || !mounted) return;
    _stopCountdown();
    _turnToken++;
    _handleEvent(_engine.monkeyTrap(monkeyId: monkeyId, replierId: replierId));
  }

  // ---------- الخروج والجيم الجديد ----------
  void _restart() {
    _stopCountdown();
    _turnToken++;
    _winAnnounced = false;
    _challengesCount = 0;
    _engine.restart();
    _scheduleTurn();
  }

  /// سؤال الخروج (زرار القفل أو رجوع الموبايل). المؤقت واقف
  /// طول ما هو مفتوح، ولو الجيم خلص بنخرج على طول.
  Future<void> _askExit() async {
    if (_dialogOpen) return;
    if (_engine.isFinished) {
      Navigator.of(context).pop();
      return;
    }
    _dialogOpen = true;
    // البوت ما يلعبش والسؤال مفتوح؛ دوره بيتجدول من جديد بعده.
    _botTimer?.cancel();
    final choice = await showDialog<_ExitChoice>(
      context: context,
      builder: (context) => const _ExitDialog(),
    );
    if (!mounted) return;
    if (choice == _ExitChoice.leave) {
      // [_dialogOpen] بيفضل شغال: مفيش أدوار وقت حركة الخروج.
      _stopCountdown();
      _turnToken++;
      Navigator.of(context).pop();
      return;
    }
    _dialogOpen = false;
    if (choice == _ExitChoice.restart) {
      _restart();
      return;
    }
    // البشر بيكمّل من نفس الثانية (من غير وقت زيادة)، والبوت بس
    // هو اللي محتاج مؤقته يرجع.
    final waitingOn = _engine.phase == GamePhase.challenge
        ? _engine.players[_engine.challengedId!]
        : _engine.current;
    if (waitingOn.isBot) _scheduleTurn();
  }

  // ---------- الواجهة ----------
  double get _fraction => (_remaining / _total).clamp(0.0, 1.0);
  int get _seconds => max(0, _remaining.ceil());

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _engine.isFinished,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askExit();
      },
      child: Scaffold(
        body: SafeArea(
          child: _engine.isFinished
              ? _winnerView()
              : _engine.phase == GamePhase.challenge
              ? _challengeView()
              : _gameView(),
        ),
      ),
    );
  }

  Widget _topBar({required bool compact}) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDims.screenPadding,
        compact ? 4 : 12,
        AppDims.screenPadding,
        compact ? 6 : 16,
      ),
      child: Row(
        children: [
          SquareIconButton(
            icon: Icons.close_rounded,
            onPressed: _askExit,
            tooltip: 'اخرج من الجيم',
          ),
          const Expanded(
            child: Column(
              children: [
                Text(
                  'الفئة',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
                Text(
                  'دول',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          ListenableBuilder(
            listenable: widget.settings,
            builder: (context, _) {
              final on = widget.settings.sound;
              return SquareIconButton(
                icon: on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                onPressed: () => widget.settings.setSound(!on),
                tooltip: on ? 'اقفل المؤثرات' : 'شغّل المؤثرات',
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _winnerView() {
    final winner = _engine.winner;
    final standings = [..._engine.players]
      ..sort((a, b) => a.quarters.compareTo(b.quarters));
    return WinnerView(
      winnerName: winner?.name,
      winnerColorIndex: winner?.id ?? 0,
      standings: [
        for (final p in standings)
          StandingRow(
            name: p.name,
            quarters: p.quarters,
            colorIndex: p.id,
            isFullMonkey: p.isFullMonkey,
          ),
      ],
      countriesPlayed: _engine.usedCountries.length,
      challengesCount: _challengesCount,
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChunkyButton(
            label: 'جيم تاني بنفس الشلة',
            onPressed: () {
              _fx.button();
              _restart();
            },
          ),
          const SizedBox(height: 10),
          OutlineButton2(
            label: 'الرئيسية',
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
          ),
        ],
      ),
    );
  }

  Widget _challengeView() {
    final challenged = _engine.players[_engine.challengedId!];
    return Column(
      children: [
        _topBar(compact: true),
        Expanded(
          child: ChallengePanel(
            challengerName: _name(_engine.challengerId),
            challengedName: challenged.name,
            letters: _engine.letters,
            fraction: _fraction,
            seconds: _seconds,
            canAnswer: !challenged.isBot,
            controller: _answerController,
            onSubmit: _submitAnswer,
            onGiveUp: () => _submitAnswer(null),
            waitingText: 'البوت بيفكر...',
          ),
        ),
      ],
    );
  }

  Widget _gameView() {
    final humanTurn = !_engine.current.isBot;
    final canClaim = _engine.allowComeback && _engine.fullMonkeys.isNotEmpty;
    return LayoutBuilder(
      builder: (context, constraints) {
        // على الشاشات القصيرة المسافات بتصغر وزرار الوقعة بييجي
        // جنب «أشك!» بدل ما ياخد صف لوحده.
        final compact = constraints.maxHeight < (canClaim ? 800 : 740);
        final challengeButton = ChunkyButton(
          label: 'أشك!',
          icon: Icons.search_rounded,
          style: ChunkyStyle.danger,
          height: compact ? 52 : 60,
          onPressed: humanTurn && _engine.canChallenge ? _onChallenge : null,
        );
        final claimButton = canClaim
            ? _ClaimButton(height: compact ? 52 : 56, onPressed: _trapFlow)
            : null;
        return Column(
          children: [
            _topBar(compact: compact),
            PlayersStrip(
              currentIndex: _engine.currentIndex,
              tiles: [
                for (final p in _engine.players)
                  PlayerTile(
                    name: p.name,
                    quarters: p.quarters,
                    colorIndex: p.id,
                    isCurrent: _engine.current.id == p.id,
                    isFullMonkey: p.isFullMonkey,
                  ),
              ],
            ),
            SizedBox(height: compact ? 8 : 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDims.screenPadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // الوسط بيصغر لو المكان ضاق، فزرار «أشك!»
                    // والكيبورد والحروف عمرهم ما يستخبوا.
                    Flexible(child: _middle(compact: compact)),
                    SizedBox(height: compact ? 6 : 20),
                    if (compact && claimButton != null)
                      Row(
                        spacing: 8,
                        children: [
                          Expanded(child: challengeButton),
                          Expanded(child: claimButton),
                        ],
                      )
                    else ...[
                      challengeButton,
                      if (claimButton != null) ...[
                        const SizedBox(height: 10),
                        claimButton,
                      ],
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppDims.screenPadding,
                8,
                AppDims.screenPadding,
                compact ? 8 : 20,
              ),
              child: LetterKeyboard(enabled: humanTurn, onLetter: _onLetter),
            ),
          ],
        );
      },
    );
  }

  Widget _middle({required bool compact}) {
    final current = _engine.current;
    final letters = _engine.letters;
    final lastPlayer = _engine.lastPlayerId;
    final subtitle = current.isBot
        ? 'البوت بيفكر...'
        : _engine.canChallenge
        ? 'زوّد حرف... أو اشك في ${_name(lastPlayer)}'
        : 'ابدأ كلمة جديدة بأي حرف';
    // الصفر العربي (٠) شبه النقطة، فبنكتبه كلام.
    final played = _engine.usedCountries.isEmpty
        ? 'لسه مفيش دول اتلعبت'
        : 'دول اتلعبت ${arNum(_engine.usedCountries.length)} '
              'من ${arNum(allCountries.length)}';
    return LayoutBuilder(
      builder: (context, constraints) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: constraints.maxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              TurnCard(
                title: 'الدور على ${current.name}',
                subtitle: subtitle,
                fraction: _fraction,
                seconds: _seconds,
              ),
              SizedBox(height: compact ? 10 : 24),
              LettersDisplay(letters: letters, big: !compact, showNext: true),
              SizedBox(height: compact ? 8 : 14),
              Text(
                lastPlayer == null || letters.isEmpty
                    ? played
                    : 'آخر حرف «${letters.characters.last}» من '
                          '${_name(lastPlayer)} · $played',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// «وقعته! رد عليا» بوش القرد (ChunkyButton بياخد أيقونة بس).
class _ClaimButton extends StatelessWidget {
  const _ClaimButton({required this.height, required this.onPressed});

  final double height;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return RaisedFace(
      height: height,
      color: AppColors.brown,
      edgeColor: AppColors.brownEdge,
      onTap: onPressed,
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 10),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            spacing: 8,
            children: [
              MonkeyFace(size: 34, talking: true),
              Text(
                'وقعته! رد عليا',
                style: TextStyle(
                  color: AppColors.yellow,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExitDialog extends StatelessWidget {
  const _ExitDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(AppDims.screenPadding),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'تخرج من الجيم؟',
                textAlign: TextAlign.center,
                style: displayStyle(28),
              ),
              const SizedBox(height: 4),
              const Text(
                'الوقت واقف لحد ما تختار.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.inkSoft, fontSize: 15),
              ),
              const SizedBox(height: 18),
              ChunkyButton(
                label: 'كمّل اللعب',
                height: 56,
                fontSize: 18,
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: 10),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: OutlineButton2(
                      label: 'جيم جديد',
                      onPressed: () =>
                          Navigator.of(context).pop(_ExitChoice.restart),
                    ),
                  ),
                  Expanded(
                    child: OutlineButton2(
                      label: 'اخرج',
                      color: AppColors.coralDark,
                      borderColor: AppColors.coralDark,
                      onPressed: () =>
                          Navigator.of(context).pop(_ExitChoice.leave),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
