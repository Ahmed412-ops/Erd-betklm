import 'package:material_ui/material_ui.dart';

import '../engine/game_engine.dart';
import 'app_theme.dart';
import 'game_screen.dart';

class _PlayerDraft {
  _PlayerDraft(this.name, {this.isBot = false});
  final TextEditingController name;
  bool isBot;
  BotDifficulty difficulty = BotDifficulty.medium;
}

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.settings});
  final GameSettings settings;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  static const _botNames = [
    'قرد ذكي',
    'موزة',
    'شيتا',
    'قردان',
    'بابون',
    'ليمور',
    'غوريلا',
  ];

  final List<_PlayerDraft> _players = [
    _PlayerDraft(TextEditingController(text: 'أنت')),
    _PlayerDraft(TextEditingController(text: 'قرد ذكي'), isBot: true),
    _PlayerDraft(TextEditingController(text: 'موزة'), isBot: true),
    _PlayerDraft(TextEditingController(text: 'لاعب ٤')),
  ];

  @override
  void dispose() {
    for (final p in _players) {
      p.name.dispose();
    }
    super.dispose();
  }

  void _addPlayer() {
    if (_players.length >= 8) return;
    final n = _players.length + 1;
    setState(
      () => _players.add(
        _PlayerDraft(TextEditingController(text: 'لاعب ${arNum(n)}')),
      ),
    );
  }

  void _removePlayer(int index) {
    if (_players.length <= 3) return;
    setState(() => _players.removeAt(index).name.dispose());
  }

  void _start() {
    final configs = <PlayerConfig>[];
    for (var i = 0; i < _players.length; i++) {
      final draft = _players[i];
      var name = draft.name.text.trim();
      if (name.isEmpty) {
        name = draft.isBot
            ? _botNames[i % _botNames.length]
            : 'لاعب ${arNum(i + 1)}';
      }
      configs.add(
        PlayerConfig(
          name: name,
          isBot: draft.isBot,
          difficulty: draft.difficulty,
        ),
      );
    }
    if (configs.every((c) => c.isBot)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لازم لاعب بشر واحد على الأقل')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameScreen(configs: configs, settings: widget.settings),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مين هيلعب؟')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'من ٣ لـ ٨ لاعبين على نفس الموبايل، والبوتات تكمل العدد أو تلعب ضدك لوحدك.',
                      style: TextStyle(
                        color: AppColors.inkSoft,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (var i = 0; i < _players.length; i++) _playerRow(i),
                    if (_players.length < 8)
                      DashedBox(
                        onTap: _addPlayer,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 18),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add, color: AppColors.inkSoft),
                              SizedBox(width: 8),
                              Text(
                                'ضيف لاعب',
                                style: TextStyle(
                                  color: AppColors.inkSoft,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 22),
                    const Text(
                      'وقت الدور',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ListenableBuilder(
                      listenable: widget.settings,
                      builder: (context, _) => Wrap(
                        spacing: 9,
                        runSpacing: 9,
                        children: [
                          for (final seconds in turnSecondOptions)
                            DesignChip(
                              label: seconds == 60
                                  ? 'دقيقة'
                                  : '${arNum(seconds)} ث',
                              selected: widget.settings.turnSeconds == seconds,
                              onTap: () {
                                FeedbackFx(widget.settings).button();
                                widget.settings.setTurnSeconds(seconds);
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              child: SizedBox(
                width: double.infinity,
                child: ChunkyButton(
                  label: 'يلا نبدأ',
                  icon: Icons.play_arrow,
                  fontSize: 23,
                  onPressed: _start,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _playerRow(int i) {
    final draft = _players[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.creamCard,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.ink, width: 2.5),
        boxShadow: const [
          BoxShadow(color: AppColors.ink, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              // الأفاتار بيتلون وبياخد حرف الاسم وهو بيتكتب.
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: draft.name,
                builder: (context, value, _) => PlayerAvatar(
                  name: value.text,
                  colorIndex: i,
                  size: 56,
                  badge: draft.isBot ? 'بوت' : (i == 0 ? 'أنت' : null),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: TextField(
                  controller: draft.name,
                  decoration: InputDecoration(
                    labelText: 'اسم اللاعب ${arNum(i + 1)}',
                  ),
                ),
              ),
              IconButton(
                tooltip: 'شيل اللاعب',
                onPressed: _players.length > 3 ? () => _removePlayer(i) : null,
                icon: const Icon(Icons.close, color: AppColors.coralDark),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DesignChip(
                label: 'بشر',
                icon: Icons.person,
                selected: !draft.isBot,
                onTap: () => setState(() => draft.isBot = false),
              ),
              DesignChip(
                label: 'بوت',
                icon: Icons.smart_toy,
                selected: draft.isBot,
                onTap: () => setState(() => draft.isBot = true),
              ),
              if (draft.isBot) ...[
                const Text(
                  'المستوى:',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
                for (final d in BotDifficulty.values)
                  DesignChip(
                    label: d.label,
                    selected: draft.difficulty == d,
                    background: draft.difficulty == d ? AppColors.mint : null,
                    onTap: () => setState(() => draft.difficulty = d),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
