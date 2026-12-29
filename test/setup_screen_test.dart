import 'package:erd_betklm/engine/game_engine.dart';
import 'package:erd_betklm/ui/app_theme.dart';
import 'package:erd_betklm/ui/game_screen.dart';
import 'package:erd_betklm/ui/setup_screen.dart';
import 'package:erd_betklm/ui/widgets/avatars.dart';
import 'package:erd_betklm/ui/widgets/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/design_shots.dart';

/// اسم 20 حرف، أطول حاجة مسموحة.
final longName = List.filled(20, 'ب').join();

Future<GameSettings> pumpSetup(
  WidgetTester tester, {
  Size size = const Size(390, 844),
}) async {
  final settings = GameSettings();
  await pumpDesign(tester, SetupScreen(settings: settings), size: size);
  await tester.pump();
  return settings;
}

/// تاب على عنصر، بعد ما نطلّعه في الشاشة لو تحت في الليستة.
Future<void> tapFinder(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> tapText(WidgetTester tester, String text) =>
    tapFinder(tester, find.text(text));

Future<void> addPlayer(WidgetTester tester, {bool bot = false}) => tapFinder(
  tester,
  find.widgetWithText(OutlineButton2, bot ? 'ضيف بوت' : 'ضيف لاعب'),
);

bool addEnabled(WidgetTester tester, {bool bot = false}) =>
    tester
        .widget<OutlineButton2>(
          find.widgetWithText(OutlineButton2, bot ? 'ضيف بوت' : 'ضيف لاعب'),
        )
        .onPressed !=
    null;

int playerCount(WidgetTester tester) =>
    find.byType(LetterAvatar).evaluate().length;

/// بنفتح الشاشة ونستنى ما تتقفل. GameScreen بتشغّل تايمرات، فلازم نقفلها.
Future<List<PlayerConfig>> startGame(WidgetTester tester) async {
  await tapText(tester, 'ابدأ اللعب');
  await tester.pump(const Duration(milliseconds: 400));
  final configs = tester.widget<GameScreen>(find.byType(GameScreen)).configs;
  await tester.pumpWidget(const SizedBox());
  return configs;
}

void main() {
  setUpAll(loadDesignFonts);

  testWidgets('الإضافة بتقف عند 8 والحذف عند 3', (tester) async {
    await pumpSetup(tester);
    expect(playerCount(tester), 4);
    expect(addEnabled(tester), isTrue);
    expect(addEnabled(tester, bot: true), isTrue);

    for (var i = 0; i < 4; i++) {
      await addPlayer(tester);
    }
    expect(playerCount(tester), 8);
    expect(find.text('٨ من ٨'), findsOneWidget);
    expect(addEnabled(tester), isFalse);
    expect(addEnabled(tester, bot: true), isFalse);

    // اضغط الإضافة وهي مقفولة: مفيش لاعب زيادة.
    await tester.tap(
      find.widgetWithText(OutlineButton2, 'ضيف لاعب'),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(playerCount(tester), 8);

    for (var i = 0; i < 5; i++) {
      await tapFinder(tester, find.byTooltip('شيل اللاعب').first);
    }
    expect(playerCount(tester), 3);
    expect(find.text('٣ من ٨'), findsOneWidget);
    final removes = tester.widgetList<IconButton>(find.byType(IconButton));
    expect(removes, isNotEmpty);
    expect(removes.every((b) => b.onPressed == null), isTrue);
  });

  testWidgets('الكبسولة بتبدّل بشر وبوت وهدفها 40 على الأقل', (tester) async {
    await pumpSetup(tester);
    // اللاعب الأول بشر في الأول، والتاني والتالت بوتات.
    expect(find.text('بوت متوسط'), findsNWidgets(2));

    final pill = find.byTooltip('بدّل بشر وبوت').first;
    expect(tester.getSize(pill).height, greaterThanOrEqualTo(40));
    expect(tester.getSize(pill).width, greaterThanOrEqualTo(40));

    await tapFinder(tester, pill);
    expect(find.text('بوت متوسط'), findsNWidgets(3));

    await tapFinder(tester, pill);
    expect(find.text('بوت متوسط'), findsNWidgets(2));
    expect(find.text('بشر'), findsNWidgets(2));
  });

  testWidgets('مستوى البوتات واحد وبيتطبق على كل البوتات', (tester) async {
    final settings = await pumpSetup(tester);
    await addPlayer(tester, bot: true);
    expect(find.text('بوت قرد ذكي'), findsNothing);

    await tapText(tester, 'قرد ذكي');
    expect(
      tester
          .widget<ChoicePill>(find.widgetWithText(ChoicePill, 'قرد ذكي'))
          .selected,
      isTrue,
    );
    expect(find.text('بوت قرد ذكي'), findsNWidgets(3));

    final configs = await startGame(tester);
    expect(configs.length, 5);
    final bots = configs.where((c) => c.isBot).toList();
    expect(bots.map((c) => c.name), ['بابون', 'موزة', 'نسناس']);
    expect(bots.every((c) => c.difficulty == BotDifficulty.hard), isTrue);
    expect(configs.where((c) => !c.isBot).length, 2);
    expect(settings.turnSeconds, 10);
  });

  testWidgets('وقت الدور بيحدّث الإعدادات', (tester) async {
    final settings = await pumpSetup(tester);
    expect(
      tester
          .widget<ChoicePill>(find.widgetWithText(ChoicePill, '١٠ث'))
          .selected,
      isTrue,
    );

    await tapText(tester, '٥ث');
    expect(settings.turnSeconds, 5);
    expect(
      tester.widget<ChoicePill>(find.widgetWithText(ChoicePill, '٥ث')).selected,
      isTrue,
    );
    expect(
      tester
          .widget<ChoicePill>(find.widgetWithText(ChoicePill, '١٠ث'))
          .selected,
      isFalse,
    );

    await tapText(tester, 'دقيقة');
    expect(settings.turnSeconds, 60);
    expect(find.text('ورد «أشك» ثابت ١٥ ثانية'), findsOneWidget);
  });

  testWidgets('لو كل اللاعبين بوتات بيظهر تنبيه ومفيش لعب', (tester) async {
    await pumpSetup(tester);
    // نحوّل البشر (الأول والرابع) لبوتات.
    await tapFinder(tester, find.byTooltip('بدّل بشر وبوت').at(0));
    await tapFinder(tester, find.byTooltip('بدّل بشر وبوت').at(3));
    expect(find.text('بشر'), findsNothing);

    await tapText(tester, 'ابدأ اللعب');
    await tester.pump();
    expect(find.text('لازم لاعب بشر واحد على الأقل'), findsOneWidget);
    expect(find.byType(GameScreen), findsNothing);
  });

  testWidgets(
    'الأفاتار بيتحدث وهو بتكتب، ومفيش overflow في 360x640 بـ8 لاعبين',
    (tester) async {
      await pumpSetup(tester, size: const Size(360, 640));
      for (var i = 0; i < 4; i++) {
        await addPlayer(tester);
      }

      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(8));
      for (var i = 0; i < 8; i++) {
        await tester.ensureVisible(fields.at(i));
        await tester.enterText(fields.at(i), longName);
        await tester.pump();
      }
      await tester.ensureVisible(fields.at(0));
      await tester.enterText(fields.at(0), 'سارة');
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(LetterAvatar).first,
          matching: find.text('س'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // الزرار الأساسي لسه ظاهر تحت مع الأسماء الطويلة.
      expect(find.text('ابدأ اللعب'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await saveShot(tester, 'setup_8_360x640');
    },
  );

  testWidgets('لقطة: 4 لاعبين', (tester) async {
    await pumpSetup(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await saveShot(tester, 'setup_4_players');
  });

  testWidgets('لقطة: 8 لاعبين', (tester) async {
    await pumpSetup(tester);
    for (var i = 0; i < 4; i++) {
      await addPlayer(tester);
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await saveShot(tester, 'setup_8_players');
  });
}
