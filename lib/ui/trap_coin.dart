import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'widgets/avatars.dart';

/// مدة لف العملة نفسها جوه مرحلة العملة؛ الباقي لحظة استقرار
/// وعرض النتيجة قبل ما تتطبق ويتكشف البورد.
const trapCoinSpinMs = 3200;

/// زاوية العملة وهي بتتقلب في الهوا حوالين محور أفقي (rotateX):
/// حوالي 6 لفات كاملة بتتباطأ تدريجيًا وتستقر على الوش المحسوم،
/// قرد لو عدد أنصاف اللفات زوجي وموزة لو فردي.
double trapCoinTossAngle(double spinT, bool resultMonkey) {
  final t = spinT.clamp(0.0, 1.0).toDouble();
  final halfTurns = 12 + (resultMonkey ? 0 : 1);
  final eased = 1 - pow(1 - t, 3).toDouble();
  return eased * halfTurns * pi;
}

/// ارتفاع العملة في القذفة: صفر عند الانطلاق والاستقرار
/// وواحد عند أعلى نقطة في نص اللف، فتطلع وتنزل زي قذفة حقيقية.
double trapCoinLiftFactor(double spinT) =>
    sin(spinT.clamp(0.0, 1.0).toDouble() * pi);

/// الوش الظاهر عند زاوية معينة من القلب الأفقي.
bool trapCoinFaceMonkey(double angle) => cos(angle) >= 0;

const _rimDark = Color(0xFF9A6206);
const _rim = Color(0xFFC98A06);
const _rimLight = Color(0xFFFFDD75);
const _cardBorder = Color(0xFF6B4715);

/// عملة التعادل على الشاشة كاملة عند الكل: خلفية غامقة بتغطي
/// البورد، والعملة الدهبية القرد بيحدفها وبتتقلب حوالين محورها
/// الأفقي، وتقع على الوش المحسوم في حالة الغرفة: قرد يعني القرد
/// يرجع يلعب، وموزة يعني ما يرجعش، من غير اختيار للمدعي. اللي
/// يدخل متأخر أو يعمل refresh يشوف الأنيميشن بيكمل من حيث وصل
/// عند الكل.
class TrapCoinOverlay extends StatefulWidget {
  const TrapCoinOverlay({
    super.key,
    required this.resultMonkey,
    required this.yesCount,
    required this.noCount,
    required this.phaseExpiresMs,
    required this.totalMs,
    this.debugElapsedMs,
    this.monkeyName,
    this.replierName,
  });

  /// الوش اللي العملة هتقع عليه: true قرد، false موزة.
  final bool resultMonkey;
  final int yesCount;
  final int noCount;

  /// نهاية مرحلة العملة (epoch ms) ومدتها الكلية، عشان الأنيميشن
  /// يبقى متزامن تقريبًا على كل الشاشات مهما دخلت متأخر.
  final int phaseExpiresMs;
  final int totalMs;

  /// للقطات الاختبار بس: تثبيت الأنيميشن عند لحظة معينة.
  final int? debugElapsedMs;

  /// أسامي القرد واللي رد عليه لنص النتيجة (اختيارية).
  final String? monkeyName;
  final String? replierName;

  @override
  State<TrapCoinOverlay> createState() => _TrapCoinOverlayState();
}

