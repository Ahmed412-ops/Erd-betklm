import 'package:material_ui/material_ui.dart';

import '../../engine/game_engine.dart';
import '../widgets/common.dart';
import '../widgets/game_widgets.dart';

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
    final winner = engine.winner;
    final standings = [...engine.players]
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
      countriesPlayed: engine.usedCountries.length,
      // عدد مرات «أشك» مش محفوظ في حالة الغرفة.
      challengesCount: null,
      actions: isHost
          ? ChunkyButton(label: 'جيم تاني بنفس الشلة', onPressed: onBackToLobby)
          : const Text(
              'صاحب الغرفة يقدر يبدأ جيم تاني.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
    );
  }
}
