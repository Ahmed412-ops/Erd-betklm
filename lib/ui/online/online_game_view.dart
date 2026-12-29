import 'package:material_ui/material_ui.dart';

import '../../engine/game_engine.dart';
import '../../engine/normalize.dart';
import '../../online/room_logic.dart';
import '../app_theme.dart';
import '../letters_display.dart';
import '../monkey_avatar.dart';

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

  @override
  Widget build(BuildContext context) {
    final myIndex = room.indexOfUid(myUid);
    final inChallenge = engine.phase == GamePhase.challenge;
    final myTurn = !inChallenge && engine.current.id == myIndex;
    final iAmChallenged = inChallenge && engine.challengedId == myIndex;
    final now = DateTime.now().millisecondsSinceEpoch;
    final remainingMs = room.trapClaim != null
        ? room.trapClaim!.remainingMs
        : (room.deadlineMs - now).clamp(0, 1 << 31);
    final totalMs =
        (inChallenge ? engine.challengeSeconds : engine.turnSeconds) * 1000;

    return Column(
      children: [
        _playersStrip(room, engine),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              const Icon(Icons.timer, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: LinearProgressIndicator(
                  value: (remainingMs / totalMs).clamp(0.0, 1.0),
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(8),
                  color: remainingMs <= 3000 ? Colors.red : AppColors.teal,
                  backgroundColor: AppColors.teal.withValues(alpha: 0.15),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(remainingMs / 1000).ceil()} ث',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          inChallenge
              ? '${engine.players[engine.challengerId!].name} شك في '
                    '${engine.players[engine.challengedId!].name}!'
              : myTurn
              ? 'الدور عليك!'
              : 'الدور على ${engine.current.name}',
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
        ),
        // حروف الكلمة ثابتة فوق الكيبورد على طول، بره أي تمرير،
        // فما تتغطاش ولا تتقص في أي حالة (دوري/دور غيري/تحدي/شهادة).
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.tealDark.withValues(alpha: 0.15),
            ),
          ),
          child: _lettersDisplay(engine.letters),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _lastEventText(room, engine),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                if (myIndex >= 0 &&
                    engine.players[myIndex].isFullMonkey &&
                    !inChallenge &&
                    room.trapClaim == null) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: onClaimTrap,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.deepOrange.shade700,
                    ),
                    icon: const Icon(Icons.record_voice_over),
                    label: const Text('وقعته! رد عليا 🐒'),
                  ),
                ],
                if (inChallenge) ...[
                  const SizedBox(height: 16),
                  _challengePanel(room, engine, iAmChallenged),
                ],
              ],
            ),
          ),
        ),
        if (engine.fullMonkeys.isNotEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Text(
              '🐒 القرد الكامل بيتكلم... لو رديت عليه هيوقعك ويرجع مكانك!',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54, fontSize: 13),
            ),
          ),
        // أثناء تصويت الوقعة اللعب واقف، فالكيبورد يختفي
        // عشان سؤال التصويت وزراريه يبانوا بالكامل.
        if (!inChallenge && room.trapClaim == null)
          _keyboard(room, engine, myTurn),
      ],
    );
  }

  Widget _lastEventText(RoomData room, GameEngine engine) {
    final event = room.engineJson?['lastEvent'] as Map?;
    if (event == null) return const SizedBox.shrink();
    String nameOf(Object? id) =>
        id == null ? '' : engine.players[(id as num).toInt()].name;
    final text = switch (event['type']) {
      'countryClosed' =>
        '🎯 ${nameOf(event['actorId'])} قفّل «${event['country']}» '
            'و${nameOf(event['targetId'])} لبس ربع!',
      'timeout' => '⏰ وقت ${nameOf(event['actorId'])} خلص ولبس ربع!',
      'challengeAnswered' =>
        '😏 الشك كان غلط، الدولة كانت «${event['country']}» '
            'و${nameOf(event['targetId'])} لبس ربع!',
      'challengeFailed' =>
        '🕵️ الشك في محله، ${nameOf(event['targetId'])} لبس ربع!',
      'monkeyTrap' =>
        '🐒 ${nameOf(event['targetId'])} رد على القرد ${nameOf(event['actorId'])} '
            'فوقع ورجع القرد مكانه!',
      _ => '',
    };
    if (text.isEmpty) return const SizedBox.shrink();
    return Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(fontWeight: FontWeight.bold),
    );
  }

  Widget _playersStrip(RoomData room, GameEngine engine) {
    return SizedBox(
      height: 116,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: engine.players.length,
        itemBuilder: (context, i) {
          final p = engine.players[i];
          final rp = room.players[i];
          final isCurrent =
              engine.phase == GamePhase.playing && engine.current.id == p.id;
          return Container(
            width: 84,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: isCurrent
                  ? AppColors.orange.withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isCurrent ? AppColors.orange : Colors.transparent,
                width: 2,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Opacity(
                  opacity: p.isFullMonkey ? 0.55 : 1,
                  child: MonkeyAvatar(
                    quarters: p.quarters,
                    size: 44,
                    isCurrent: isCurrent,
                  ),
                ),
                Text(
                  '${speakingUids.contains(rp.uid) ? '🎙️ ' : ''}'
                  '${p.name}${rp.left ? ' 🚪' : ''}${p.isFullMonkey ? ' 🐒' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                QuarterDots(quarters: p.quarters),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _lettersDisplay(String letters) =>
      LettersDisplay(letters: letters, big: true);

  Widget _challengePanel(RoomData room, GameEngine engine, bool iAmChallenged) {
    final challenged = engine.players[engine.challengedId!];
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              'يا ${challenged.name}، قول دولة بتبدأ بـ«${engine.letters}» '
              'في ${engine.challengeSeconds} ثانية!',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            if (!iAmChallenged)
              const Text('مستنيين الرد... 🤔')
            else ...[
              TextField(
                controller: answerController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (v) => onSubmitAnswer(v),
                decoration: const InputDecoration(
                  labelText: 'اسم الدولة',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => onSubmitAnswer(answerController.text),
                      child: const Text('دي الدولة'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => onSubmitAnswer(null),
                      child: const Text('مش عارف'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _keyboard(RoomData room, GameEngine engine, bool myTurn) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.tealDark.withValues(alpha: 0.06),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: keyboardLetters.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.15,
            ),
            itemBuilder: (context, i) {
              final letter = keyboardLetters[i];
              return FilledButton(
                onPressed: myTurn ? () => onLetter(letter) : null,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.tealDark,
                  padding: EdgeInsets.zero,
                  textStyle: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                child: Text(letter),
              );
            },
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: myTurn && engine.canChallenge ? onChallenge : null,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade700,
              ),
              icon: const Icon(Icons.search),
              label: const Text('أشك!'),
            ),
          ),
        ],
      ),
    );
  }
}
