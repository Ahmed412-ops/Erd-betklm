import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// عرض الحروف المبنية من الكلمة: أول حرف على اليمين والحروف
/// الجديدة تتضاف على شماله، فالكلمة تتقرأ يمين لشمال طبيعي.
/// الاتجاه RTL صريح هنا مهما كان اتجاه الشاشة اللي حواليه.
class LettersDisplay extends StatelessWidget {
  const LettersDisplay({super.key, required this.letters});

  final String letters;

  @override
  Widget build(BuildContext context) {
    if (letters.isEmpty) {
      return const Text(
        'ابدأ دولة بحرف...',
        style: TextStyle(fontSize: 22, color: Colors.black45),
      );
    }
    final chars = letters.split('');
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        children: [
          for (var i = 0; i < chars.length; i++)
            Container(
              key: ValueKey('built-letter-$i'),
              width: 48,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i == chars.length - 1
                    ? AppColors.orange
                    : AppColors.tealDark,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                chars[i],
                style: const TextStyle(
                  color: AppColors.cream,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
