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

/// عملة التعادل على الشاشة كاملة عند الكل (شكل معتمد من أحمد
/// 2026-12-23): البورد مضلّم وراها، أشعة ذهبية وشرر، والعملة
/// الدهبية الكبيرة بتلف حوالين محورها الرأسي بمنظور 3D وتقع
/// على الوش المحسوم في حالة الغرفة: قرد يعني القرد يرجع يلعب،
/// وموزة يعني ما يرجعش، من غير اختيار للمدعي. اللي يدخل متأخر
/// أو يعمل refresh يشوف الأنيميشن بيكمل من حيث وصل عند الكل.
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
        // حوالي 7 لفات بتتباطأ وتقع على الوش المحسوم.
        final halfTurns = 14 + (widget.resultMonkey ? 0 : 1);
        final eased = 1 - pow(1 - spinT, 3).toDouble();
        final angle = eased * halfTurns * pi;
        final cosA = cos(angle);
        final faceMonkey = cosA >= 0;
        final scaleX = cosA.abs() < 0.035
            ? 0.035 * (cosA.isNegative ? -1 : 1)
            : cosA;
        final enterT = Curves.easeOutBack.transform(
          (elapsed / 450).clamp(0.0, 1.0),
        );
        final lift = sin(spinT * pi) * -18;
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
                                Transform.translate(
                                  offset: Offset(0, lift),
                                  child: Transform.scale(
                                    scale: enterT * pulse,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        // سمك الحافة الدهبية المضلّعة
                                        // بيبان والعملة في نص اللفة.
                                        if (cosA.abs() < 0.3)
                                          CustomPaint(
                                            size: Size(
                                              max(12, coinSize * 0.09),
                                              coinSize * 0.99,
                                            ),
                                            painter: const _CoinEdgePainter(),
                                          ),
                                        Transform(
                                          alignment: Alignment.center,
                                          transform: Matrix4.identity()
                                            ..setEntry(3, 2, 0.0012)
                                            ..scaleByDouble(scaleX, 1, 1, 1),
                                          // وش الموزة معكوس مسبقًا عشان
                                          // يستقر باتجاهه الصح بعد اللف.
                                          child: Transform.scale(
                                            scaleX: faceMonkey ? 1 : -1,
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

/// حافة العملة الدهبية المضلّعة وهي في نص اللفة.
class _CoinEdgePainter extends CustomPainter {
  const _CoinEdgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.width / 2),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF9A6206), Color(0xFFFFE29A), Color(0xFFB97E0B)],
        ).createShader(rect),
    );
    canvas.save();
    canvas.clipRRect(rrect);
    final stripe = Paint()..color = const Color(0xFF8A5805);
    for (var y = 0.0; y < size.height; y += 9) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 3.4), stripe);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CoinEdgePainter old) => false;
}
