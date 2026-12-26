import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'dart:convert';

import '../data/coin_data.dart';
import '../data/countries_data.dart';
import '../engine/bot.dart';
import '../engine/country_bank.dart';
import '../engine/game_engine.dart';
import '../engine/normalize.dart';
import 'app_theme.dart';
import 'letters_display.dart';
import 'monkey_avatar.dart';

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
    final (title, body) = switch (event.type) {
      GameEventType.countryClosed => (
        'اتقفلت! 🎯',
        '${_name(event.actorId)} قفّل «${event.country!.display}»، '
            'و${_name(event.targetId)} لبس ربع قرد ويبدأ كلمة جديدة.',
      ),
      GameEventType.timeout => (
        'الوقت خلص! ⏰',
        '${_name(event.actorId)} لبس ربع قرد ويبدأ من جديد.',
      ),
      GameEventType.challengeAnswered => (
        'الشك كان غلط! 😏',
        '${_name(event.actorId)} كان قاصد «${event.country!.display}»، '
            'و${_name(event.targetId)} لبس ربع قرد.',
      ),
      GameEventType.challengeFailed => (
        'الشك في محله! 🕵️',
        '${_name(event.targetId)} معرفش يجيب دولة، ولبس ربع قرد. '
            '${_name(event.actorId)} يبدأ كلمة جديدة.',
      ),
      GameEventType.monkeyTrap => (
        'القرد اتكلم ووقّعه! 🐒',
        '${_name(event.targetId)} رد على ${_name(event.actorId)}، '
            'فالقرد رجع اللعب والدور يبدأ من عنده.',
      ),
      _ => ('', ''),
    };
    if (title.isEmpty || _engine.isFinished) return;
    _dialogOpen = true;
    // لحظة القرد الكامل: شاشة حمرا بوش قرد العملة المصقول،
    // والمنطق الحقيقي (وقعة/رجوع) زي ما هو بعدها.
    final targetId = event.targetId;
    if (targetId != null && _engine.players[targetId].isFullMonkey) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) =>
            FullMonkeyDialog(name: _name(targetId), body: body),
      );
      _dialogOpen = false;
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('تمام، كمّل'),
          ),
        ],
      ),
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
    _dialogOpen = true;
    var monkeyId = monkeys.first.id;
    var replierId = _engine.activePlayers.first.id;
    final picked = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('وقعته! رد عليا 🐒'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('مين القرد الكامل اللي وقّعه؟'),
              RadioGroup<int>(
                groupValue: monkeyId,
                onChanged: (v) => setLocal(() => monkeyId = v!),
                child: Column(
                  children: [
                    for (final m in monkeys)
                      RadioListTile<int>(value: m.id, title: Text(m.name)),
                  ],
                ),
              ),
              const Text('ومين اللي رد عليه؟'),
              RadioGroup<int>(
                groupValue: replierId,
                onChanged: (v) => setLocal(() => replierId = v!),
                child: Column(
                  children: [
                    for (final p in _engine.activePlayers)
                      RadioListTile<int>(value: p.id, title: Text(p.name)),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('التالي'),
            ),
          ],
        ),
      ),
    );
    if (picked != true || !mounted) {
      _dialogOpen = false;
      return;
    }
    // تأكيد من لاعب تاني عشان محدش يدّعي كذب.
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الوقعة'),
        content: Text(
          'لاعب تاني غير ${_name(monkeyId)} و${_name(replierId)} '
          'يدوس تأكيد لو ${_name(replierId)} رد فعلًا على القرد.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('لا، ما ردش'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('أيوه، رد عليه'),
          ),
        ],
      ),
    );
    _dialogOpen = false;
    if (confirmed != true || !mounted) return;
    _stopCountdown();
    _turnToken++;
    _handleEvent(_engine.monkeyTrap(monkeyId: monkeyId, replierId: replierId));
  }

  // ---------- الواجهة ----------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'انهي الجيم',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('القرد بيتكلم'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'جيم جديد',
            onPressed: () {
              _stopCountdown();
              _turnToken++;
              _winAnnounced = false;
              _engine.restart();
              _scheduleTurn();
            },
          ),
        ],
      ),
      body: _engine.isFinished ? _winnerView() : _gameView(),
    );
  }

  Widget _winnerView() {
    final winner = _engine.winner;
    final standings = [..._engine.players]
      ..sort((a, b) => a.quarters.compareTo(b.quarters));
    return Container(
      color: AppColors.mustard,
      child: SafeArea(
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
                winner == null ? 'خلص الجيم' : winner.name,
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
              // إحصائية حقيقية بس: دول اتلعبت فعلًا في الجيم ده.
              Row(
                children: [
                  Expanded(
                    child: _statCard(
                      'دول اتلعبت',
                      arNum(_engine.usedCountries.length),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _statCard('لاعيبة', arNum(_engine.players.length)),
                  ),
                ],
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
              ChunkyButton(
                label: 'جيم تاني بنفس الشلة',
                icon: Icons.replay,
                fontSize: 21,
                onPressed: () {
                  _fx.button();
                  _winAnnounced = false;
                  _engine.restart();
                  _scheduleTurn();
                },
              ),
              const SizedBox(height: 14),
              ChunkyButton(
                label: 'الرئيسية',
                background: AppColors.creamCard,
                foreground: AppColors.ink,
                onPressed: () =>
                    Navigator.of(context).popUntil((r) => r.isFirst),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statCard(String label, String value) {
    return Container(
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
            value,
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
          ),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _gameView() {
    final current = _engine.current;
    final inChallenge = _engine.phase == GamePhase.challenge;
    if (inChallenge) return _challengeView();
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Row(
              children: [
                Flexible(
                  child: DesignChip(
                    label:
                        'دول اتلعبت ${arNum(_engine.usedCountries.length)} من ${arNum(allCountries.length)}',
                    icon: Icons.public,
                  ),
                ),
                const SizedBox(width: 10),
                if (_engine.letters.isNotEmpty)
                  DesignChip(
                    label: 'الحرف ${arNum(_engine.letters.length + 1)}',
                    icon: Icons.abc,
                    background: AppColors.lavender,
                  ),
              ],
            ),
          ),
          _playersStrip(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _timerRing(),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.mustard,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.ink, width: 2.5),
                      boxShadow: const [
                        BoxShadow(color: AppColors.ink, offset: Offset(0, 4)),
                      ],
                    ),
                    child: Text(
                      'الدور على ${current.name}'
                      '${current.isBot ? ' (بوت بيفكر...)' : ''}',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  const SizedBox(height: 18),
                  _lettersDisplay(),
                  if (_engine.allowComeback &&
                      _engine.fullMonkeys.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    ChunkyButton(
                      label: 'وقعته! رد عليا 🐒',
                      background: AppColors.coral,
                      foreground: Colors.white,
                      onPressed: _trapFlow,
                    ),
                  ],
                ],
              ),
            ),
          ),
          _keyboard(),
        ],
      ),
    );
  }

  /// شاشة التحدي: خلفية مرجانية كاملة وكارت أبيض بالحروف
  /// وشريط وقت الإجابة ١٥ ثانية وإدخال الدولة الحقيقي.
  Widget _challengeView() {
    final challenged = _engine.players[_engine.challengedId!];
    final fraction = (_remaining / _total).clamp(0.0, 1.0);
    return Container(
      color: AppColors.coral,
      width: double.infinity,
      height: double.infinity,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'حد قال أشك!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${_name(_engine.challengerId)} شك في ${challenged.name}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: AppColors.ink, width: 3),
                  boxShadow: const [
                    BoxShadow(color: AppColors.ink, offset: Offset(0, 6)),
                  ],
                ),
                child: Column(
                  children: [
                    _lettersDisplay(),
                    const SizedBox(height: 20),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: fraction,
                        minHeight: 16,
                        color: _remaining <= 3
                            ? AppColors.coralDark
                            : AppColors.mustard,
                        backgroundColor: AppColors.ink.withValues(alpha: 0.12),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'باقي ${arNum(_remaining.ceil())} ثانية',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'يا ${challenged.name}، قول دولة بتبدأ بالحروف دي '
                      'في ${arNum(_engine.challengeSeconds)} ثانية!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (challenged.isBot)
                      const Text('البوت بيفكر... 🤔')
                    else ...[
                      TextField(
                        controller: _answerController,
                        autofocus: true,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (v) => _submitAnswer(v),
                        decoration: const InputDecoration(
                          labelText: 'اسم الدولة',
                        ),
                      ),
                      const SizedBox(height: 14),
                      ChunkyButton(
                        label: 'دي الدولة',
                        onPressed: () => _submitAnswer(_answerController.text),
                      ),
                      const SizedBox(height: 12),
                      ChunkyButton(
                        label: 'مش عارف',
                        background: AppColors.creamCard,
                        foreground: AppColors.ink,
                        onPressed: () => _submitAnswer(null),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _playersStrip() {
    return SizedBox(
      height: 126,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: _engine.players.length,
        itemBuilder: (context, i) {
          final p = _engine.players[i];
          final isCurrent =
              _engine.phase == GamePhase.playing && _engine.current.id == p.id;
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
                  badge: p.isBot ? 'بوت' : null,
                ),
                const SizedBox(height: 5),
                Text(
                  p.name,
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

  /// حلقة المؤقّت الدائرية والثواني الباقية في النص.
  Widget _timerRing() {
    final fraction = (_remaining / _total).clamp(0.0, 1.0);
    return SizedBox(
      width: 62,
      height: 62,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 62,
            height: 62,
            child: CircularProgressIndicator(
              value: fraction,
              strokeWidth: 8,
              color: _remaining <= 3 ? AppColors.coral : AppColors.mustardDark,
              backgroundColor: AppColors.ink.withValues(alpha: 0.12),
            ),
          ),
          Text(
            arNum(_remaining.ceil()),
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  Widget _lettersDisplay() => LettersDisplay(letters: _engine.letters);

  Widget _keyboard() {
    final humanTurn = !_engine.current.isBot;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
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
                color: humanTurn
                    ? AppColors.creamCard
                    : AppColors.creamCard.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: humanTurn ? () => _onLetter(letter) : null,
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
              onPressed: humanTurn && _engine.canChallenge
                  ? _onChallenge
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// لحظة القرد الكامل: خلفية مرجانية ووش قرد العملة المصقول
/// في دايرة كريمي وشيبس الأجزاء الأربعة. دي لحظة عرض بس؛
/// منطق الوقعة والرجوع الحقيقي بيكمل بعدها زي ما هو.
class FullMonkeyDialog extends StatelessWidget {
  const FullMonkeyDialog({super.key, required this.name, required this.body});

  final String name;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.coral,
      insetPadding: const EdgeInsets.all(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 168,
              height: 168,
              decoration: BoxDecoration(
                color: AppColors.cream,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.ink, width: 4),
                boxShadow: const [
                  BoxShadow(color: AppColors.ink, offset: Offset(0, 6)),
                ],
              ),
              padding: const EdgeInsets.all(10),
              child: ClipOval(
                child: Image.memory(
                  base64Decode(coinMonkeyBase64),
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              '$name بقى قرد كامل!',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
            const SizedBox(height: 16),
            const Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                DesignChip(label: 'الربع الأول ✓', background: AppColors.cream),
                DesignChip(
                  label: 'الربع التاني ✓',
                  background: AppColors.cream,
                ),
                DesignChip(
                  label: 'الربع التالت ✓',
                  background: AppColors.cream,
                ),
                DesignChip(
                  label: 'الربع الرابع ✓',
                  background: AppColors.mustard,
                ),
              ],
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: ChunkyButton(
                label: 'كمّل الجيم من غيره',
                background: AppColors.cream,
                foreground: AppColors.ink,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
