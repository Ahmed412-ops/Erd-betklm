import 'package:material_ui/material_ui.dart';

import '../../data/countries_data.dart';
import '../../engine/game_engine.dart';
import '../../online/room_logic.dart';
import '../app_theme.dart';
import '../letters_display.dart';
import '../widgets/avatars.dart';
import '../widgets/common.dart';
import '../widgets/game_widgets.dart';

// ---------- اللعب ----------
class OnlineGameView extends StatelessWidget {
  const OnlineGameView({
    super.key,
    required this.room,
    required this.engine,
    required this.myUid,
    required this.speakingUids,
    required this.answerController,
    required this.onClaimTrap,
    required this.onLetter,
    required this.onChallenge,
    required this.onSubmitAnswer,
  });

  final RoomData room;
  final GameEngine engine;
  final String myUid;
  final Set<String> speakingUids;
  final TextEditingController answerController;
  final VoidCallback onClaimTrap;
  final ValueChanged<String> onLetter;
  final VoidCallback onChallenge;
  final ValueChanged<String?> onSubmitAnswer;

  int get _myIndex => room.indexOfUid(myUid);
  bool get _inChallenge => engine.phase == GamePhase.challenge;
  bool get _myTurn => !_inChallenge && engine.current.id == _myIndex;
  bool get _iAmOut => _myIndex >= 0 && engine.players[_myIndex].isFullMonkey;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final remainingMs = room.trapClaim != null
        ? room.trapClaim!.remainingMs
        : (room.deadlineMs - now).clamp(0, 1 << 31);
    final totalMs =
        (_inChallenge ? engine.challengeSeconds : engine.turnSeconds) * 1000;
    final fraction = (remainingMs / totalMs).clamp(0.0, 1.0);
    final seconds = (remainingMs / 1000).ceil();

