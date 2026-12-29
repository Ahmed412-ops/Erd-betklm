import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../engine/game_engine.dart';
import '../../online/room_logic.dart';
import '../app_theme.dart';
import '../share_text.dart';
import '../widgets/avatars.dart';
import '../widgets/common.dart';

/// ينسخ كود الغرفة ويقول للاعب إنه اتنسخ.
Future<void> copyRoomCode(BuildContext context, String code) async {
  await Clipboard.setData(ClipboardData(text: code));
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('الكود اتنسخ، ابعته لصحابك')));
  }
}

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
    required this.onLeave,
    this.voiceBar,
  });

  final RoomData room;
  final String myUid;
  final bool isHost;
  final ValueChanged<String> onKick;
  final ValueChanged<BotDifficulty> onAddBot;
  final VoidCallback onStart;
  final ValueChanged<bool> onSetReady;
  final VoidCallback onLeave;

  /// شريط الصوت، مكانه تحت كارت الكود.
  final Widget? voiceBar;

  Future<void> _share(BuildContext context) async {
    final shared = await shareText(
      'تعالى العب معانا «القرد بيتكلم»! كود الغرفة: ${room.code}',
    );
    if (!shared && context.mounted) await copyRoomCode(context, room.code);
  }

  @override
  Widget build(BuildContext context) {
    final me = room.playerByUid(myUid);
    final meReady = me?.ready ?? false;
    const side = AppDims.screenPadding;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(side, 8, side, 12),
          child: Row(
            spacing: 12,
            children: [
              SquareIconButton(
                icon: Icons.chevron_left_rounded,
                onPressed: onLeave,
                tooltip: 'اخرج من الغرفة',
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'غرفة أونلاين',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: displayStyle(28),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(side, 0, side, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _codeCard(context),
                if (voiceBar != null) ...[
                  const SizedBox(height: 16),
                  voiceBar!,
                ],
                const SizedBox(height: 18),
                Text(
                  'اللاعبين · ${arNum(room.players.length)}',
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                for (final (i, p) in room.players.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _playerRow(p, i),
                  ),
                if (isHost) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'ضيف بوت',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    spacing: 8,
                    children: [
                      for (final d in BotDifficulty.values)
                        Expanded(
                          child: OutlineButton2(
                            label: d.label,
                            dashed: true,
                            height: 46,
                            fontSize: 15,
                            onPressed: room.players.length >= 8
                                ? null
                                : () => onAddBot(d),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(side, 6, side, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'لازم ٣ لاعبين على الأقل · البوتات تقدر تكمل العدد',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.inkSoft, fontSize: 13),
              ),
              // زرار البدء/الجاهزية ثابت تحت دايمًا، مش تحت التمرير.
              if (isHost || me != null) ...[
                const SizedBox(height: 10),
                if (isHost)
                  ChunkyButton(
                    label: 'ابدأ الجيم',
                    onPressed: room.players.length < 3 ? null : onStart,
                  )
                else if (meReady)
                  OutlineButton2(
                    label: 'جاهز',
                    icon: Icons.check_rounded,
                    color: AppColors.green,
                    borderColor: AppColors.green,
                    height: 60,
                    fontSize: 20,
                    onPressed: () => onSetReady(!meReady),
                  )
                else
                  ChunkyButton(
                    label: 'دوس لما تجهز',
                    onPressed: () => onSetReady(!meReady),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _codeCard(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    const padding = EdgeInsets.symmetric(horizontal: 8);
    const text = TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 15,
      fontWeight: FontWeight.w800,
    );
    Widget label(String value) =>
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1));
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'كود الغرفة',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.cream,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              room.code,
              textDirection: TextDirection.ltr,
              maxLines: 1,
              style: displayStyle(
                46,
                color: AppColors.yellow,
              ).copyWith(letterSpacing: 8),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => copyRoomCode(context, room.code),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.yellow,
                    foregroundColor: AppColors.ink,
                    minimumSize: const Size(0, 46),
                    padding: padding,
                    shape: shape,
                    textStyle: text,
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: label('انسخ الكود'),
                ),
              ),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _share(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.yellow,
                    side: const BorderSide(
                      color: AppColors.yellow,
                      width: AppDims.borderWidth,
                    ),
                    minimumSize: const Size(0, 46),
                    padding: padding,
                    shape: shape,
                    textStyle: text,
                  ),
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: label('ابعته لصحابك'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _playerRow(RoomPlayer p, int index) {
    final sub = p.isBot
        ? 'بوت ${p.difficulty.label}'
        : [
            if (p.uid == myUid) 'انت',
            if (p.uid == room.hostUid) 'صاحب الغرفة',
          ].join(' · ');
    return CreamCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Row(
          spacing: 10,
          children: [
            LetterAvatar(name: p.name, colorIndex: index, size: 40),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      height: 1.4,
                    ),
                  ),
                  if (sub.isNotEmpty)
                    Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                ],
              ),
            ),
            if (p.isBot)
              const StatusPill(label: 'بوت', color: AppColors.violet)
            else if (p.ready)
              const StatusPill(label: 'جاهز', color: AppColors.green)
            else
              const StatusPill(label: 'لسه'),
            if (isHost && p.uid != myUid)
              IconButton(
                icon: const Icon(Icons.person_remove_rounded),
                color: AppColors.coralDark,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                tooltip: p.isBot ? 'شيل البوت' : 'اطرد',
                onPressed: () => onKick(p.uid),
              )
            // مكان فاضي عشان البادجات تفضل على خط واحد.
            else if (isHost)
              const SizedBox(width: 48),
          ],
        ),
      ),
    );
  }
}
