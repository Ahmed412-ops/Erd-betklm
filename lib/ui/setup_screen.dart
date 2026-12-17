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
    _PlayerDraft(TextEditingController(text: 'لاعب 4')),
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
      () => _players.add(_PlayerDraft(TextEditingController(text: 'لاعب $n'))),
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
        name = draft.isBot ? _botNames[i % _botNames.length] : 'لاعب ${i + 1}';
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
      appBar: AppBar(title: const Text('إعداد اللاعبين')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'من 3 لـ 8 لاعبين على نفس الموبايل، والبوتات تكمل العدد أو تلعب ضدك لوحدك.',
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < _players.length; i++)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(
                            _players[i].isBot ? Icons.smart_toy : Icons.person,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _players[i].name,
                              decoration: InputDecoration(
                                labelText: 'اسم اللاعب ${i + 1}',
                                border: const OutlineInputBorder(),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _players.length > 3
                                ? () => _removePlayer(i)
                                : null,
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(value: false, label: Text('بشر')),
                              ButtonSegment(value: true, label: Text('بوت')),
                            ],
                            selected: {_players[i].isBot},
                            onSelectionChanged: (s) =>
                                setState(() => _players[i].isBot = s.first),
                          ),
                          if (_players[i].isBot)
                            DropdownButton<BotDifficulty>(
                              value: _players[i].difficulty,
                              items: [
                                for (final d in BotDifficulty.values)
                                  DropdownMenuItem(
                                    value: d,
                                    child: Text(d.label),
                                  ),
                              ],
                              onChanged: (d) =>
                                  setState(() => _players[i].difficulty = d!),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            if (_players.length < 8)
              OutlinedButton.icon(
                onPressed: _addPlayer,
                icon: const Icon(Icons.person_add),
                label: const Text('ضيف لاعب'),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.play_arrow),
              label: const Text('ابدأ اللعب'),
            ),
          ],
        ),
      ),
    );
  }
}