class _TrapCoinOverlayState extends State<TrapCoinOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final int _startElapsedMs;
  late final ValueNotifier<bool> _settled;

  int get _elapsedMs {
    final elapsed =
        widget.debugElapsedMs ??
        _startElapsedMs +
            (_controller.value * (widget.totalMs - _startElapsedMs)).round();
    return elapsed.clamp(0, widget.totalMs);
  }

  void _syncSettled() => _settled.value = _elapsedMs >= trapCoinSpinMs;

  @override
  void initState() {
    super.initState();
    final remaining =
        widget.phaseExpiresMs - DateTime.now().millisecondsSinceEpoch;
    _startElapsedMs =
        widget.debugElapsedMs ??
        (widget.totalMs - remaining).clamp(0, widget.totalMs);
    final leftMs = widget.totalMs - _startElapsedMs;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: leftMs <= 0 ? 1 : leftMs),
      // ده توقيت متزامن مش زخرفة: «تقليل الحركة» ما يسرّعوش.
      animationBehavior: AnimationBehavior.preserve,
    );
    _settled = ValueNotifier(_elapsedMs >= trapCoinSpinMs);
    _controller.addListener(_syncSettled);
    if (widget.debugElapsedMs == null) _controller.forward();
  }

  @override
  void didUpdateWidget(TrapCoinOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSettled();
  }

  @override
  void dispose() {
    _controller.dispose();
    _settled.dispose();
    super.dispose();
  }

  /// ظهور تدريجي لأول 350ms.
  Widget _fadeIn(Widget child) => AnimatedBuilder(
    animation: _controller,
    child: child,
    builder: (context, child) =>
        Opacity(opacity: (_elapsedMs / 350).clamp(0.0, 1.0), child: child),
  );

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Positioned.fill(
      // الخلفية غامقة، فساعة الموبايل والبطارية لازم يبقوا فاتحين.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: _content(still),
      ),
    );
  }

  Widget _content(bool still) {
    return SizedBox.expand(
      // الطبقة برا الـ Scaffold، فمحتاجة Material عشان ستايل النص.
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => ColoredBox(
                color: AppColors.ink.withValues(
                  alpha: (_elapsedMs / 350).clamp(0.0, 1.0),
                ),
              ),
            ),
            _fadeIn(
              SafeArea(
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.2,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
                    child: Column(
                      children: [
                        _pill(),
                        const SizedBox(height: 10),
                        _title(),
                        Expanded(child: _stage(still)),
                        const SizedBox(height: 8),
                        _resultSlot(still),
                        const SizedBox(height: 14),
                        _sideCards(),
                        const SizedBox(height: 12),
                        const Text(
                          'العملة بتتقذف قدام الكل، وبتقع على نفس الوش '
                          'في كل الشاشات',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.outline,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pill() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.yellow,
      borderRadius: BorderRadius.circular(999),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        // المسافة الزيادة عشان النقطة ما تتقراش صفر.
        'التصويت اتعادل  ·  ${arCount(widget.yesCount)} نعم '
        'و${arCount(widget.noCount)} لا',
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
      ),
    ),
  );

  Widget _title() => ValueListenableBuilder<bool>(
    valueListenable: _settled,
    builder: (context, settled, _) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        settled ? 'العملة وقعت!' : 'العملة في الهوا!',
        style: displayStyle(44, color: AppColors.yellow),
      ),
    ),
  );

  /// المساحة اللي العملة بتطير فيها فوق القرد.
  Widget _stage(bool still) {
    // الوشوش ثابتة، بتتبني مرة وبتتلف بس كل فريم.
    const monkeySide = RepaintBoundary(
      key: ValueKey('coin-face-monkey'),
      child: _CoinFace(monkey: true),
    );
    const bananaSide = RepaintBoundary(
      key: ValueKey('coin-face-banana'),
      child: _CoinFace(monkey: false),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        // مقاس العملة وهي في الهوا؛ بتكبر لما تقع.
        final air = max(40.0, min(142.0, height * 0.38));
        const grown = 1.35;
        final big = air * grown;
        // القرد بيصغر على الشاشات القصيرة عشان العملة تلاقي مكان تطير.
        final thrower = _throwerSize * (height / 300).clamp(0.6, 1.0);
        final throwerTop = height - thrower.height;
        final startY = throwerTop - air / 2 + thrower.height * .2;
        final path = CustomPaint(painter: _PathPainter(throwerTop));
        final restY = min(startY, max(big / 2 + 4, height * 0.36));
        final apexY = min(restY, air / 2 + 4);

        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final elapsed = _elapsedMs;
            final settled = elapsed >= trapCoinSpinMs;
            // مع «تقليل الحركة» العملة مستنية فوق القرد لحد وقت الوقوع.
            final spinT = still
                ? (settled ? 1.0 : 0.0)
                : (elapsed / trapCoinSpinMs).clamp(0.0, 1.0);
            final angle = trapCoinTossAngle(spinT, widget.resultMonkey);
            final faceMonkey = trapCoinFaceMonkey(angle);
            final midY = (startY + restY) / 2;
            final y =
                startY +
                (restY - startY) * spinT -
                trapCoinLiftFactor(spinT) * (midY - apexY);
            final grow = Curves.easeInOut.transform(
              ((spinT - 0.75) / 0.25).clamp(0.0, 1.0),
            );
            // نبضة واحدة قصيرة بعد الوقوع.
            final settleT = ((elapsed - trapCoinSpinMs) / 450).clamp(0.0, 1.0);
            final pulse = still ? 1.0 : 1 + 0.07 * sin(settleT * pi);
            final scale = (1 / grown + (1 - 1 / grown) * grow) * pulse;
            // كفوف القرد بترتفع في أول القذفة.
            final flick = still || elapsed >= 320
                ? 0.0
                : sin(elapsed / 320 * pi);
            final flying = !still && !settled;

            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (flying) Positioned.fill(child: path),
                if (flying && elapsed > 250)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: y - 68,
                    height: 76,
                    child: CustomPaint(painter: _ArcsPainter(big * scale / 2)),
                  ),
                Positioned(
                  left: (width - thrower.width) / 2,
                  top: throwerTop - 8 * flick,
                  width: thrower.width,
                  height: thrower.height,
                  child: _Thrower(lift: flick, excited: flying),
                ),
                Positioned(
                  left: (width - big) / 2,
                  top: y - big / 2,
                  width: big,
                  height: big,
                  child: Transform.scale(
                    scale: scale,
                    child: _coin(
                      angle,
                      big,
                      faceMonkey ? monkeySide : bananaSide,
                      flip: !faceMonkey,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// سمك الحافة (بيبان وهي مايلة) وفوقه الوش مقلوب حوالين المحور
  /// الأفقي. الوش التاني معكوس رأسيًا مسبقًا عشان يستقر مظبوط.
  Widget _coin(double angle, double size, Widget face, {required bool flip}) {
    final squash = cos(angle).abs();
    final thickness = size * (0.04 + 0.07 * sin(angle).abs());
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: _EdgePainter(squash, thickness)),
        Transform.translate(
          offset: Offset(0, -thickness / 2),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.rotationX(angle),
            child: Transform.scale(scaleY: flip ? -1 : 1, child: face),
          ),
        ),
      ],
    );
  }

  /// مكان كارت النتيجة محجوز من الأول عشان مفيش حاجة تنط.
  Widget _resultSlot(bool still) {
    final monkey = widget.monkeyName;
    final replier = widget.replierName;
    final String detail;
    if (!widget.resultMonkey) {
      detail = 'الادعاء ما عدّاش، والجيم هيكمل من حيث وقف.';
    } else if (monkey != null && replier != null) {
      detail = 'الوقعة اتحسبت. $monkey راجع يلعب بـ٣ أرباع، و$replier لبس ربع.';
    } else {
      detail = 'الوقعة اتحسبت والقرد راجع يلعب.';
    }
    final card = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.yellow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Text(widget.resultMonkey ? 'قرد!' : 'موزة!', style: displayStyle(36)),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              detail,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );

    return AnimatedBuilder(
      animation: _controller,
      child: card,
      builder: (context, child) {
        final t = still
            ? 1.0
            : ((_elapsedMs - trapCoinSpinMs) / 300).clamp(0.0, 1.0);
        return Visibility(
          visible: _elapsedMs >= trapCoinSpinMs,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: Opacity(opacity: t, child: child),
        );
      },
    );
  }

  Widget _sideCards() => ValueListenableBuilder<bool>(
    valueListenable: _settled,
    builder: (context, settled, _) => Row(
      children: [
        Expanded(
          child: _SideCard(
            monkey: true,
            winner: settled && widget.resultMonkey,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SideCard(
            monkey: false,
            winner: settled && !widget.resultMonkey,
          ),
        ),
      ],
    ),
  );
}

