import 'dart:math';

import 'package:erd_betklm/ui/trap_coin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('قذفة عملة التعادل حوالين محور أفقي', () {
    test('بتستقر على الوش المحسوم قرد أو موزة', () {
      final monkeyAngle = trapCoinTossAngle(1, true);
      final bananaAngle = trapCoinTossAngle(1, false);
      expect(trapCoinFaceMonkey(monkeyAngle), isTrue);
      expect(trapCoinFaceMonkey(bananaAngle), isFalse);
      // الاستقرار على وش كامل مش على الحافة.
      expect(cos(monkeyAngle).abs(), closeTo(1, 1e-9));
      expect(cos(bananaAngle).abs(), closeTo(1, 1e-9));
    });

    test('الوشوش بتتبدل أثناء القلب وترجع للنتيجة', () {
      final faces = [
        for (var i = 0; i <= 40; i++)
          trapCoinFaceMonkey(trapCoinTossAngle(i / 40, true)),
      ];
      expect(faces.first, isTrue);
      expect(faces.contains(false), isTrue);
      expect(faces.last, isTrue);
    });

    test('القلب بيتباطأ قبل الاستقرار', () {
      double step(double t) =>
          trapCoinTossAngle(t + 0.05, true) - trapCoinTossAngle(t, true);
      expect(step(0.9), lessThan(step(0.5)));
      expect(step(0.5), lessThan(step(0.05)));
    });

    test('العملة بتطلع وتنزل: صفر عند الطرفين وأعلى في النص', () {
      expect(trapCoinLiftFactor(0), 0);
      expect(trapCoinLiftFactor(0.5), closeTo(1, 1e-9));
      expect(trapCoinLiftFactor(1), closeTo(0, 1e-9));
      expect(trapCoinLiftFactor(0.25), greaterThan(0.5));
      expect(trapCoinLiftFactor(0.75), greaterThan(0.5));
    });
  });

  Widget overlay({required bool monkey, required int elapsedMs}) => MaterialApp(
    home: Scaffold(
      body: Stack(
        children: [
          TrapCoinOverlay(
            resultMonkey: monkey,
            yesCount: 1,
            noCount: 1,
            phaseExpiresMs: 0,
            totalMs: 4600,
            debugElapsedMs: elapsedMs,
          ),
        ],
      ),
    ),
  );

  testWidgets('في نص القلبة الحافة أفقية والعرض مش بينضغط', (tester) async {
    // لحظة العملة فيها على حافتها تقريبًا (زاوية قريبة من 11π/2).
    await tester.pumpWidget(overlay(monkey: true, elapsedMs: 592));
    final edgeSizes = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.size)
        .where((s) => s.height < 60 && s.width > 100);
    expect(edgeSizes, isNotEmpty);
    expect(edgeSizes.first.width, greaterThan(edgeSizes.first.height * 4));

    // مصفوفة rotateX: عنصر الدوران حوالين X قريب من واحد
    // ومقياس العرض ثابت، يعني اللف أفقي مش رأسي.
    final matrices = tester
        .widgetList<Transform>(find.byType(Transform))
        .map((w) => w.transform.storage);
    expect(
      matrices.any((m) => m[6].abs() > 0.9 && (m[0] - 1).abs() < 0.01),
      isTrue,
    );
  });

  testWidgets('بعد الاستقرار بيظهر نص النتيجة المحسومة', (tester) async {
    await tester.pumpWidget(overlay(monkey: true, elapsedMs: 4000));
    expect(find.text('طلعت قرد! رجع يلعب 🐒'), findsOneWidget);
    await tester.pumpWidget(overlay(monkey: false, elapsedMs: 4000));
    expect(find.text('طلعت موزة! ما رجعش 🍌'), findsOneWidget);
  });
}
