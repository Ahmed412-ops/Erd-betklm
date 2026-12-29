import 'package:material_ui/material_ui.dart';

import '../../online/room_logic.dart';

// ---------- بانر ادعاء الوقعة: تصويت ثم نتيجة/عملة ----------
class ClaimBanner extends StatelessWidget {
  const ClaimBanner({
    super.key,
    required this.room,
    required this.myUid,
    required this.onVote,
  });

  final RoomData room;
  final String myUid;
  final ValueChanged<bool> onVote;

  @override
  Widget build(BuildContext context) {
    final claim = room.trapClaim!;
    final monkeyName = room.playerByUid(claim.monkeyUid)?.name ?? 'القرد';
    final replierName = room.playerByUid(claim.replierUid)?.name ?? 'لاعب';
    final now = DateTime.now().millisecondsSinceEpoch;
    final counts = 'نعم: ${claim.yesCount} — لا: ${claim.noCount}';

    final (String text, List<Widget> actions) = switch (claim.phase) {
      TrapClaimPhase.voting => _votingBanner(
        claim,
        monkeyName,
        replierName,
        now,
      ),
      TrapClaimPhase.result => (
        (claim.outcome ?? false)
            ? 'نتيجة التصويت: $counts ✅ الوقعة اتحسبت! '
                  '$monkeyName راجع مكان $replierName.'
            : 'نتيجة التصويت: $counts ❌ الادعاء ما عدّاش، '
                  'والجيم هيكمل من حيث وقف.',
        [const Text('مؤقت الدور واقف')],
      ),
      TrapClaimPhase.coinFlip => ('', const <Widget>[]),
    };

    return MaterialBanner(
      backgroundColor: Colors.orange.shade100,
      leading: const Icon(Icons.gavel),
      content: Text(text),
      actions: actions,
    );
  }

  (String, List<Widget>) _votingBanner(
    TrapClaim claim,
    String monkeyName,
    String replierName,
    int now,
  ) {
    final iAmWitness = claim.witnessUids.contains(myUid);
    final iVoted = claim.votes.containsKey(myUid);
    final secondsLeft = ((claim.expiresMs - now) / 1000).ceil().clamp(0, 99);
    return (
      '🐒 $monkeyName بيقول إن $replierName رد عليه بالمايك! '
          'الشهود صوّتوا: ${claim.votes.length}/${claim.witnessUids.length} '
          '($secondsLeft ث) — الأغلبية تحسم ومؤقت الدور واقف.',
      [
        if (iAmWitness && !iVoted) ...[
          TextButton(
            onPressed: () => onVote(false),
            child: const Text('لا، ما ردش'),
          ),
          FilledButton(
            onPressed: () => onVote(true),
            child: const Text('أيوه، رد عليه'),
          ),
        ] else
          Text(
            myUid == claim.replierUid
                ? 'التصويت شغال عليك 👀'
                : myUid == claim.monkeyUid
                ? 'مستني نتيجة التصويت...'
                : 'صوّتت خلاص ✅',
          ),
      ],
    );
  }
}
