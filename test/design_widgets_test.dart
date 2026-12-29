import 'package:erd_betklm/engine/normalize.dart';
import 'package:erd_betklm/ui/app_theme.dart';
import 'package:erd_betklm/ui/letters_display.dart';
import 'package:erd_betklm/ui/widgets/avatars.dart';
import 'package:erd_betklm/ui/widgets/common.dart';
import 'package:erd_betklm/ui/widgets/game_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/design_shots.dart';

const small = Size(360, 640);

/// اسم 20 حرف، أطول حاجة مسموحة.
const longName = 'عبدالرحمن المصراوي ا';

Widget page(Widget child) => Scaffold(body: SafeArea(child: child));

PlayerTile tile(
  int i, {
  String name = longName,
  bool current = false,
  int quarters = 1,
  bool full = false,
}) => PlayerTile(
  name: name,
  quarters: quarters,
  colorIndex: i,
  isCurrent: current,
  isFullMonkey: full,
  speaking: i == 1,
  left: i == 2,
);

List<StandingRow> standings(int count) => [
  for (var i = 0; i < count; i++)
    StandingRow(
      name: longName,
      quarters: i == 0 ? 3 : 4,
      colorIndex: i,
      isFullMonkey: i != 0,
    ),
];

void main() {
  testWidgets('الصفر بيتكتب كلمة أو أيقونة، مش «٠» اللي شكله نقطة', (t) async {
    expect(arCount(0), 'صفر');
    expect(arCount(12), '١٢');
    await pumpDesign(
      t,
      const Scaffold(
        body: Column(
          children: [
            TimerRing(fraction: 0, seconds: 0),
            TimeBar(fraction: 0, seconds: 0),
          ],
        ),
      ),
    );
    expect(find.byIcon(Icons.timer_off_rounded), findsOneWidget);
    expect(find.text('صفر ث'), findsOneWidget);
    expect(find.textContaining('٠'), findsNothing);
  });

  setUpAll(loadDesignFonts);

  testWidgets('الزرار المقفول مش بيتداس والمفتوح بيتداس', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    Future<void> show(VoidCallback? onPressed) => pumpDesign(
      tester,
      page(
        Column(
          children: [
            ChunkyButton(label: 'بارز', onPressed: onPressed),
            OutlineButton2(label: 'مسطح', onPressed: onPressed),
          ],
        ),
      ),
    );

    await show(null);
    await tester.tap(find.text('بارز'));
    await tester.tap(find.text('مسطح'));
    expect(taps, 0);
    expect(
      tester.getSemantics(find.text('بارز')),
      isSemantics(label: 'بارز', isButton: true, isEnabled: false),
    );

    await show(() => taps++);
    await tester.tap(find.text('بارز'));
    await tester.tap(find.text('مسطح'));
    await tester.pumpAndSettle();
    expect(taps, 2);
    expect(
      tester.getSemantics(find.text('بارز')),
      isSemantics(isButton: true, isEnabled: true, hasTapAction: true),
    );
    handle.dispose();
  });

  test('ألوان البادجات الباهتة بتبقى مقروءة على الكريمي', () {
    for (final color in [...AppColors.players, AppColors.violet]) {
      final text = readableOn(color, AppColors.cream).computeLuminance();
      final back = AppColors.cream.computeLuminance();
      expect((back + .05) / (text + .05), greaterThanOrEqualTo(4.5));
    }
  });

  testWidgets('الكيبورد بيبلّغ كل الحروف والمفاتيح مش صغيرة', (tester) async {
    final got = <String>[];
    Future<void> show(bool enabled) => pumpDesign(
      tester,
      page(
        Padding(
          padding: const EdgeInsets.all(20),
          child: LetterKeyboard(enabled: enabled, onLetter: got.add),
        ),
      ),
      size: small,
    );

    await show(true);
    for (final letter in keyboardLetters) {
      await tester.tap(find.text(letter));
    }
    await tester.pumpAndSettle();
    expect(got, keyboardLetters);
    expect(
      tester.getSize(find.byType(RaisedFace).first).height,
      greaterThanOrEqualTo(40),
    );
    // RTL: أول حرف على اليمين.
    expect(
      tester.getCenter(find.text('ا')).dx,
      greaterThan(tester.getCenter(find.text('خ')).dx),
    );

    got.clear();
    await show(false);
    await tester.tap(find.text('ا'));
    expect(got, isEmpty);
  });

  group('شاشة الشك', () {
    late TextEditingController controller;
    late List<String> submitted;
    late int gaveUp;

    setUp(() {
      controller = TextEditingController();
      submitted = [];
      gaveUp = 0;
    });
    tearDown(() => controller.dispose());

    Widget panel({bool canAnswer = true, String name = 'سارة'}) => page(
      ChallengePanel(
        challengerName: name == longName ? longName : 'نديم',
        challengedName: name,
        letters: 'مال',
        fraction: .8,
        seconds: 12,
        canAnswer: canAnswer,
        controller: controller,
        onSubmit: submitted.add,
        onGiveUp: () => gaveUp++,
        waitingText: 'البوت بيفكر...',
      ),
    );

    testWidgets('الرد والاستسلام', (tester) async {
      await pumpDesign(tester, panel());
      await tester.enterText(find.byType(TextField), 'ماليزيا');
      await tester.tap(find.text('دي الدولة'));
      expect(submitted, ['ماليزيا']);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      expect(submitted, ['ماليزيا', 'ماليزيا']);
      await tester.tap(find.text('مش عارف'));
      expect(gaveUp, 1);
      await tester.pumpAndSettle();
      await saveShot(tester, 'challenge');
    });

    testWidgets('اللي بيتفرج يشوف الانتظار بس', (tester) async {
      await pumpDesign(tester, panel(canAnswer: false));
      expect(find.text('البوت بيفكر...'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('دي الدولة'), findsNothing);
      await saveShot(tester, 'challenge_waiting');
    });

    testWidgets('كيبورد الموبايل بيفتح من غير ما الخانة تضيع', (tester) async {
      await pumpDesign(tester, panel(name: longName), size: small);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'مال');
      await saveShot(tester, 'challenge_small');
      tester.view.viewInsets = const FakeViewPadding(bottom: 560);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(controller.text, 'مال');
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(
        tester.getRect(find.byType(TextField)).bottom,
        lessThanOrEqualTo(360),
      );
      await tester.tap(find.text('دي الدولة'));
      expect(submitted, ['مال']);
      await saveShot(tester, 'challenge_keyboard');
    });
  });

  testWidgets('شريط 8 لاعبين بأسماء طويلة بيتحرك للي عليه الدور', (
    tester,
  ) async {
    Future<void> show(int current) => pumpDesign(
      tester,
      page(
        PlayersStrip(
          currentIndex: current,
          tiles: [
            for (var i = 0; i < 8; i++)
              tile(i, current: i == current, full: i == 3),
          ],
        ),
      ),
      size: small,
    );
    Rect rectOf(int i) => tester.getRect(find.byType(PlayerTile).at(i));

    await show(0);
    expect(tester.takeException(), isNull);
    expect(rectOf(0).right, 340);
    expect(rectOf(7).left, lessThan(0));

    await show(7);
    await tester.pumpAndSettle();
    expect(rectOf(7).left, greaterThanOrEqualTo(0));
    await saveShot(tester, 'strip_8');

    await show(4);
    await tester.pumpAndSettle();
    expect(rectOf(4).center.dx, moreOrLessEquals(180, epsilon: 1));
  });

  testWidgets('4 لاعبين بيقسموا العرض', (tester) async {
    await pumpDesign(
      tester,
      page(PlayersStrip(tiles: [for (var i = 0; i < 4; i++) tile(i)])),
      size: small,
    );
    expect(tester.takeException(), isNull);
    final widths = [
      for (var i = 0; i < 4; i++)
        tester.getSize(find.byType(PlayerTile).at(i)).width,
    ];
    expect(widths, everyElement(widths.first));
    expect(tester.getRect(find.byType(PlayerTile).at(3)).left, 20);
  });

  testWidgets('آخر الجيم بـ 8 لاعبين على شاشة صغيرة', (tester) async {
    var again = 0;
    await pumpDesign(
      tester,
      page(
        WinnerView(
          winnerName: longName,
          winnerColorIndex: 0,
          standings: standings(8),
          countriesPlayed: 17,
          challengesCount: 5,
          actions: ChunkyButton(label: 'تاني', onPressed: () => again++),
        ),
      ),
      size: small,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('الفائز'), findsOneWidget);
    expect(find.text('١٧'), findsOneWidget);
    await saveShot(tester, 'winner_small');
    await tester.scrollUntilVisible(
      find.text('تاني'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('تاني'));
    expect(again, 1);
  });

  testWidgets('من غير فايز ومن غير عدد الشك', (tester) async {
    await pumpDesign(
      tester,
      page(
        WinnerView(
          winnerName: null,
          winnerColorIndex: 0,
          standings: standings(3),
          countriesPlayed: 4,
          actions: const SizedBox(),
        ),
      ),
    );
    expect(find.text('خلص الجيم'), findsOneWidget);
    expect(find.text('الفائز'), findsNothing);
    expect(find.text('مرة حد قال «أشك»'), findsNothing);
    await saveShot(tester, 'no_winner');
  });

  testWidgets('إعلان الحدث ما بيتقفلش غير بالزرار', (tester) async {
    await pumpDesign(
      tester,
      page(
        Builder(
          builder: (context) => ChunkyButton(
            label: 'افتح',
            onPressed: () => showEventDialog(
              context,
              title: 'الشك كان غلط!',
              body: 'سارة كان قاصد «ماليزيا»، ونديم لبس ربع قرد.',
              icon: Icons.check_rounded,
              accent: AppColors.green,
            ),
          ),
        ),
      ),
      size: small,
    );
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
    await saveShot(tester, 'event_dialog');
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('الشك كان غلط!'), findsOneWidget);
    await tester.tap(find.text('تمام، كمّل'));
    await tester.pumpAndSettle();
    expect(find.text('الشك كان غلط!'), findsNothing);
  });

  // ---------- صفحات للمقارنة بالديزاين ----------
  testWidgets('معرض: شاشة اللعب', (tester) async {
    for (final (name, size) in [
      ('game', const Size(390, 844)),
      ('game_small', small),
    ]) {
      await pumpDesign(
        tester,
        page(
          Column(
            spacing: 12,
            children: [
              PlayersStrip(
                tiles: [
                  tile(1, name: 'نديم', current: true),
                  tile(4, name: 'سارة', quarters: 2),
                  tile(3, name: 'بابون', quarters: 0),
                  tile(0, name: 'أحمد', full: true),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    spacing: 12,
                    children: [
                      const TurnCard(
                        title: 'الدور على نديم',
                        subtitle: 'زوّد حرف... أو اشك في سارة',
                        fraction: .7,
                        seconds: 7,
                      ),
                      const LettersDisplay(
                        letters: 'مال',
                        big: true,
                        showNext: true,
                      ),
                      ChunkyButton(
                        label: 'أشك!',
                        icon: Icons.search_rounded,
                        style: ChunkyStyle.danger,
                        onPressed: () {},
                      ),
                      const Spacer(),
                      LetterKeyboard(enabled: true, onLetter: (_) {}),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        size: size,
      );
      expect(tester.takeException(), isNull);
      await saveShot(tester, name);
    }
  });

  testWidgets('معرض: الفايز', (tester) async {
    await pumpDesign(
      tester,
      page(
        WinnerView(
          winnerName: 'سارة',
          winnerColorIndex: 2,
          standings: const [
            StandingRow(
              name: 'سارة',
              quarters: 3,
              colorIndex: 2,
              isFullMonkey: false,
            ),
            StandingRow(
              name: 'نديم',
              quarters: 4,
              colorIndex: 1,
              isFullMonkey: true,
            ),
            StandingRow(
              name: 'أحمد',
              quarters: 4,
              colorIndex: 0,
              isFullMonkey: true,
            ),
            StandingRow(
              name: 'بابون',
              quarters: 4,
              colorIndex: 3,
              isFullMonkey: true,
            ),
          ],
          countriesPlayed: 17,
          challengesCount: 5,
          actions: Column(
            spacing: 8,
            children: [
              ChunkyButton(label: 'جيم تاني بنفس الشلة', onPressed: () {}),
              OutlineButton2(label: 'الرئيسية', onPressed: () {}),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await saveShot(tester, 'winner');
  });

  testWidgets('معرض: الأساسيات', (tester) async {
    await pumpDesign(
      tester,
      Scaffold(
        body: LeafBackground(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                spacing: 12,
                children: [
                  ScreenHeader(
                    title: 'إعداد اللاعبين',
                    onBack: () {},
                    trailing: SquareIconButton(
                      icon: Icons.volume_up_outlined,
                      onPressed: () {},
                      tooltip: 'الصوت',
                    ),
                  ),
                  const MonkeyBadge(talking: true, bubbleText: 'رد عليا!'),
                  CreamCard(
                    child: Row(
                      spacing: 8,
                      children: [
                        const LetterAvatar(name: 'أحمد', colorIndex: 0),
                        for (final (label, color) in [
                          ('بشر', AppColors.inkSoft),
                          ('جاهز', AppColors.players[2]),
                          ('بوت', AppColors.violet),
                        ])
                          StatusPill(label: label, color: color),
                        const StatusPill(
                          label: 'جاهز',
                          color: AppColors.green,
                          filled: true,
                        ),
                      ],
                    ),
                  ),
                  Row(
                    spacing: 10,
                    children: [
                      for (final (label, icon) in [
                        ('ضيف لاعب', Icons.add_rounded),
                        ('ضيف بوت', Icons.smart_toy_outlined),
                      ])
                        Expanded(
                          child: OutlineButton2(
                            label: label,
                            icon: icon,
                            dashed: true,
                            onPressed: () {},
                          ),
                        ),
                    ],
                  ),
                  Row(
                    spacing: 8,
                    children: [
                      for (final label in ['سهل', 'متوسط', 'قرد ذكي'])
                        Expanded(
                          child: ChoicePill(
                            label: label,
                            selected: label == 'متوسط',
                            onTap: () {},
                          ),
                        ),
                    ],
                  ),
                  Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: OutlineButton2(
                          label: 'أيوه، رد عليه',
                          color: AppColors.yellow,
                          background: AppColors.green,
                          borderColor: AppColors.green,
                          onPressed: () {},
                        ),
                      ),
                      Expanded(
                        child: OutlineButton2(
                          label: 'لا، ما ردش',
                          color: AppColors.coralDark,
                          borderColor: AppColors.coralDark,
                          onPressed: () {},
                        ),
                      ),
                    ],
                  ),
                  ChunkyButton(label: 'ابدأ اللعب', onPressed: () {}),
                  const ChunkyButton(label: 'مقفول', onPressed: null),
                  const LettersDisplay(letters: '', showNext: true),
                  const TimeBar(fraction: .2, seconds: 3),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await saveShot(tester, 'basics');
  });
}
