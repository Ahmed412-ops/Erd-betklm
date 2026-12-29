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
    final (icon, label, button, action) = switch (voice.status) {
      VoiceStatus.off => (Icons.mic_off, 'الصوت مقفول', 'افتح', onStart),
      VoiceStatus.starting => (Icons.mic, 'بيجهز الصوت...', null, null),
      VoiceStatus.on => (
        voice.muted ? Icons.mic_off : Icons.mic,
        voice.muted
            ? 'المايك مكتوم'
            : 'المايك مفتوح · ${arCount(voice.connectedUids.length)} من '
                  '${arCount(humans - 1)} متصلين',
        voice.muted ? 'اتكلم' : 'اكتم',
        onToggleMute,
      ),
      VoiceStatus.listenOnly => (
        Icons.hearing,
        'بتسمع بس · إذن المايك مرفوض',
        'حاول تاني',
        onStart,
      ),
      VoiceStatus.failed => (
        Icons.mic_off,
        'الصوت مش شغال عندك، واللعب مكمل',
        'حاول تاني',
        onStart,
      ),
    };
    final on = voice.status == VoiceStatus.on;
    final accent = on ? AppColors.green : AppColors.inkSoft;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(AppDims.cardRadius),
        border: Border.all(
          color: on ? AppColors.green : AppColors.outline,
          width: AppDims.borderWidth,
        ),
      ),
      child: Row(
        spacing: 10,
        children: [
          Icon(icon, color: accent, size: 24),
          Expanded(
            child: Text(
              speakingNames.isEmpty
                  ? label
                  : 'بيتكلم دلوقتي: ${speakingNames.join('، ')}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
          ),
          if (button != null)
            FilledButton(
              onPressed: action,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.yellow,
                foregroundColor: AppColors.ink,
                minimumSize: const Size(56, 40),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontFamily: AppFonts.body,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(button),
            ),
        ],
      ),
    );
  }
}
