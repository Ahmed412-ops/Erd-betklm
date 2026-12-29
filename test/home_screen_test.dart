import 'dart:io';

import 'package:erd_betklm/data/countries_data.dart';
import 'package:erd_betklm/ui/app_theme.dart';
import 'package:erd_betklm/ui/home_screen.dart';
import 'package:erd_betklm/ui/online_screen.dart';
import 'package:erd_betklm/ui/setup_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/design_shots.dart';

void main() {
  setUpAll(loadDesignFonts);

  Future<GameSettings> pumpHome(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    final settings = GameSettings();
    await pumpDesign(tester, HomeScreen(settings: settings), size: size);
    await tester.pump();
    return settings;
  }

  /// يضغط الزرار ويتأكد إن الشاشة المطلوبة فتحت، وبعدين يرجع.
  Future<void> expectOpens(
    WidgetTester tester,
    String label,
    Type screen,
  ) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    expect(find.byType(screen), findsOneWidget);
    // الشاشات الجديدة ليها زرار رجوع في الهيدر، والباقي AppBar.
    final header = find.byTooltip('رجوع');
    if (header.evaluate().isNotEmpty) {
      await tester.tap(header);
    } else {
      Navigator.of(tester.element(find.byType(screen))).pop();
    }
    await tester.pumpAndSettle();
    expect(find.byType(screen), findsNothing);
  }

  testWidgets('كل زرار في الرئيسية بيفتح شاشته', (tester) async {
    await pumpHome(tester);
    await expectOpens(tester, 'العب محلي', SetupScreen);
    await expectOpens(tester, 'العب أونلاين', OnlineEntryScreen);
    await expectOpens(tester, 'القواعد', RulesScreen);
    await expectOpens(tester, 'الإعدادات', SettingsScreen);
  });

  testWidgets('تغيير وقت الدور بيكتب في الإعدادات', (tester) async {
    final settings = GameSettings();
    await pumpDesign(tester, SettingsScreen(settings: settings));
    await tester.pump();
    expect(settings.turnSeconds, 10);

    await tester.tap(find.text('دقيقة'));
    await tester.pump();
    expect(settings.turnSeconds, 60);

    await tester.tap(find.text('٣٠ث'));
    await tester.pump();
    expect(settings.turnSeconds, 30);

    await tester.tap(find.text('٥ث'));
    await tester.pump();
    expect(settings.turnSeconds, 5);
  });

  testWidgets('الفوتر بيعرض عدد الدول والنسخة', (tester) async {
    await pumpHome(tester);
    expect(
      find.text('${arNum(allCountries.length)} دولة جوه اللعبة · v$appVersion'),
      findsOneWidget,
    );
  });

  test('النسخة المعروضة بتطابق pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version:\s*([^\s+]+)',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    expect(appVersion, version);
  });

  testWidgets('مفيش overflow في 360x640', (tester) async {
    await pumpHome(tester, size: const Size(360, 640));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await saveShot(tester, 'home_360x640');

    await pumpDesign(tester, const RulesScreen(), size: const Size(360, 640));
    await tester.pump();
    expect(tester.takeException(), isNull);

    await pumpDesign(
      tester,
      SettingsScreen(settings: GameSettings()),
      size: const Size(360, 640),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('لقطات الشاشات الثلاثة', (tester) async {
    await pumpHome(tester);
    await tester.pump();
    await saveShot(tester, 'home');

    await pumpDesign(tester, const RulesScreen());
    await tester.pump();
    await saveShot(tester, 'rules');

    await pumpDesign(tester, SettingsScreen(settings: GameSettings()));
    await tester.pump();
    await saveShot(tester, 'settings');
  });
}
