import 'dart:io';
import 'dart:ui' as ui;

import 'package:erd_betklm/ui/app_theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// فولدر حفظ لقطات الشاشات للمقارنة بالديزاين. فاضي = من غير حفظ:
/// flutter test --dart-define=SHOTS_DIR=C:/path test/some_test.dart
const shotsDir = String.fromEnvironment('SHOTS_DIR');

final _shotKey = GlobalKey();

/// يحمّل خطوط التطبيق الحقيقية بدل خط الاختبار المربعات.
Future<void> loadDesignFonts() async {
  Future<void> load(String family, String path) {
    final bytes = File(path).readAsBytesSync();
    return (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }

  await load(AppFonts.display, 'assets/fonts/Lalezar-Regular.ttf');
  await load(AppFonts.body, 'assets/fonts/Cairo-Variable.ttf');
  final root = Platform.environment['FLUTTER_ROOT'];
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (root != null && icons.existsSync()) {
    await load('MaterialIcons', icons.path);
  }
}

/// يعرض [child] بمقاس الديزاين (390×844) بالثيم وRTL زي التطبيق.
Future<void> pumpDesign(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _shotKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: child,
      ),
    ),
  );
}

/// يحفظ اللي ظاهر دلوقتي في [shotsDir]/[name].png لو متحدد.
Future<void> saveShot(WidgetTester tester, String name) async {
  if (shotsDir.isEmpty) return;
  await tester.runAsync(() async {
    final boundary =
        _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(shotsDir).createSync(recursive: true);
    File('$shotsDir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}