/// كارت «قرد / موزة» ومعناه، والكسبان بحدود صفرا.
class _SideCard extends StatelessWidget {
  const _SideCard({required this.monkey, required this.winner});

  final bool monkey;
  final bool winner;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: winner,
      child: Container(
        key: ValueKey(monkey ? 'coin-card-monkey' : 'coin-card-banana'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.brown,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: winner ? AppColors.yellow : _cardBorder,
            width: AppDims.borderWidth,
          ),
        ),
        child: Row(
          children: [
            SizedBox.square(dimension: 34, child: _CoinFace(monkey: monkey)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    monkey ? 'قرد' : 'موزة',
                    style: displayStyle(20, color: AppColors.creamLight),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      monkey ? 'يرجع يلعب' : 'ما يرجعش',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.cream,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// وش من وشّين العملة: دهب بحرف وحلقة جوه، وعليه القرد أو الموزة.
class _CoinFace extends StatelessWidget {
  const _CoinFace({required this.monkey});

  final bool monkey;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _DiscPainter(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest.shortestSide;
          return Center(
            child: monkey
                ? MonkeyFace(size: size * 0.68)
                : CustomPaint(
                    size: Size.square(size * 0.6),
                    painter: const _BananaPainter(),
                  ),
          );
        },
      ),
    );
  }
}

class _DiscPainter extends CustomPainter {
  const _DiscPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(center, r, Paint()..color = _rimLight);
    canvas.drawCircle(center, r * 0.92, Paint()..color = AppColors.gold);
    canvas.drawCircle(
      center,
      r * 0.78,
      Paint()
        ..color = _rim
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.06,
    );
  }

  @override
  bool shouldRepaint(_DiscPainter old) => false;
}

/// سمك العملة: بيضاوي غامق ممدود لتحت ورا الوش.
class _EdgePainter extends CustomPainter {
  const _EdgePainter(this.squash, this.thickness);

