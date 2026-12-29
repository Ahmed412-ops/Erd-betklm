import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

/// نسبة التباين بين لونين (WCAG).
double _contrast(Color a, Color b) {
  final la = a.computeLuminance() + 0.05;
  final lb = b.computeLuminance() + 0.05;
  return la > lb ? la / lb : lb / la;
}

/// يغمّق [color] بالتدريج لحد ما يبقى مقروء كنص على [background].
Color readableOn(Color color, Color background) {
  for (var i = 0; i < 10; i++) {
    final candidate = Color.lerp(color, AppColors.ink, i / 10)!;
    if (_contrast(candidate, background) >= 4.5) return candidate;
  }
  return AppColors.ink;
}

/// لون المحتوى فوق خلفية ملوّنة: الأصفر أو الغامق، أيهم أوضح.
Color contentOn(Color background) =>
    _contrast(AppColors.yellow, background) >=
        _contrast(AppColors.ink, background)
    ? AppColors.yellow
    : AppColors.ink;

/// أيقونة ونص في النص، بيصغروا سوا بدل ما يكسروا الزرار.
class _ButtonContent extends StatelessWidget {
  const _ButtonContent({
    required this.label,
    required this.icon,
    required this.color,
    required this.fontSize,
  });

  final String label;
  final IconData? icon;
  final Color color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            if (icon != null) Icon(icon, size: fontSize * 1.3, color: color),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// وش بارز بحافة غامقة تحته، بينزل عليها وقت الضغط.
/// أساس [ChunkyButton] ومفاتيح الكيبورد. [height] شامل الحافة.
class RaisedFace extends StatefulWidget {
  const RaisedFace({
    super.key,
    required this.child,
    required this.height,
    required this.color,
    required this.edgeColor,
    required this.onTap,
    this.edge = AppDims.buttonEdge,
    this.radius = AppDims.buttonRadius,
  });

  final Widget child;
  final double height;
  final Color color;
  final Color edgeColor;
  final VoidCallback? onTap;
  final double edge;
  final double radius;

