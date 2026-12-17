import 'dart:convert';
import 'dart:ui' as ui;

import 'package:erd_betklm/data/logo_data.dart';
import 'package:erd_betklm/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('اللوجو المضمّن Base64 بيتفك لصورة سليمة', () async {
    final codec =
        await ui.instantiateImageCodec(base64Decode(logoBase64));
    final frame = await codec.getNextFrame();
    expect(frame.image.width, 768);
    expect(frame.image.height, 768);
  });

  void bigSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('الشاشة الرئيسية فيها اللوجو والمودين', (tester) async {
    bigSurface(tester);
    await tester.pumpWidget(const ErdBetklmApp());
    await tester.pump();
    expect(find.text('القرد بيتكلم'), findsOneWidget);
    expect(find.text('العب محلي — نفس الموبايل وبوتات'), findsOneWidget);
    expect(find.text('العب أونلاين — غرف خاصة'), findsOneWidget);
  });

  testWidgets('إعداد اللاعبين بيفتح من الرئيسية', (tester) async {
    bigSurface(tester);
    await tester.pumpWidget(const ErdBetklmApp());
    await tester.pump();
    await tester.tap(find.text('العب محلي — نفس الموبايل وبوتات'));
    await tester.pumpAndSettle();
    expect(find.text('إعداد اللاعبين'), findsOneWidget);
    expect(find.text('ابدأ اللعب'), findsOneWidget);
  });

  testWidgets('شاشة اللعب بتفتح بكيبورد الحروف وزر أشك', (tester) async {
    bigSurface(tester);
    await tester.pumpWidget(const ErdBetklmApp());
    await tester.pump();
    await tester.tap(find.text('العب محلي — نفس الموبايل وبوتات'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ابدأ اللعب'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ اللعب'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('أشك!'), findsOneWidget);
    expect(find.text('م'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });
}
