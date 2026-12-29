import 'package:material_ui/material_ui.dart';

import '../engine/game_engine.dart';
import 'app_theme.dart';
import 'game_screen.dart';
import 'widgets/avatars.dart';
import 'widgets/common.dart';

class _PlayerDraft {
  _PlayerDraft(this.name, {this.isBot = false});
  final TextEditingController name;
  bool isBot;
}

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.settings});
  final GameSettings settings;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  static const _minPlayers = 3;
  static const _maxPlayers = 8;

  /// أسماء البوتات بالترتيب. البوت الجديد بياخد أول اسم مش مستخدم.
  static const _botNames = [
    'نسناس',
    'موزة',
    'شيتا',
    'قردان',
    'بابون',
    'ليمور',
    'غوريلا',
  ];

  final List<_PlayerDraft> _players = [
    _PlayerDraft(TextEditingController(text: 'أنت')),
    _PlayerDraft(TextEditingController(text: 'بابون'), isBot: true),
    _PlayerDraft(TextEditingController(text: 'موزة'), isBot: true),
    _PlayerDraft(TextEditingController(text: 'لاعب ٤')),
  ];

  /// مستوى واحد لكل البوتات (بدل المستوى لكل بوت).
  BotDifficulty _difficulty = BotDifficulty.medium;

  @override
  void dispose() {
    for (final p in _players) {
      p.name.dispose();
    }
    super.dispose();
  }

  void _addPlayer({required bool isBot}) {
    if (_players.length >= _maxPlayers) return;
    final taken = {for (final p in _players) p.name.text.trim()};
    final String name;
    if (isBot) {
      name = _botNames.firstWhere(
        (n) => !taken.contains(n),
        orElse: () => 'بوت ${arNum(_players.length + 1)}',
      );
    } else {
      var n = _players.length + 1;
      while (taken.contains('لاعب ${arNum(n)}')) {
        n++;
      }
      name = 'لاعب ${arNum(n)}';
    }
    setState(
      () => _players.add(
        _PlayerDraft(TextEditingController(text: name), isBot: isBot),
      ),
    );
  }

  void _removePlayer(int index) {
    if (_players.length <= _minPlayers) return;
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
          difficulty: draft.isBot ? _difficulty : BotDifficulty.medium,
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

  /// الكبسولة اللي بتبدّل اللاعب بين بشر وبوت.
  Widget _rolePill(_PlayerDraft draft) {
    return Tooltip(
      message: 'بدّل بشر وبوت',
      child: Semantics(
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: () => setState(() => draft.isBot = !draft.isBot),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            child: Center(
              child: StatusPill(
                label: draft.isBot ? 'بوت ${_difficulty.label}' : 'بشر',
                color: draft.isBot ? AppColors.coralDark : AppColors.inkSoft,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _playerRow(int i, {required bool canRemove}) {
    final draft = _players[i];
    return CreamCard(
      key: ObjectKey(draft),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      child: Row(
        children: [
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: draft.name,
            builder: (context, value, _) =>
                LetterAvatar(name: value.text, colorIndex: i),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'لاعب ${arNum(i + 1)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.inkSoft,
                  ),
                ),
                TextField(
                  controller: draft.name,
                  maxLength: 20,
                  // من غير عداد ظاهر، بس الحد 20 حرف لسه بيتطبق.
                  buildCounter: (
                    _, {
                    required currentLength,
                    required isFocused,
                    required maxLength,
                  }) => null,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    filled: false,
                    contentPadding: EdgeInsets.symmetric(vertical: 4),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: AppColors.brown,
                        width: AppDims.borderWidth,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _rolePill(draft),
          IconButton(
            tooltip: 'شيل اللاعب',
            onPressed: canRemove ? () => _removePlayer(i) : null,
            icon: const Icon(Icons.close_rounded),
            color: AppColors.ink,
            disabledColor: AppColors.outline,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = _players.length;
    final full = count >= _maxPlayers;
    final canRemove = count > _minPlayers;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDims.screenPadding,
            12,
            AppDims.screenPadding,
            0,
          ),
          child: Column(
            children: [
              ScreenHeader(
                title: 'إعداد اللاعبين',
                onBack: () => Navigator.of(context).pop(),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '${arNum(count)} من ${arNum(_maxPlayers)}',
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(top: 16, bottom: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < count; i++) ...[
                        _playerRow(i, canRemove: canRemove),
                        const SizedBox(height: 10),
                      ],
                      Row(
                        spacing: 12,
                        children: [
                          Expanded(
                            child: OutlineButton2(
                              label: 'ضيف لاعب',
                              icon: Icons.person_add_alt_1_rounded,
                              dashed: true,
                              onPressed: full
                                  ? null
                                  : () => _addPlayer(isBot: false),
                            ),
                          ),
                          Expanded(
                            child: OutlineButton2(
                              label: 'ضيف بوت',
                              icon: Icons.smart_toy_outlined,
                              dashed: true,
                              onPressed: full
                                  ? null
                                  : () => _addPlayer(isBot: true),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const _SectionTitle('مستوى البوتات'),
                      const SizedBox(height: 10),
                      Row(
                        spacing: 8,
                        children: [
                          for (final d in BotDifficulty.values)
                            Expanded(
                              child: ChoicePill(
                                label: d.label,
                                selected: _difficulty == d,
                                onTap: () => setState(() => _difficulty = d),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      ListenableBuilder(
                        listenable: widget.settings,
                        builder: (context, _) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const _SectionTitle('وقت الدور'),
                                Flexible(
                                  child: Text(
                                    'ورد «أشك» ثابت ${arNum(challengeSecondsDefault)} ثانية',
                                    textAlign: TextAlign.end,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.inkSoft,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              spacing: 8,
                              children: [
                                for (final s in turnSecondOptions)
                                  Expanded(
                                    child: ChoicePill(
                                      label: s == 60 ? 'دقيقة' : '${arNum(s)}ث',
                                      selected:
                                          widget.settings.turnSeconds == s,
                                      onTap: () {
                                        FeedbackFx(widget.settings).button();
                                        widget.settings.setTurnSeconds(s);
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const CreamCard(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Text.rich(
                          TextSpan(
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.ink,
                              fontWeight: FontWeight.w600,
                            ),
                            children: [
                              TextSpan(text: 'الفئة: '),
                              TextSpan(
                                text: 'دول بس',
                                style: TextStyle(fontWeight: FontWeight.w900),
                              ),
                              TextSpan(text: ' · أول لاعب عشوائي كل جيم'),
                            ],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ChunkyButton(label: 'ابدأ اللعب', onPressed: _start),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w800,
      color: AppColors.ink,
    ),
  );
}
