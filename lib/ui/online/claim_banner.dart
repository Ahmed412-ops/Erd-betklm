import 'package:material_ui/material_ui.dart';

import '../../online/room_logic.dart';
import '../app_theme.dart';
import '../widgets/common.dart';
import '../widgets/monkey_claim.dart';

// ---------- كارت ادعاء الوقعة: تصويت ثم نتيجة/عملة ----------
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
    // العملة ليها شاشتها الكاملة.
    if (claim.phase == TrapClaimPhase.coinFlip) return const SizedBox.shrink();
    final monkeyName = room.playerByUid(claim.monkeyUid)?.name ?? 'القرد';
    final replierName = room.playerByUid(claim.replierUid)?.name ?? 'لاعب';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
      child: CreamCard(
        borderColor: AppColors.outline,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: claim.phase == TrapClaimPhase.voting
              ? _voting(claim, monkeyName, replierName)
              : _result(claim, monkeyName, replierName),
        ),
      ),
    );
  }

  List<Widget> _voting(TrapClaim claim, String monkeyName, String replierName) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final secondsLeft = ((claim.expiresMs - now) / 1000).ceil().clamp(0, 99);
    final iAmWitness = claim.witnessUids.contains(myUid);
    final iVoted = claim.votes.containsKey(myUid);
    final voted = claim.votes.length;
    final total = claim.witnessUids.length;
    return [
      _Header(
        title: 'الشهود بيصوّتوا',
        // الصفر العربي (٠) شبه النقطة، فبيستخبى.
        pill: secondsLeft == 0
            ? 'المؤقت واقف'
            : '${arNum(secondsLeft)} ث · المؤقت واقف',
      ),
      const SizedBox(height: 8),
      Text(
        '$monkeyName بيقول إن $replierName رد عليه بالمايك. الأغلبية تحسم.',
        style: const TextStyle(
          color: AppColors.inkSoft,
          fontSize: 15,
          height: 1.5,
        ),
      ),
      const SizedBox(height: 8),
      // عدد اللي صوّتوا بس: كام نعم وكام لا بيظهر بعد التصويت،
      // عشان محدش يتأثر بصوت غيره.
      Row(
        spacing: 10,
        children: [
          Text(
            voted == 0
                ? 'لسه محدش صوّت'
                : 'صوّت ${arNum(voted)} من ${arNum(total)}',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          Expanded(
            child: _Bar(
              segments: [
                (voted, AppColors.brown),
                (total - voted, AppColors.leaf),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (iAmWitness && !iVoted)
        MonkeyClaimAnswerButtons(
          onYes: () => onVote(true),
          onNo: () => onVote(false),
        )
      else if (myUid == claim.replierUid)
        const _Status(Icons.visibility_rounded, 'التصويت شغال عليك')
      else if (myUid == claim.monkeyUid)
        const _Status(Icons.hourglass_top_rounded, 'مستني نتيجة التصويت...')
      else
        const _Status(Icons.check_rounded, 'صوّتت خلاص'),
    ];
  }

  List<Widget> _result(TrapClaim claim, String monkeyName, String replierName) {
    final accepted = claim.outcome ?? false;
    final yes = claim.yesCount;
    final no = claim.noCount;
    final accent = accepted ? AppColors.green : AppColors.coral;
    String count(int n) => n == 0 ? 'صفر' : arNum(n);
    const countStyle = TextStyle(fontSize: 15, fontWeight: FontWeight.w800);
    return [
      const _Header(title: 'نتيجة التصويت', pill: 'المؤقت واقف'),
      const SizedBox(height: 12),
      Row(
        spacing: 10,
        children: [
          Text(
            'نعم ${count(yes)}',
            style: countStyle.copyWith(color: AppColors.green),
          ),
          Expanded(
            child: _Bar(
              segments: [(yes, AppColors.green), (no, AppColors.coral)],
            ),
          ),
          Text(
            'لا ${count(no)}',
            style: countStyle.copyWith(color: AppColors.coralDark),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        spacing: 12,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              accepted ? Icons.check_rounded : Icons.close_rounded,
              color: contentOn(accent),
            ),
          ),
          Expanded(
            child: Text(
              accepted
                  ? 'الوقعة اتحسبت! $monkeyName راجع مكان $replierName.'
                  : 'الادعاء ما عدّاش، والجيم هيكمل من حيث وقف.',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.pill});

  final String title;
  final String pill;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                height: 1.4,
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.yellow,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            pill,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

/// شريط رفيع مقسوم على قد الأعداد، والأول على اليمين.
class _Bar extends StatelessWidget {
  const _Bar({required this.segments});

  final List<(int, Color)> segments;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 10,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.leaf,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (count, color) in segments)
            if (count > 0)
              Expanded(
                flex: count,
                child: ColoredBox(color: color),
              ),
        ],
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 8,
      children: [
        Icon(icon, size: 20, color: AppColors.inkSoft),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}
