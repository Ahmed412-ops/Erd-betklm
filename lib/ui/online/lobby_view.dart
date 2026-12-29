import 'package:material_ui/material_ui.dart';

import '../../engine/game_engine.dart';
import '../../online/room_logic.dart';
import '../app_theme.dart';
import '../monkey_avatar.dart';

// ---------- اللوبي ----------
class LobbyView extends StatelessWidget {
  const LobbyView({
    super.key,
    required this.room,
    required this.myUid,
    required this.isHost,
    required this.onKick,
    required this.onAddBot,
    required this.onStart,
    required this.onSetReady,
  });

  final RoomData room;
  final String myUid;
  final bool isHost;
  final ValueChanged<String> onKick;
  final ValueChanged<BotDifficulty> onAddBot;
  final VoidCallback onStart;
  final ValueChanged<bool> onSetReady;

  @override
  Widget build(BuildContext context) {
    final me = room.playerByUid(myUid);
    final meReady = me?.ready ?? false;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'كود الدعوة: ${room.code}',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.tealDark,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                const Text(
                  'ابعت الكود لصحابك عشان يدخلوا. لازم 3 لاعبين على الأقل، '
                  'والبوتات تقدر تكمل العدد لحد 8.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                for (final p in room.players)
                  Card(
                    child: ListTile(
                      leading: MonkeyAvatar(quarters: 0, size: 40),
                      title: Text(
                        '${p.name}${p.uid == myUid ? ' (انت)' : ''}'
                        '${p.uid == room.hostUid ? ' 👑' : ''}',
                      ),
                      subtitle: Text(
                        p.isBot
                            ? 'بوت ${p.difficulty.label}'
                            : (p.ready ? 'جاهز ✅' : 'لسه مش جاهز'),
                      ),
                      trailing: isHost && p.uid != myUid
                          ? IconButton(
                              icon: const Icon(Icons.person_remove),
                              tooltip: p.isBot ? 'شيل البوت' : 'اطرد',
                              onPressed: () => onKick(p.uid),
                            )
                          : null,
                    ),
                  ),
                if (isHost) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final d in BotDifficulty.values)
                        OutlinedButton.icon(
                          onPressed: room.players.length >= 8
                              ? null
                              : () => onAddBot(d),
                          icon: const Icon(Icons.smart_toy),
                          label: Text('ضيف بوت ${d.label}'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        // زرار البدء/الجاهزية ثابت تحت دايمًا، مش تحت التمرير.
        if (isHost || me != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            decoration: BoxDecoration(
              color: AppColors.cream,
              border: Border(
                top: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
              ),
            ),
            child: isHost
                ? FilledButton.icon(
                    onPressed: room.players.length < 3 ? null : onStart,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('ابدأ الجيم'),
                  )
                : FilledButton.icon(
                    onPressed: () => onSetReady(!meReady),
                    icon: Icon(
                      meReady ? Icons.check_circle : Icons.hourglass_empty,
                    ),
                    label: Text(meReady ? 'أنا جاهز' : 'دوس لما تجهز'),
                  ),
          ),
      ],
    );
  }
}
