import 'dart:math';

import 'package:erd_betklm/ui/trap_coin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/design_shots.dart';

const _long = 'عبدالرحمن المنشاويين';
const _monkeyText = 'الوقعة اتحسبت والقرد راجع يلعب.';
const _bananaText = 'الادعاء ما عدّاش، والجيم هيكمل من حيث وقف.';

Widget _overlay({
  required bool monkey,
  int? elapsedMs,
  int phaseExpiresMs = 0,
  String? monkeyName,
  String? replierName,
}) => Stack(
  children: [
    TrapCoinOverlay(
      resultMonkey: monkey,
      yesCount: 2,
      noCount: 2,
      phaseExpiresMs: phaseExpiresMs,
      totalMs: 4600,
      debugElapsedMs: elapsedMs,
      monkeyName: monkeyName,
      replierName: replierName,
    ),
  ],
);

/// النص موجود في الشجرة عشان مكانه محجوز، فبنسأل هل ظاهر.
bool _shown(WidgetTester tester, String text) => tester
    .widget<Visibility>(
      find.ancestor(of: find.text(text), matching: find.byType(Visibility)),
    )
    .visible;

Color _cardColor(WidgetTester tester, String side) {
  final box = tester.widget<Container>(find.byKey(ValueKey('coin-card-$side')));
  return ((box.decoration! as BoxDecoration).border! as Border).top.color;
}

void main() {
  setUpAll(loadDesignFonts);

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

  for (final monkey in [true, false]) {
    final side = monkey ? 'monkey' : 'banana';
    final other = monkey ? 'banana' : 'monkey';
    final text = monkey ? _monkeyText : _bananaText;

    testWidgets('بتستقر على $side والنتيجة ما بتبانش قبلها', (tester) async {
      await pumpDesign(tester, _overlay(monkey: monkey, elapsedMs: 3199));
      expect(_shown(tester, text), isFalse);
      expect(find.text('العملة في الهوا!'), findsOneWidget);
      expect(_cardColor(tester, side), _cardColor(tester, other));
      final cardTop = tester.getTopLeft(
        find.byKey(const ValueKey('coin-card-monkey')),
      );

      await pumpDesign(tester, _overlay(monkey: monkey, elapsedMs: 4300));
      expect(_shown(tester, text), isTrue);
      expect(find.text('العملة وقعت!'), findsOneWidget);
      expect(find.byKey(ValueKey('coin-face-$side')), findsOneWidget);
      expect(find.byKey(ValueKey('coin-face-$other')), findsNothing);
      expect(_cardColor(tester, side), isNot(_cardColor(tester, other)));
      // مكان الكارت محجوز فمفيش حاجة تحته بتنط.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('coin-card-monkey'))),
        cardTop,
      );
    });

    testWidgets('لقطات الديزاين $side', (tester) async {
      for (final ms in [0, 900, 1600, 3000, 4300]) {
        await pumpDesign(
          tester,
          _overlay(
            monkey: monkey,
            elapsedMs: ms,
            monkeyName: 'أحمد',
            replierName: 'سارة',
          ),
        );
        expect(tester.takeException(), isNull);
        await saveShot(tester, '${side}_$ms');
      }
    });

    testWidgets('من غير overflow على 360x640 بأسامي طويلة $side', (
      tester,
    ) async {
      for (final ms in [1600, 4300]) {
        await pumpDesign(
          tester,
          _overlay(
            monkey: monkey,
            elapsedMs: ms,
            monkeyName: _long,
            replierName: _long,
          ),
          size: const Size(360, 640),
        );
        expect(tester.takeException(), isNull);
        await saveShot(tester, '${side}_small_$ms');
      }
    });
  }

  testWidgets('بتتحرك لوحدها وتقع بعد مدة اللف', (tester) async {
    final expires = DateTime.now().millisecondsSinceEpoch + 4600;
    await pumpDesign(tester, _overlay(monkey: true, phaseExpiresMs: expires));
    await tester.pump(const Duration(milliseconds: 2500));
    expect(_shown(tester, _monkeyText), isFalse);
    await tester.pumpAndSettle();
    expect(_shown(tester, _monkeyText), isTrue);
  });

  testWidgets('اللي يدخل بعد ما المرحلة خلصت يشوف النتيجة', (tester) async {
    await pumpDesign(tester, _overlay(monkey: false));
    expect(_shown(tester, _bananaText), isTrue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('مع تقليل الحركة النتيجة تستنى نفس وقت الوقوع', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final expires = DateTime.now().millisecondsSinceEpoch + 4600;
    await pumpDesign(tester, _overlay(monkey: true, phaseExpiresMs: expires));
    await tester.pump(const Duration(milliseconds: 100));
    final coin = find.byKey(const ValueKey('coin-face-monkey'));
    final waiting = tester.getCenter(coin);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(tester.getCenter(coin), waiting);
    expect(_shown(tester, _monkeyText), isFalse);
    await tester.pump(const Duration(milliseconds: 1700));
    expect(_shown(tester, _monkeyText), isTrue);
  });
}
