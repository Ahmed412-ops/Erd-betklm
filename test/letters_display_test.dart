import 'package:erd_betklm/ui/app_theme.dart';
import 'package:erd_betklm/ui/letters_display.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// أطول صيغة لعب في قائمة الدول (20 حرف من غير مسافات).
const longest = 'سانتفنسنتوالغرينادين';

Future<void> pumpAt(
  WidgetTester tester,
  String letters, {
  required bool big,
  double width = 360,
  bool showNext = false,
}) async {
  tester.view.physicalSize = Size(width, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: LettersDisplay(letters: letters, big: big, showNext: showNext),
        ),
      ),
    ),
  );
}

void main() {
  for (final big in [false, true]) {
    testWidgets(
      'أطول دولة في صف واحد من غير لف (${big ? 'أونلاين' : 'محلي'})',
      (tester) async {
        await pumpAt(tester, longest, big: big);

        final tiles = [
          for (var i = 0; i < longest.length; i++)
            tester.getRect(find.byKey(ValueKey('built-letter-$i'))),
        ];
        // كل البلاطات على نفس الصف: نفس الـ top والـ height.
        for (final tile in tiles) {
          expect(tile.top, tiles.first.top);
          expect(tile.height, tiles.first.height);
          expect(tile.left, greaterThanOrEqualTo(16));
          expect(tile.right, lessThanOrEqualTo(360 - 16));
        }
        // RTL: أول حرف أقصى اليمين وآخر حرف أقصى الشمال.
        expect(tiles.first.right, greaterThan(tiles.last.right));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('آخر حرف مميز بالمرجاني والباقي غامق', (tester) async {
    await pumpAt(tester, 'مصر', big: false);

    BoxDecoration decorationOf(int i) =>
        tester
                .widget<Container>(find.byKey(ValueKey('built-letter-$i')))
                .decoration!
            as BoxDecoration;

    expect(decorationOf(2).color, AppColors.coral);
    expect(decorationOf(0).color, AppColors.ink);
    expect(decorationOf(1).color, AppColors.ink);
  });

  testWidgets('بلاطة الحرف الجاي في نفس الصف مع أطول كلمة', (tester) async {
    await pumpAt(tester, longest, big: true, showNext: true);

    final last = tester.getRect(
      find.byKey(ValueKey('built-letter-${longest.length - 1}')),
    );
    final next = tester.getRect(find.byKey(const ValueKey('next-letter')));
    expect(next.top, last.top);
    expect(next.size, last.size);
    expect(next.right, lessThanOrEqualTo(last.left));
    expect(next.left, greaterThanOrEqualTo(16 - 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('كلمة قصيرة بالحجم الكامل من غير تصغير', (tester) async {
    await pumpAt(tester, 'مصر', big: true, width: 390);

    final tile = tester.getRect(find.byKey(const ValueKey('built-letter-0')));
    expect(tile.width, 58);
    expect(tile.height, 68);
  });
}
