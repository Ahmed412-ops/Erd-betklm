import 'package:material_ui/material_ui.dart';

import '../../engine/game_engine.dart';
import '../app_theme.dart';
import '../monkey_avatar.dart';

class OnlineFinishedView extends StatelessWidget {
  const OnlineFinishedView({
    super.key,
    required this.engine,
    required this.isHost,
    required this.onBackToLobby,
  });

  final GameEngine engine;
  final bool isHost;
  final VoidCallback onBackToLobby;

  @override
  Widget build(BuildContext context) {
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
          if (isHost)
            FilledButton.icon(
              onPressed: onBackToLobby,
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
}
