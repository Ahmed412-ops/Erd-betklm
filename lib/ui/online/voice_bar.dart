import 'package:material_ui/material_ui.dart';

import '../../online/room_logic.dart';
import '../../online/voice_service.dart';
import '../app_theme.dart';

// ---------- الصوت والشهادة ----------
class VoiceBar extends StatelessWidget {
  const VoiceBar({
    super.key,
    required this.room,
    required this.voice,
    required this.onStart,
    required this.onToggleMute,
  });

  final RoomData room;
  final VoiceState voice;
  final VoidCallback onStart;
  final VoidCallback onToggleMute;

  @override
  Widget build(BuildContext context) {
    final humans = room.players.where((p) => !p.isBot && !p.left).length;
    final speakingNames = [
      for (final p in room.players)
        if (voice.speakingUids.contains(p.uid)) p.name,
    ];
    final (icon, label, action) = switch (voice.status) {
      VoiceStatus.off => (
        Icons.mic_off,
        'الصوت مقفول — دوس تفتح المايك',
        onStart,
      ),
      VoiceStatus.starting => (Icons.mic, 'بيجهز الصوت...', null),
      VoiceStatus.on => (
        voice.muted ? Icons.mic_off : Icons.mic,
        voice.muted
            ? 'المايك مكتوم — دوس تتكلم'
            : 'المايك مفتوح (${voice.connectedUids.length}/${humans - 1} متصل)',
        onToggleMute,
      ),
      VoiceStatus.listenOnly => (
        Icons.hearing,
        'بتسمع بس (إذن المايك مرفوض) — دوس تحاول تاني',
        onStart,
      ),
      VoiceStatus.failed => (
        Icons.mic_off,
        'الصوت مش شغال عندك، اللعب مكمل — دوس تحاول تاني',
        onStart,
      ),
    };
    return Container(
      color: AppColors.tealDark.withValues(alpha: 0.08),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          IconButton.filledTonal(
            onPressed: action,
            icon: Icon(icon),
            tooltip: label,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              speakingNames.isEmpty
                  ? label
                  : '🎙️ بيتكلم دلوقتي: ${speakingNames.join('، ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
