import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// عرض الحروف المبنية من الكلمة: أول حرف على اليمين والحروف
/// الجديدة تتضاف على شماله، فالكلمة تتقرأ يمين لشمال طبيعي.
/// الاتجاه RTL صريح هنا مهما كان اتجاه الشاشة اللي حواليه.
///
/// الحروف دايمًا في صف واحد مهما طالت الكلمة (أطول صيغة لعب
/// 20 حرف): البلاطات والمسافات والخط بيصغروا تلقائيًا على قد
/// العرض المتاح بدل ما الحروف تكمل في صف تاني وتضيع من عين
/// اللاعبين. ارتفاع الصف بيقل بحد أدنى بس، فالكلمة كلها —
/// وآخر حرف مميز بالبرتقالي — باينة بنظرة واحدة فوق الكيبورد
/// في المحلي والأونلاين.
///
/// [big] لشاشة الأونلاين: بلاطات أكبر في الحالة العادية.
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
        style: TextStyle(
          fontSize: big ? 26 : 22,
          color: AppColors.inkSoft,
          fontWeight: FontWeight.w900,
        ),
      );
    }
    final chars = letters.split('');
    final baseTileWidth = big ? 58.0 : 48.0;
    final baseTileHeight = big ? 68.0 : 56.0;
    final baseFontSize = big ? 34.0 : 28.0;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = chars.length;
          // مسافات أضيق كل ما الكلمة تطول، عشان البلاطات تاخد
          // أكبر عرض ممكن بدل ما الفراغات تاكل الصف.
          final spacing = count > 12 ? 2.0 : (count > 8 ? 4.0 : 6.0);
          final available = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : baseTileWidth * count + spacing * (count - 1);
          final tileWidth = math.min(
            baseTileWidth,
            (available - spacing * (count - 1)) / count,
          );
          // الارتفاع ما ينهارش مع التصغير: حد أدنى 36 حتى في
          // أطول كلمة على أضيق موبايل، فالصف يفضل واضح.
          final tileHeight = (tileWidth * 1.18).clamp(36.0, baseTileHeight);
          final fontSize = (tileWidth * 0.66).clamp(10.0, baseFontSize);
          final radius = math.min(12.0, tileWidth * 0.3);

          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: spacing,
            children: [
              for (var i = 0; i < count; i++)
                Container(
                  key: ValueKey('built-letter-$i'),
                  width: tileWidth,
                  height: tileHeight,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == count - 1
                        ? AppColors.mustard
                        : AppColors.creamCard,
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      color: AppColors.ink,
                      width: tileWidth > 26 ? 3 : 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.ink,
                        offset: Offset(0, tileWidth > 26 ? 4 : 2),
                      ),
                    ],
                  ),
                  child: Text(
                    chars[i],
                    maxLines: 1,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: fontSize,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
