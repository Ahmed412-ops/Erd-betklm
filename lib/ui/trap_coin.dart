import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../data/coin_data.dart';
import 'app_theme.dart';

/// وشوش العملة المصقولة المعتمدة، بتتفك من Base64 مرة واحدة.
Uint8List? _monkeyBytes;
Uint8List? _bananaBytes;
Uint8List get _monkey => _monkeyBytes ??= base64Decode(coinMonkeyBase64);
Uint8List get _banana => _bananaBytes ??= base64Decode(coinBananaBase64);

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

/// عملة التعادل على الشاشة كاملة عند الكل (شكل معتمد من أحمد
/// 2026-12-23): البورد مضلّم وراها، أشعة ذهبية وشرر، والعملة
/// الدهبية الكبيرة بتتقذف لفوق وبتتقلب حوالين محورها الأفقي
/// بمنظور 3D وهي طالعة ونازلة، وتقع على الوش المحسوم في حالة
/// الغرفة: قرد يعني القرد يرجع يلعب، وموزة يعني ما يرجعش، من
/// غير اختيار للمدعي. اللي يدخل متأخر أو يعمل refresh يشوف
/// الأنيميشن بيكمل من حيث وصل عند الكل.
class TrapCoinOverlay extends StatefulWidget {
  const TrapCoinOverlay({
    super.key,
    required this.resultMonkey,
    required this.yesCount,
    required this.noCount,
    required this.phaseExpiresMs,
    required this.totalMs,
    this.debugElapsedMs,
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

  @override
  State<TrapCoinOverlay> createState() => _TrapCoinOverlayState();
}

class _TrapCoinOverlayState extends State<TrapCoinOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final int _startElapsedMs;

  int get _elapsedMs {
    if (widget.debugElapsedMs != null) return widget.debugElapsedMs!;
    return _startElapsedMs +
        (_controller.value * (widget.totalMs - _startElapsedMs)).round();
  }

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
    );
    if (widget.debugElapsedMs == null) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final elapsed = _elapsedMs.clamp(0, widget.totalMs);
        final dimT = (elapsed / 350).clamp(0.0, 1.0);
        final spinT = (elapsed / trapCoinSpinMs).clamp(0.0, 1.0);
        final settled = elapsed >= trapCoinSpinMs;
        final settleT = ((elapsed - trapCoinSpinMs) / 450)
            .clamp(0.0, 1.0)
            .toDouble();
        // قذفة حقيقية: تقلب أفقي بيتباطأ وصعود وهبوط واضح.
        final angle = trapCoinTossAngle(spinT, widget.resultMonkey);
        final cosA = cos(angle);
        final faceMonkey = trapCoinFaceMonkey(angle);
        final liftFactor = trapCoinLiftFactor(spinT);
        final enterT = Curves.easeOutBack.transform(
          (elapsed / 450).clamp(0.0, 1.0),
        );
        final pulse = settled ? 1 + 0.05 * sin(settleT * pi) : 1.0;