  final double squash;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    Rect oval(double dy) => Rect.fromCenter(
      center: center.translate(0, dy),
      width: size.width,
      // وهي على حرفها بالظبط تفضل أطرافها مدوّرة.
      height: max(size.height * squash, thickness),
    );
    final side = Paint()..color = _rimDark;
    canvas.drawOval(oval(thickness / 2), side);
    canvas.drawRect(
      Rect.fromCenter(center: center, width: size.width, height: thickness),
      side,
    );
    canvas.drawOval(oval(-thickness / 2), Paint()..color = _rim);
  }

  @override
  bool shouldRepaint(_EdgePainter old) =>
      old.squash != squash || old.thickness != thickness;
}

class _BananaPainter extends CustomPainter {
  const _BananaPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    final body = Path()
      ..moveTo(70, 10)
      ..cubicTo(100, 45, 70, 98, 10, 76)
      ..cubicTo(45, 72, 68, 48, 60, 16)
      ..close();
    canvas.drawPath(body, Paint()..color = AppColors.cream);
    final line = Paint()
      ..color = AppColors.brown
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(body, line);
    canvas.drawLine(const Offset(65, 12), const Offset(63, 3), line);
  }

  @override
  bool shouldRepaint(_BananaPainter old) => false;
}

/// مسار القذفة المنقّط من القرد لفوق.
class _PathPainter extends CustomPainter {
  const _PathPainter(this.bottom);

  final double bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = AppColors.outline.withValues(alpha: 0.55);
    final x = size.width / 2;
    for (var y = 40.0; y < bottom; y += 10) {
      canvas.drawCircle(Offset(x, y), 1.6, dot);
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) => old.bottom != bottom;
}

/// قوسين حركة على كل جنب والعملة طايرة.
class _ArcsPainter extends CustomPainter {
  const _ArcsPainter(this.radius);

  /// نص قطر العملة دلوقتي، عشان الأقواس تفضل برا حرفها.
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    for (final (dx, height, alpha) in const [
      (13.0, 44.0, 0.85),
      (32.0, 66.0, 0.45),
    ]) {
      final paint = Paint()
        ..color = AppColors.gold.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round;
      for (final side in const [-1, 1]) {
        final rect = Rect.fromCenter(
          center: center.translate(side * (radius + dx - 14), 0),
          width: 28,
          height: height,
        );
        canvas.drawArc(rect, side > 0 ? -1.1 : pi - 1.1, 2.2, false, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_ArcsPainter old) => old.radius != radius;
}

const _throwerSize = Size(168, 112);

/// القرد اللي بيحدف العملة بكفوفه الاتنين المفتوحين.
/// [lift] من صفر لواحد بيرفع الكفوف وقت الحدفة.
class _Thrower extends StatelessWidget {
  const _Thrower({required this.lift, required this.excited});

  final double lift;
  final bool excited;

  @override
  Widget build(BuildContext context) => FittedBox(
    child: SizedBox.fromSize(
      size: _throwerSize,
      child: CustomPaint(
        painter: _ThrowerBodyPainter(lift),
        child: Align(
          alignment: const Alignment(0, .1),
          child: MonkeyFace(size: 92, talking: excited),
        ),
      ),
    ),
  );
}

/// جسم القرد ودراعاته وكفوفه، والوش بيترسم فوقهم.
class _ThrowerBodyPainter extends CustomPainter {
  const _ThrowerBodyPainter(this.lift);

  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.width / 2;
    final fur = Paint()..color = AppColors.monkeyFur;
    final skin = Paint()..color = AppColors.monkeyFace;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center, size.height - 5),
        width: 104,
        height: 10,
      ),
      Paint()..color = AppColors.brownEdge,
    );
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(
        center - 34,
        72,
        center + 34,
        size.height - 4,
        topLeft: const Radius.circular(24),
        topRight: const Radius.circular(24),
        bottomLeft: const Radius.circular(14),
        bottomRight: const Radius.circular(14),
      ),
      fur,
    );
    final arm = Paint()
      ..color = AppColors.monkeyFur
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round;
    for (final side in const [-1, 1]) {
      final paw = Offset(center + side * (62 - 6 * lift), 36 - 18 * lift);
      canvas.drawPath(
        Path()
          ..moveTo(center + side * 26, 94)
          ..quadraticBezierTo(center + side * 74, 92, paw.dx, paw.dy),
        arm,
      );
      canvas.drawCircle(paw, 14, fur);
      canvas.drawCircle(paw, 9.5, skin);
    }
  }

  @override
  bool shouldRepaint(_ThrowerBodyPainter old) => old.lift != lift;
}