  @override
  State<RaisedFace> createState() => _RaisedFaceState();
}

class _RaisedFaceState extends State<RaisedFace> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final edge = widget.edge;
    final down = _pressed && widget.onTap != null;
    final radius = BorderRadius.circular(widget.radius);
    return Semantics(
      container: true,
      button: true,
      enabled: widget.onTap != null,
      child: Listener(
        onPointerDown: (_) => _setPressed(true),
        onPointerUp: (_) => _setPressed(false),
        onPointerCancel: (_) => _setPressed(false),
        child: SizedBox(
          height: widget.height,
          child: Stack(
            children: [
              Positioned.fill(
                top: edge,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.edgeColor,
                    borderRadius: radius,
                  ),
                ),
              ),
              AnimatedPadding(
                duration: const Duration(milliseconds: 60),
                padding: EdgeInsets.only(
                  top: down ? edge : 0,
                  bottom: down ? 0 : edge,
                ),
                child: Material(
                  color: widget.color,
                  borderRadius: radius,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: widget.onTap,
                    child: Center(child: widget.child),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ستايل الزرار البارز.
enum ChunkyStyle {
  /// بني بنص أصفر: الفعل الأساسي.
  primary(AppColors.brown, AppColors.brownEdge, AppColors.yellow),

  /// مرجاني بنص غامق: زرار «أشك!».
  danger(AppColors.coral, AppColors.coralEdge, AppColors.ink);

  const ChunkyStyle(this.face, this.edge, this.content);

  final Color face;
  final Color edge;
  final Color content;
}

/// الزرار البارز الأساسي. بياخد عرض المكان المتاح كله.
class ChunkyButton extends StatelessWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.style = ChunkyStyle.primary,
    this.fontSize = 20,
    this.height = 60,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final ChunkyStyle style;
  final double fontSize;
  final double height;

  /// المقفول باهت ومن غير حافة، فمش شبه زرار ينفع يتداس.
  static const _disabledFace = Color(0xFFEDBB4A);
  static const _disabledContent = Color(0xFF8A6420);

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return RaisedFace(
      height: height,
      color: enabled ? style.face : _disabledFace,
      edgeColor: enabled ? style.edge : Colors.transparent,
      onTap: onPressed,
      child: _ButtonContent(
        label: label,
        icon: icon,
        color: enabled ? style.content : _disabledContent,
        fontSize: fontSize,
      ),
    );
  }
}

/// حدود متقطعة بحواف مدورة.
class DashedBorderPainter extends CustomPainter {
  const DashedBorderPainter({
    required this.color,
    required this.radius,
    this.strokeWidth = AppDims.borderWidth,
    this.dash = 7,
    this.gap = 5,
  });

  final Color color;
  final double radius;
  final double strokeWidth;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(strokeWidth / 2),
          Radius.circular(radius),
        ),
      );
    for (final metric in path.computeMetrics()) {
      // نظبط الفراغ عشان آخر شرطة ما تلزقش في الأولى.
      final count = (metric.length / (dash + gap)).floor().clamp(1, 999);
      final step = metric.length / count;
      for (var i = 0; i < count; i++) {
        final start = i * step;
        canvas.drawPath(
          metric.extractPath(start, start + step * dash / (dash + gap)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.strokeWidth != strokeWidth ||
      old.dash != dash ||
      old.gap != gap;
}

/// زرار ثانوي مسطح: بحدود، أو متقطع (ضيف لاعب)، أو مليان بلون
/// ([background]) زي زراير التصويت.
class OutlineButton2 extends StatelessWidget {
  const OutlineButton2({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color = AppColors.ink,
    this.borderColor = AppColors.outline,
    this.background,
    this.dashed = false,
    this.height = 52,
    this.fontSize = 17,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color color;
  final Color borderColor;
  final Color? background;
  final bool dashed;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppDims.buttonRadius);
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      child: Opacity(
        opacity: onPressed == null ? 0.45 : 1,
        child: SizedBox(
          height: height,
          child: CustomPaint(
            foregroundPainter: dashed
                ? DashedBorderPainter(
                    color: borderColor,
                    radius: AppDims.buttonRadius,
                  )
                : null,
            child: Material(
              color: background ?? Colors.transparent,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: dashed
                    ? BorderSide.none
                    : BorderSide(
                        color: borderColor,
                        width: AppDims.borderWidth,
                      ),
              ),
              child: InkWell(
                onTap: onPressed,
                child: Center(
                  child: _ButtonContent(
                    label: label,
                    icon: icon,
                    color: color,
                    fontSize: fontSize,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// اختيار من مجموعة (مستوى البوتات، وقت الدور).
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: SizedBox(
        height: 46,
        child: Material(
          color: selected ? AppColors.brown : Colors.transparent,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: selected ? AppColors.brown : AppColors.outline,
              width: AppDims.borderWidth,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: selected ? AppColors.yellow : AppColors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// زرار أيقونة مربع كريمي (رجوع، قفل، صوت).
class SquareIconButton extends StatelessWidget {
  const SquareIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        container: true,
        button: true,
        enabled: onPressed != null,
        label: tooltip,
        child: SizedBox.square(
          dimension: 46,
          child: Material(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: Icon(
                icon,
                size: 28,
                color: onPressed == null ? AppColors.outline : AppColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// راس الشاشة: رجوع على اليمين، عنوان، وحاجة اختيارية في الآخر.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    required this.onBack,
    this.trailing,
  });

  final String title;

  /// null = من غير زرار رجوع.
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 12,
      children: [
        if (onBack != null)
          SquareIconButton(
            // الأيقونة بتتعكس لوحدها في RTL فالسهم بيبص لليمين.
            icon: Icons.chevron_left_rounded,
            onPressed: onBack,
            tooltip: 'رجوع',
          ),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: displayStyle(28),
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// بادج صغير: «بشر» / «جاهز» / «بوت». النص بيتغمّق لوحده لو
/// اللون باهت على الكريمي.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    this.color = AppColors.inkSoft,
    this.filled = false,
  });

  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final readable = readableOn(color, AppColors.cream);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      decoration: BoxDecoration(
        color: filled ? color : null,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: filled ? color : readable, width: 1.5),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: filled ? contentOn(color) : readable,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// كارت كريمي، بحدود اختيارية وينفع يتداس.
class CreamCard extends StatelessWidget {
  const CreamCard({
    super.key,
    required this.child,
    this.borderColor,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Material(
      color: AppColors.cream,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDims.cardRadius),
        side: borderColor == null
            ? BorderSide.none
            : BorderSide(color: borderColor!, width: AppDims.borderWidth),
      ),
      child: onTap == null
          ? content
          : Semantics(
              container: true,
              button: true,
              child: InkWell(onTap: onTap, child: content),
            ),
    );
  }
}

/// خلفية صفرا بأوراق موز باهتة (الشاشة الرئيسية).
class LeafBackground extends StatelessWidget {
  const LeafBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.yellow,
      child: CustomPaint(painter: const _LeafPainter(), child: child),
    );
  }
}

class _LeafPainter extends CustomPainter {
  const _LeafPainter();

  /// ورقة أفقية طولها [length] وعرضها [width] حوالين الصفر.
  void _leaf(
    Canvas canvas,
    Offset center,
    double angle,
    double length,
    double width, {
    bool midrib = true,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final half = length / 2;
    canvas.drawPath(
      Path()
        ..moveTo(-half, 0)
        ..cubicTo(-half / 2, -width * .67, half / 2, -width * .67, half, 0)
        ..cubicTo(half / 2, width * .67, -half / 2, width * .67, -half, 0),
      Paint()..color = AppColors.leaf,
    );
    if (midrib) {
      canvas.drawLine(
        Offset(-half, 0),
        Offset(half * .86, 0),
        Paint()
          ..color = AppColors.gold
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _leaf(canvas, const Offset(50, 48), -0.83, 290, 100);
    _leaf(
      canvas,
      Offset(size.width - 25, size.height * .755),
      0.76,
      260,
      90,
      midrib: false,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LeafPainter old) => false;
}
