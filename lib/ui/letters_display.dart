import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// عرض الحروف المبنية من الكلمة: أول حرف على اليمين والحروف
/// الجديدة تتضاف على شماله، فالكلمة تتقرأ يمين لشمال طبيعي.
/// الاتجاه RTL صريح هنا مهما كان اتجاه الشاشة اللي حواليه.
///
/// [big] لشاشة الأونلاين: بلاطات أكبر في صف واحد بيتصغر تلقائيًا
/// لو الكلمة طويلة، فالحروف كلها تبان واضحة فوق الكيبورد دايمًا.
class LettersDisplay extends StatelessWidget {
  const LettersDisplay({super.key, required this.letters, this.big = false});

  final String letters;
  final bool big;

  @override
  Widget build(BuildContext context) {
    if (letters.isEmpty) {
      return Text(
        'ابدأ دولة بحرف...',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: big ? 26 : 22, color: Colors.black45),
      );
    }
    final chars = letters.split('');
    final tiles = [
      for (var i = 0; i < chars.length; i++)
        Container(
          key: ValueKey('built-letter-$i'),
          width: big ? 58 : 48,
          height: big ? 68 : 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: i == chars.length - 1
                ? AppColors.orange
                : AppColors.tealDark,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            chars[i],
            style: TextStyle(
              color: AppColors.cream,
              fontSize: big ? 34 : 28,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
    ];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: big
          ? FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: tiles,
              ),
            )
          : Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              children: tiles,
            ),
    );
  }
}
