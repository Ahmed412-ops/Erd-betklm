import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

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
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text('🏆', style: TextStyle(fontSize: 72)),
            Text(
              winner == null ? 'خلص الجيم' : 'الفائز: ${winner.name}',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.tealDark,
              ),
            ),
            const SizedBox(height: 8),
            const Text('الباقيين بقوا قرود كاملة 🐒'),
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
            FilledButton.icon(
              onPressed: () {
                _fx.button();
                _winAnnounced = false;
                _engine.restart();
                _scheduleTurn();
              },
              icon: const Icon(Icons.replay),
              label: const Text('العب تاني'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('الرئيسية'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gameView() {
    final current = _engine.current;
    final inChallenge = _engine.phase == GamePhase.challenge;
    return SafeArea(
      child: Column(
        children: [
          _playersStrip(),
          _timerBar(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Text(
                    inChallenge
                        ? '${_name(_engine.challengerId)} شك في '
                              '${_name(_engine.challengedId)}!'
                        : 'الدور على ${current.name}'
                              '${current.isBot ? ' (بوت بيفكر...)' : ''}',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _lettersDisplay(),
                  const SizedBox(height: 8),
                  Text(
                    'دول اتلعبت: ${_engine.usedCountries.length} من ${allCountries.length}',
                    style: const TextStyle(color: Colors.black54),
                  ),
                  if (inChallenge) ...[
                    const SizedBox(height: 16),
                    _challengePanel(),
                  ],
                  if (_engine.allowComeback &&
                      _engine.fullMonkeys.isNotEmpty &&
                      !inChallenge) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _trapFlow,
                      icon: const Text('🐒'),
                      label: const Text('وقعته! رد عليا'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (!inChallenge) _keyboard(),
        ],
      ),
    );
  }

  Widget _playersStrip() {
    return SizedBox(
      height: 116,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: _engine.players.length,
        itemBuilder: (context, i) {
          final p = _engine.players[i];
          final isCurrent =
              _engine.phase == GamePhase.playing && _engine.current.id == p.id;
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
                  p.isFullMonkey ? '${p.name} 🐒' : p.name,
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

  Widget _timerBar() {
    final fraction = (_remaining / _total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          const Icon(Icons.timer, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 10,
              borderRadius: BorderRadius.circular(8),
              color: _remaining <= 3 ? Colors.red : AppColors.teal,
              backgroundColor: AppColors.teal.withValues(alpha: 0.15),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${_remaining.ceil()} ث',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _lettersDisplay() => LettersDisplay(letters: _engine.letters);

  Widget _challengePanel() {
    final challenged = _engine.players[_engine.challengedId!];
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              'يا ${challenged.name}، قول دولة بتبدأ بـ«${_engine.letters}» '
              'في ${_engine.challengeSeconds} ثانية!',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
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
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _submitAnswer(_answerController.text),
                      child: const Text('دي الدولة'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _submitAnswer(null),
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

  Widget _keyboard() {
    final humanTurn = !_engine.current.isBot;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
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
                onPressed: humanTurn ? () => _onLetter(letter) : null,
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
              onPressed: humanTurn && _engine.canChallenge
                  ? _onChallenge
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
}
