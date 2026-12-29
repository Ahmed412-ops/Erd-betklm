import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// صورة اللاعب والقرد بيترسم عليها ربع ربع:
/// كل ربع بيضيف قطاع بني على الوش لحد ما يبقى قرد كامل.
class MonkeyAvatar extends StatelessWidget {
  const MonkeyAvatar({
    super.key,
    required this.quarters,
    this.size = 56,
    this.isCurrent = false,
  });

  final int quarters;
  final double size;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: isCurrent ? AppColors.orange : Colors.transparent,
          width: 3,
        ),
      ),
      child: CustomPaint(painter: _MonkeyPainter(quarters)),
    );
  }
}

class _MonkeyPainter extends CustomPainter {
  _MonkeyPainter(this.quarters);
  final int quarters;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;
    final skin = Paint()..color = const Color(0xFFF5D7A1);
    final brown = Paint()..color = AppColors.monkeyFur;
    final dark = Paint()..color = AppColors.ink;

    // ودان
    canvas.drawCircle(
      Offset(center.dx - radius * 0.92, center.dy),
      radius * 0.34,
      brown,
    );
    canvas.drawCircle(
      Offset(center.dx + radius * 0.92, center.dy),
      radius * 0.34,
      brown,
    );
    // وش فاتح
    canvas.drawCircle(center, radius * 0.88, skin);
    // قطاعات القرد: ربع لكل نقطة، من فوق وباتجاه عقارب الساعة
    final rect = Rect.fromCircle(center: center, radius: radius * 0.88);
    for (var i = 0; i < quarters.clamp(0, 4); i++) {
      canvas.drawArc(
        rect,
        -pi / 2 + i * pi / 2,
        pi / 2,
        true,
        Paint()..color = AppColors.monkeyFur.withValues(alpha: 0.82),
      );
    }
    // عينين وبق
    final eyeY = center.dy - radius * 0.12;
    canvas.drawCircle(
      Offset(center.dx - radius * 0.32, eyeY),
      radius * 0.10,
      dark,
    );
    canvas.drawCircle(
      Offset(center.dx + radius * 0.32, eyeY),
      radius * 0.10,
      dark,
    );
    final mouth = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.09
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + radius * 0.22),
        width: radius * 0.9,
        height: radius * 0.7,
      ),
      0.25,
      pi - 0.5,
      false,
      mouth,
    );
  }

  @override
  bool shouldRepaint(_MonkeyPainter old) => old.quarters != quarters;
}

/// أربع نقط بتوضح الأرباع نصيًا كمان.
class QuarterDots extends StatelessWidget {
  const QuarterDots({super.key, required this.quarters});
  final int quarters;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 4; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1.5),
            child: Icon(
              Icons.circle,
              size: 10,
              color: i < quarters
                  ? AppColors.monkeyFur
                  : AppColors.monkeyFur.withValues(alpha: 0.22),
            ),
          ),
      ],
    );
  }
}