        return Positioned.fill(
          child: Stack(
            children: [
              // تعتيم البورد ورا العملة.
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0xFF241207).withValues(alpha: 0.94 * dimT),
                ),
              ),
              // أشعة ذهبية بتلف ببطء.
              Positioned.fill(
                child: CustomPaint(
                  painter: _SunburstPainter(
                    rotation: elapsed / 9000 * 2 * pi,
                    alpha: 0.16 * dimT,
                  ),
                ),
              ),
              // شرر/جزيئات بتلمع.
              Positioned.fill(
                child: CustomPaint(
                  painter: _SparklesPainter(elapsedMs: elapsed),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final coinSize = min(constraints.maxWidth * 0.78, 430.0);
                    // العملة بتطلع لحد 30% من قطرها فوق مكانها
                    // وبتنزل تستقر، مع نطة صغيرة لحظة الوقوع.
                    final liftY =
                        -liftFactor * coinSize * 0.30 -
                        (settled ? sin(settleT * pi) * 7 : 0);
                    return Column(
                      children: [
                        const SizedBox(height: 64),
                        Opacity(
                          opacity: dimT,
                          child: const Text(
                            'تعادل! العملة تحسمها',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFFFE9B0),
                              shadows: [
                                Shadow(
                                  color: Colors.black54,
                                  blurRadius: 6,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Center(
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // توهج وحلقة ضوئية عند الاستقرار.
                                if (settled)
                                  Container(
                                    width: coinSize * (1.05 + 0.35 * settleT),
                                    height: coinSize * (1.05 + 0.35 * settleT),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: const Color(0xFFFFD76A)
                                            .withValues(
                                              alpha: 0.75 * (1 - settleT),
                                            ),
                                        width: 5,
                                      ),
                                      gradient: RadialGradient(
                                        colors: [
                                          const Color(0xFFFFC93C)
                                              .withValues(alpha: 0.28),
                                          const Color(0xFFFFC93C)
                                              .withValues(alpha: 0),
                                        ],
                                      ),
                                    ),
                                  ),
                                // ظل أرضي بيصغر ويخف والعملة طالعة
                                // ويرجع يكبر وهي نازلة تستقر.
                                Transform.translate(
                                  offset: Offset(0, coinSize * 0.58),
                                  child: Container(
                                    width:
                                        coinSize * (0.62 - 0.24 * liftFactor),
                                    height: 18 - 6 * liftFactor,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      color: Colors.black.withValues(
                                        alpha: 0.28 - 0.14 * liftFactor,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black38,
                                          blurRadius: 18,
                                          spreadRadius: 2,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Transform.translate(
                                  offset: Offset(0, liftY),
                                  child: Transform.scale(
                                    scale:
                                        enterT *
                                        pulse *
                                        (1 + 0.05 * liftFactor),
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        // سمك الحافة الدهبية المضلّعة
                                        // بيبان والعملة في نص اللفة.
                                        if (cosA.abs() < 0.3)
                                          CustomPaint(
                                            size: Size(
                                              coinSize * 0.99,
                                              max(12, coinSize * 0.09),
                                            ),
                                            painter: const _CoinEdgePainter(),
                                          ),
                                        Transform(
                                          alignment: Alignment.center,
                                          transform: Matrix4.identity()
                                            ..setEntry(3, 2, 0.0012)
                                            ..rotateX(angle),
                                          // وش الموزة معكوس رأسيًا مسبقًا
                                          // عشان يستقر باتجاهه الصح بعد
                                          // القلب الأفقي.
                                          child: Transform.scale(
                                            scaleY: faceMonkey ? 1 : -1,
                                            child: Image.memory(
                                              faceMonkey ? _monkey : _banana,
                                              width: coinSize,
                                              height: coinSize,
                                              fit: BoxFit.contain,
                                              gaplessPlayback: true,
                                              filterQuality: FilterQuality.high,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // نص النتيجة بعد ما العملة تقع.
                        SizedBox(
                          height: 44,
                          child: settled
                              ? Opacity(
                                  opacity: settleT,
                                  child: Transform.translate(
                                    offset: Offset(0, 10 * (1 - settleT)),
                                    child: Text(
                                      widget.resultMonkey
                                          ? 'طلعت قرد! رجع يلعب 🐒'
                                          : 'طلعت موزة! ما رجعش 🍌',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 28,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black54,
                                            blurRadius: 6,
                                            offset: Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                              : null,
                        ),
                        Opacity(
                          opacity: dimT,
                          child: Column(
                            children: [
                              _capsule(
                                'نعم: ${arNum(widget.yesCount)} ، لا: ${arNum(widget.noCount)}',
                              ),
                              const SizedBox(height: 10),
                              _capsule('قرد: يرجع، موزة: ما يرجعش'),
                            ],
                          ),
                        ),
                        const SizedBox(height: 26),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _capsule(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
    decoration: BoxDecoration(
      color: AppColors.ink.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: const Color(0xFFFFD76A), width: 1.4),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 17,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}

class _SunburstPainter extends CustomPainter {
  const _SunburstPainter({required this.rotation, required this.alpha});
  final double rotation;
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.46);
    final radius = size.longestSide;
    final paint = Paint()
      ..color = const Color(0xFFFFD76A).withValues(alpha: alpha);
    const rays = 12;
    for (var i = 0; i < rays; i++) {
      final a = rotation + i * 2 * pi / rays;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + radius * cos(a - 0.055),
          center.dy + radius * sin(a - 0.055),
        )
        ..lineTo(
          center.dx + radius * cos(a + 0.055),
          center.dy + radius * sin(a + 0.055),
        )
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_SunburstPainter old) =>
      old.rotation != rotation || old.alpha != alpha;
}

class _SparklesPainter extends CustomPainter {
  const _SparklesPainter({required this.elapsedMs});
  final int elapsedMs;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = Random(42);
    for (var i = 0; i < 46; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final phase = rng.nextDouble() * 2 * pi;
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * sin(elapsedMs / 280 + phase));
      final r = 1.4 + rng.nextDouble() * 2.6;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..color = const Color(0xFFFFE29A).withValues(alpha: 0.75 * twinkle),
      );
    }
  }

  @override
  bool shouldRepaint(_SparklesPainter old) => old.elapsedMs != elapsedMs;
}

/// حافة العملة الدهبية المضلّعة وهي في نص القلبة، شريط أفقي.
class _CoinEdgePainter extends CustomPainter {
  const _CoinEdgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.height / 2),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9A6206), Color(0xFFFFE29A), Color(0xFFB97E0B)],
        ).createShader(rect),
    );
    canvas.save();
    canvas.clipRRect(rrect);
    final stripe = Paint()..color = const Color(0xFF8A5805);
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 3.4, size.height), stripe);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CoinEdgePainter old) => false;
}