    return LayoutBuilder(
      builder: (context, constraints) => _inChallenge
          ? _challenge(constraints.maxHeight, fraction, seconds)
          : _playing(constraints.maxHeight, fraction, seconds),
    );
  }

  Widget _challenge(double height, double fraction, int seconds) {
    final canAnswer = engine.challengedId == _myIndex;
    return Column(
      children: [
        Expanded(
          child: ChallengePanel(
            challengerName: engine.players[engine.challengerId!].name,
            challengedName: engine.players[engine.challengedId!].name,
            letters: engine.letters,
            fraction: fraction,
            seconds: seconds,
            canAnswer: canAnswer,
            controller: answerController,
            onSubmit: onSubmitAnswer,
            onGiveUp: () => onSubmitAnswer(null),
          ),
        ),
        // التحذير ما ياخدش من مكان خانة الرد وزراريها.
        if (_showWarning && height >= (canAnswer ? 600 : 440))
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: _MonkeyWarning(),
          ),
      ],
    );
  }

  Widget _playing(double height, double fraction, int seconds) {
    // أثناء تصويت الوقعة اللعب واقف، فالكيبورد يختفي
    // عشان سؤال التصويت وزراريه يبانوا بالكامل.
    final paused = room.trapClaim != null;
    final compact = height < (paused ? 400 : (_iAmOut ? 560 : 690));
    return Column(
      children: [
        PlayersStrip(
          currentIndex: engine.currentIndex,
          tiles: [
            for (final (i, p) in engine.players.indexed)
              PlayerTile(
                name: p.name,
                quarters: p.quarters,
                colorIndex: i,
                isCurrent: engine.current.id == p.id,
                isFullMonkey: p.isFullMonkey,
                speaking: speakingUids.contains(room.players[i].uid),
                left: room.players[i].left,
              ),
          ],
        ),
        SizedBox(height: compact ? 6 : 16),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDims.screenPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // حروف الكلمة ثابتة فوق الكيبورد على طول، بره أي تمرير،
                // فما تتغطاش ولا تتقص في أي حالة (دوري/دور غيري/شهادة):
                // لو المكان ضاق الوسط كله بيصغر.
                Flexible(child: _middle(compact, fraction, seconds)),
                if (!paused && !_iAmOut) ...[
                  SizedBox(height: compact ? 6 : 18),
                  ChunkyButton(
                    label: 'أشك!',
                    icon: Icons.search_rounded,
                    style: ChunkyStyle.danger,
                    height: compact ? 48 : 60,
                    onPressed: _myTurn && engine.canChallenge
                        ? onChallenge
                        : null,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (!paused)
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppDims.screenPadding,
              compact ? 6 : 8,
              AppDims.screenPadding,
              4,
            ),
            // القرد الكامل مالوش دور، فمكان الكيبورد بيبقى للوقعة.
            child: _iAmOut
                ? _MonkeyPanel(onClaimTrap: onClaimTrap)
                : LetterKeyboard(enabled: _myTurn, onLetter: onLetter),
          ),
      ],
    );
  }

  /// كارت الدور والحروف وآخر حدث، بيصغروا سوا لو المكان ضاق.
  Widget _middle(bool compact, double fraction, int seconds) {
    final title = _myTurn ? 'الدور عليك!' : 'الدور على ${engine.current.name}';
    final lastPlayer = engine.lastPlayerId;
    final subtitle = room.trapClaim != null
        ? 'اللعب واقف لحد ما الوقعة تتحسم'
        : _myTurn
        ? (engine.canChallenge && lastPlayer != null
              ? 'زوّد حرف... أو اشك في ${engine.players[lastPlayer].name}'
              : 'ابدأ كلمة جديدة بأي حرف')
        : _iAmOut
        ? 'انت بره الأدوار، بس تقدر تتكلم'
        : 'استنى دورك';
    final event = _lastEvent();
    final gap = compact ? 6.0 : 14.0;
    return LayoutBuilder(
      builder: (context, constraints) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: constraints.maxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (compact)
                _SlimTurnCard(
                  title: title,
                  subtitle: subtitle,
                  fraction: fraction,
                  seconds: seconds,
                )
              else
                TurnCard(
                  title: title,
                  subtitle: subtitle,
                  fraction: fraction,
                  seconds: seconds,
                ),
              SizedBox(height: compact ? 6 : 24),
              LettersDisplay(
                letters: engine.letters,
                big: !compact,
                // الحدث بييجي مع كلمة فاضية، فعلى الشاشة القصيرة سطره
                // بياخد مكان بلاطة «؟» بدل ما الكل يصغر.
                showNext: !(compact && event != null),
              ),
              SizedBox(height: gap),
              if (event != null)
                _EventStrip(event: event, compact: compact)
              else if (!compact)
                Text(
                  _playedText(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              if (_showWarning) ...[
                SizedBox(height: compact ? 2 : 8),
                const _MonkeyWarning(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// التحذير للي لسه بيلعبوا؛ القرد نفسه عنده لوحته.
  bool get _showWarning => engine.fullMonkeys.isNotEmpty && !_iAmOut;

  String _playedText() {
    final last = engine.lastPlayerId;
    // الصفر العربي (٠) شبه النقطة، فبنكتبه كلام.
    final played = engine.usedCountries.isEmpty
        ? 'لسه مفيش دول اتلعبت'
        : 'دول اتلعبت ${arNum(engine.usedCountries.length)} '
              'من ${arNum(allCountries.length)}';
    return last == null || engine.letters.isEmpty
        ? played
        : 'آخر حرف «${engine.letters.characters.last}» من '
              '${engine.players[last].name} · $played';
  }

  ({String text, IconData icon, Color accent})? _lastEvent() {
    final event = room.engineJson?['lastEvent'] as Map?;
    if (event == null) return null;
    String nameOf(Object? id) =>
        id == null ? '' : engine.players[(id as num).toInt()].name;
    final actor = nameOf(event['actorId']);
    final target = nameOf(event['targetId']);
    return switch (event['type']) {
      'countryClosed' => (
        text: '$actor قفّل «${event['country']}» و$target لبس ربع!',
        icon: Icons.flag_rounded,
        accent: AppColors.coral,
      ),
      'timeout' => (
        text: 'وقت $actor خلص ولبس ربع!',
        icon: Icons.timer_rounded,
        accent: AppColors.coral,
      ),
      'challengeAnswered' => (
        text:
            'الشك كان غلط، الدولة كانت «${event['country']}» '
            'و$target لبس ربع!',
        icon: Icons.check_rounded,
        accent: AppColors.green,
      ),
      'challengeFailed' => (
        text: 'الشك في محله، $target لبس ربع!',
        icon: Icons.search_rounded,
        accent: AppColors.coral,
      ),
      'monkeyTrap' => (
        text: '$target رد على القرد $actor فوقع ورجع القرد مكانه!',
        icon: Icons.chat_bubble_rounded,
        accent: AppColors.green,
      ),
      _ => null,
    };
  }
}

/// [TurnCard] أرفع للشاشات القصيرة: راس الغرفة وشريط الصوت
/// واخدين من الطول.
class _SlimTurnCard extends StatelessWidget {
  const _SlimTurnCard({
    required this.title,
    required this.subtitle,
    required this.fraction,
    required this.seconds,
  });

  final String title;
  final String subtitle;
  final double fraction;
  final int seconds;

  @override
  Widget build(BuildContext context) {
    return CreamCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      child: Row(
        spacing: 12,
        children: [
          TimerRing(fraction: fraction, seconds: seconds, size: 42),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                  ),
                ),
                Text(
                  subtitle,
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
        ],
      ),
    );
  }
}

/// آخر حدث في الجيم، بأيقونة ولون إعلانات المحلي.
class _EventStrip extends StatelessWidget {
  const _EventStrip({required this.event, required this.compact});

  final ({String text, IconData icon, Color accent}) event;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final iconBox = compact ? 24.0 : 30.0;
    return CreamCard(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: compact ? 3 : 7),
      child: Row(
        spacing: 10,
        children: [
          Container(
            width: iconBox,
            height: iconBox,
            decoration: BoxDecoration(
              color: event.accent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              event.icon,
              size: iconBox * .65,
              color: contentOn(event.accent),
            ),
          ),
          Expanded(
            child: Text(
              event.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 13 : 14,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonkeyWarning extends StatelessWidget {
  const _MonkeyWarning();

  @override
  Widget build(BuildContext context) {
    return const FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        spacing: 6,
        children: [
          ExcludeSemantics(child: MonkeyFace(size: 22, talking: true)),
          Text(
            'القرد الكامل بيتكلم... لو رديت عليه هيوقعك ويرجع مكانك!',
            maxLines: 1,
            style: TextStyle(
              color: AppColors.inkSoft,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// مكان الكيبورد للقرد الكامل: راسه وزرار الوقعة.
class _MonkeyPanel extends StatelessWidget {
  const _MonkeyPanel({required this.onClaimTrap});

  final VoidCallback onClaimTrap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          spacing: 14,
          children: [
            const ExcludeSemantics(child: MonkeyBadge(size: 96, talking: true)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'انت بقيت قرد كامل',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1.4,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('القرد بيتكلم.', style: displayStyle(30)),
                  ),
                  const Text(
                    'استفزهم، ولو حد رد عليك ترجع اللعب',
                    style: TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ChunkyButton(
          label: 'وقعته! رد عليا',
          icon: Icons.chat_bubble_outline_rounded,
          onPressed: onClaimTrap,
        ),
      ],
    );
  }
}
