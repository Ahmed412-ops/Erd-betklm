import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'widgets/common.dart';

/// عرض الحروف المبنية من الكلمة: أول حرف على اليمين والحروف
/// الجديدة تتضاف على شماله، فالكلمة تتقرأ يمين لشمال طبيعي.
/// الاتجاه RTL صريح هنا مهما كان اتجاه الشاشة اللي حواليه.
///
/// الحروف دايمًا في صف واحد مهما طالت الكلمة (أطول صيغة لعب
/// 20 حرف): البلاطات والمسافات والخط بيصغروا تلقائيًا على قد
/// العرض المتاح بدل ما الحروف تكمل في صف تاني وتضيع من عين
/// اللاعبين. ارتفاع الصف بيقل بحد أدنى بس، فالكلمة كلها —
/// وآخر حرف مميز بالمرجاني — باينة بنظرة واحدة فوق الكيبورد
/// في المحلي والأونلاين.
///
/// [big] لشاشة الأونلاين: بلاطات أكبر في الحالة العادية.
/// [showNext] يضيف بلاطة «؟» متقطعة مكان الحرف الجاي.
/// [highlightLast] يلوّن آخر حرف (شاشة الشك بتقفله).
class LettersDisplay extends StatelessWidget {
  const LettersDisplay({
    super.key,
    required this.letters,
    this.big = false,
    this.showNext = false,
    this.highlightLast = true,
  });

  final String letters;
  final bool big;
  final bool showNext;
  final bool highlightLast;

  @override
  Widget build(BuildContext context) {
    final baseTileWidth = big ? 58.0 : 48.0;
    final baseTileHeight = big ? 68.0 : 56.0;
    final baseFontSize = big ? 34.0 : 28.0;

    if (letters.isEmpty) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 12,
          children: [
            Flexible(
              child: Text(
                'ابدأ دولة بحرف...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: big ? 24 : 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.inkSoft,
                ),
              ),
            ),
            if (showNext)
              _nextTile(baseTileWidth, baseTileHeight, baseFontSize),
          ],
        ),
      );
    }
    final chars = letters.split('');

    return Directionality(
      textDirection: TextDirection.rtl,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = chars.length;
          // بلاطة «؟» بتاخد مكانها في حساب التصغير زي أي حرف.
          final slots = count + (showNext ? 1 : 0);
          // مسافات أضيق كل ما الكلمة تطول، عشان البلاطات تاخد
          // أكبر عرض ممكن بدل ما الفراغات تاكل الصف.
          final spacing = slots > 12 ? 2.0 : (slots > 8 ? 4.0 : 6.0);
          final available = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : baseTileWidth * slots + spacing * (slots - 1);
          final tileWidth = math.min(
            baseTileWidth,
            (available - spacing * (slots - 1)) / slots,
          );
          // الارتفاع ما ينهارش مع التصغير: حد أدنى 36 حتى في
          // أطول كلمة على أضيق موبايل، فالصف يفضل واضح.
          final tileHeight = (tileWidth * 1.18).clamp(36.0, baseTileHeight);
          final fontSize = (tileWidth * 0.66).clamp(10.0, baseFontSize);

          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: spacing,
            children: [
              for (var i = 0; i < count; i++)
                _letterTile(
                  i,
                  chars[i],
                  isLast: highlightLast && i == count - 1,
                  width: tileWidth,
                  height: tileHeight,
                  fontSize: fontSize,
                ),
              if (showNext) _nextTile(tileWidth, tileHeight, fontSize),
            ],
          );
        },
      ),
    );
  }

  static double _radius(double tileWidth) => math.min(14.0, tileWidth * 0.3);

  Widget _letterTile(
    int index,
    String letter, {
    required bool isLast,
    required double width,
    required double height,
    required double fontSize,
  }) {
    return Container(
      key: ValueKey('built-letter-$index'),
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isLast ? AppColors.coral : AppColors.ink,
        borderRadius: BorderRadius.circular(_radius(width)),
        // الحافة الغامقة ظل من غير تمويه، فمقاس البلاطة ثابت.
        boxShadow: [
          BoxShadow(
            color: isLast ? AppColors.coralEdge : AppColors.brownEdge,
            offset: Offset(0, math.min(4, width * 0.12)),
          ),
        ],
      ),
      child: Text(
        letter,
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: isLast ? AppColors.ink : AppColors.yellow,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      ),
    );
  }

  Widget _nextTile(double width, double height, double fontSize) {
    return CustomPaint(
      key: const ValueKey('next-letter'),
      painter: DashedBorderPainter(
        color: AppColors.outline,
        radius: _radius(width),
        dash: math.min(7, width * 0.2),
        gap: math.min(5, width * 0.15),
        strokeWidth: width < 24 ? 1.5 : AppDims.borderWidth,
      ),
      child: SizedBox(
        width: width,
        height: height,
        child: Center(
          child: Text(
            '؟',
            semanticsLabel: 'الحرف الجاي',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: AppColors.outline,
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}
