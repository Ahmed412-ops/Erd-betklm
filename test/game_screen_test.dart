import 'package:erd_betklm/engine/game_engine.dart';
import 'package:erd_betklm/ui/app_theme.dart';
import 'package:erd_betklm/ui/game_screen.dart';
import 'package:erd_betklm/ui/letters_display.dart';
import 'package:erd_betklm/ui/widgets/avatars.dart';
import 'package:erd_betklm/ui/widgets/common.dart';
import 'package:erd_betklm/ui/widgets/game_widgets.dart';
import 'package:erd_betklm/ui/widgets/monkey_claim.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/design_shots.dart';

const _small = Size(360, 640);
const _design = Size(390, 844);
const _sizes = {'': _design, '_small': _small};

const _humans = [
  PlayerConfig(name: 'نديم'),
  PlayerConfig(name: 'سارة'),
  PlayerConfig(name: 'بابون'),
  PlayerConfig(name: 'أحمد'),
];
const _longName = 'عبدالرحمن المصري ابو';

GameSettings _settings() => GameSettings()
  ..turnSeconds = 5
  ..music = false
  ..sound = false;

Future<GameSettings> _start(
  WidgetTester tester, {
  List<PlayerConfig> configs = _humans,
  Size size = _design,
}) async {
  final settings = _settings();
  await pumpDesign(
    tester,
    GameScreen(configs: configs, settings: settings),
    size: size,
  );
  await tester.pump();
  return settings;
}

/// يقفل الشاشة ويعدّي أي صوت مؤجل.
Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// الأنيميشن بس؛ المؤقت الدوري بيمنع pumpAndSettle.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await _settle(tester);
}

/// find.byTooltip بيدوّر على Tooltip بتاع flutter/material مش material_ui.
Finder _button(String tooltip) => find.byWidgetPredicate(
  (w) => w is SquareIconButton && w.tooltip == tooltip,
);

Future<void> _tapLetter(WidgetTester tester, String letter) async {
  await tester.tap(
    find.descendant(
      of: find.byType(LetterKeyboard),
      matching: find.text(letter),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

TurnCard _card(WidgetTester tester) => tester.widget(find.byType(TurnCard));
String _current(WidgetTester tester) =>
    _card(tester).title.replaceFirst('الدور على ', '');
String _letters(WidgetTester tester) =>
    tester.widget<LettersDisplay>(find.byType(LettersDisplay)).letters;
int _quarters(WidgetTester tester, String name) => tester
    .widget<PlayersStrip>(find.byType(PlayersStrip))
    .tiles
    .firstWhere((t) => t.name == name)
    .quarters;

/// الوقت يخلص على اللي عليه الدور، ويقفل الإعلان لو ظهر.
Future<void> _timeout(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 5200));
  await _settle(tester);
  if (find.text('تمام، كمّل').evaluate().isNotEmpty) {
    await _tapText(tester, 'تمام، كمّل');
  }
}

/// يخلي اللي عليه الدور قرد كامل ويرجّع اسمه.
Future<String> _makeMonkey(WidgetTester tester) async {
  final name = _current(tester);
  for (var i = 0; i < 4; i++) {
    await _timeout(tester);
  }
  return name;
}

void _expectInside(WidgetTester tester, Finder finder, Size size) {
  final rect = tester.getRect(finder);
  expect(rect.top, greaterThanOrEqualTo(0));
  expect(rect.bottom, lessThanOrEqualTo(size.height));
}

void main() {
  setUpAll(loadDesignFonts);

  testWidgets('حرف بينقل الدور ويبان مين زوّده', (tester) async {
    await _start(tester);
    final first = _current(tester);
    expect(_card(tester).subtitle, 'ابدأ كلمة جديدة بأي حرف');
    expect(
      tester.widget<ChunkyButton>(find.byType(ChunkyButton)).onPressed,
      isNull,
    );
    await _tapLetter(tester, 'م');
    final second = _current(tester);
    final order = [for (final p in _humans) p.name];
    expect(second, order[(order.indexOf(first) + 1) % order.length]);
    expect(_letters(tester), 'م');
    expect(_card(tester).subtitle, 'زوّد حرف... أو اشك في $first');
    expect(
      find.text('آخر حرف «م» من $first · لسه مفيش دول اتلعبت'),
      findsOneWidget,
    );
    await _end(tester);
  });

  for (final (answer, title, loserIsChallenger) in const [
    ('ماليزيا', 'الشك كان غلط!', true),
    (null, 'الشك في محله!', false),
  ]) {
    testWidgets('أشك: $title', (tester) async {
      await _start(tester);
      final challenged = _current(tester);
      await _tapLetter(tester, 'م');
      final challenger = _current(tester);
      await tester.tap(find.text('أشك!'));
      await _settle(tester);
      expect(find.text('$challenger شك في $challenged!'), findsOneWidget);
      expect(find.byType(LetterKeyboard), findsNothing);
      if (answer == null) {
        await _tapText(tester, 'مش عارف');
      } else {
        await tester.enterText(find.byType(TextField), answer);
        await _tapText(tester, 'دي الدولة');
      }
      expect(find.text(title), findsOneWidget);
      await _tapText(tester, 'تمام، كمّل');
      final loser = loserIsChallenger ? challenger : challenged;
      expect(_quarters(tester, loser), 1);
      expect(_current(tester), loserIsChallenger ? challenged : challenger);
      await _end(tester);
    });
  }

  testWidgets('سؤال الخروج بيوقف الوقت ويكمّل من مكانه', (tester) async {
    await _start(tester);
    final player = _current(tester);
    await tester.pump(const Duration(milliseconds: 1500));
    final before = _card(tester).fraction;
    // رجوع الموبايل بيفتح نفس السؤال.
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.text('كمّل اللعب'), findsOneWidget);
    await tester.pump(const Duration(seconds: 20));
    expect(_card(tester).fraction, before);
    await _tapText(tester, 'كمّل اللعب');
    expect(find.text('كمّل اللعب'), findsNothing);
    expect(_current(tester), player);
    expect(_card(tester).fraction, lessThan(before));
    expect(_card(tester).fraction, greaterThan(before - .15));
    // والوقت بيخلص عادي بعدها.
    await tester.pump(const Duration(milliseconds: 3600));
    await _settle(tester);
    expect(find.text('الوقت خلص!'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('جيم جديد من سؤال الخروج بيصفّر الجيم', (tester) async {
    await _start(tester);
    final loser = _current(tester);
    await _timeout(tester);
    expect(_quarters(tester, loser), 1);
    await _tapLetter(tester, 'م');
    await tester.tap(_button('اخرج من الجيم'));
    await _settle(tester);
    await _tapText(tester, 'جيم جديد');
    expect(_quarters(tester, loser), 0);
    expect(_letters(tester), '');
    expect(_card(tester).fraction, greaterThan(.85));
    await _end(tester);
  });

  testWidgets('اخرج بيرجع للشاشة اللي قبل ومفيش أدوار بعده', (tester) async {
    await pumpDesign(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  GameScreen(configs: _humans, settings: _settings()),
            ),
          ),
          child: const Text('افتح'),
        ),
      ),
    );
    await _tapText(tester, 'افتح');
    await tester.tap(_button('اخرج من الجيم'));
    await _settle(tester);
    await _tapText(tester, 'اخرج');
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsNothing);
    expect(find.text('افتح'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('دور البوت ما بيعلقش بعد سؤال الخروج', (tester) async {
    await _start(
      tester,
      configs: const [
        PlayerConfig(name: 'ميمون', isBot: true),
        PlayerConfig(name: 'شيتا', isBot: true),
        PlayerConfig(name: 'بابون', isBot: true),
      ],
    );
    expect(_card(tester).subtitle, 'البوت بيفكر...');
    await tester.tap(_button('اخرج من الجيم'));
    await _settle(tester);
    await tester.pump(const Duration(seconds: 8));
    expect(_letters(tester), '');
    await _tapText(tester, 'كمّل اللعب');
    await tester.pump(const Duration(milliseconds: 1900));
    expect(_letters(tester), isNotEmpty);
    await _end(tester);
  });

  testWidgets('رد البوت على أشك بيستنى سؤال الخروج', (tester) async {
    await _start(
      tester,
      configs: const [
        PlayerConfig(name: 'نديم'),
        PlayerConfig(name: 'شيتا', isBot: true),
        PlayerConfig(name: 'بابون', isBot: true),
      ],
    );
    // نلعب لحد ما بوت يزوّد حرف قبل البشري، وساعتها البشري يشك.
    for (var i = 0; i < 80; i++) {
      if (find.text('تمام، كمّل').evaluate().isNotEmpty) {
        await _tapText(tester, 'تمام، كمّل');
      } else if (find.text('مش عارف').evaluate().isNotEmpty) {
        await _tapText(tester, 'مش عارف');
      } else if (find.byType(TurnCard).evaluate().isNotEmpty &&
          _current(tester) == 'نديم') {
        if (_letters(tester).isNotEmpty) {
          await tester.tap(find.text('أشك!'));
          await tester.pump();
          break;
        }
        await _tapLetter(tester, 'م');
      } else {
        await tester.pump(const Duration(milliseconds: 500));
      }
    }
    expect(find.text('البوت بيفكر...'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(_button('اخرج من الجيم'));
    await _settle(tester);
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('تمام، كمّل'), findsNothing);
    await _tapText(tester, 'كمّل اللعب');
    await tester.pump(const Duration(seconds: 3));
    await _settle(tester);
    expect(find.text('تمام، كمّل'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('زرار الصوت بيقفل ويفتح المؤثرات', (tester) async {
    final settings = await _start(tester);
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
    await tester.tap(_button('شغّل المؤثرات'));
    await tester.pump();
    expect(settings.sound, isTrue);
    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
    // التغيير من برا الشاشة بيبان برضه.
    settings.setSound(false);
    await tester.pump();
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
    await _end(tester);
  });

  testWidgets('الوقعة من الأول للآخر', (tester) async {
    await _start(tester);
    expect(find.text('وقعته! رد عليا'), findsNothing);
    final monkey = await _makeMonkey(tester);
    expect(find.text('وقعته! رد عليا'), findsOneWidget);
    final replier = _current(tester);
    final before = _card(tester).fraction;

    // «ما ردش» بيرجّع اللعب زي ما كان.
    for (final yes in [false, true]) {
      await _tapText(tester, 'وقعته! رد عليا');
      expect(find.text('$monkey بقى قرد كامل'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      await _tapText(tester, replier);
      await _tapText(tester, 'وقعته! رد عليا');
      expect(
        find.text(
          'لاعب تاني غير $monkey و$replier '
          'يدوس تأكيد لو $replier رد فعلًا على القرد.',
        ),
        findsOneWidget,
      );
      await _tapText(tester, yes ? 'أيوه، رد عليه' : 'لا، ما ردش');
      if (!yes) {
        expect(_quarters(tester, monkey), 4);
        expect(_current(tester), replier);
        expect(_card(tester).fraction, greaterThan(before - .3));
      }
    }
    expect(find.text('القرد اتكلم ووقّعه!'), findsOneWidget);
    await _tapText(tester, 'تمام، كمّل');
    expect(_quarters(tester, monkey), 3);
    expect(_quarters(tester, replier), 1);
    expect(_current(tester), monkey);
    await _end(tester);
  });

  testWidgets('كذا قرد كامل: الاختيار بيغيّر العنوان ويوصل صح', (tester) async {
    await _start(
      tester,
      configs: const [
        ..._humans,
        PlayerConfig(name: _longName),
      ],
      size: _small,
    );
    final monkeys = {await _makeMonkey(tester), await _makeMonkey(tester)};
    await _tapText(tester, 'وقعته! رد عليا');
    expect(find.text('مين القرد الكامل اللي وقّعه؟'), findsOneWidget);
    final shown = monkeys.firstWhere(
      (m) => find.text('$m بقى قرد كامل').evaluate().isNotEmpty,
    );
    final other = monkeys.firstWhere((m) => m != shown);
    await tester.tap(find.widgetWithText(ChoicePill, other));
    await _settle(tester);
    expect(find.text('$other بقى قرد كامل'), findsOneWidget);
    await saveShot(tester, 'claim_two_monkeys_small');
    await _tapText(tester, 'وقعته! رد عليا');
    await _tapText(tester, 'أيوه، رد عليه');
    await _tapText(tester, 'تمام، كمّل');
    expect(_quarters(tester, other), 3);
    expect(_quarters(tester, shown), 4);
    await _end(tester);
  });

  testWidgets('اختيار الوقعة: من غير مختار أول ما يفتح', (tester) async {
    int? confirmed;
    await pumpDesign(
      tester,
      Scaffold(
        body: MonkeyClaimPicker(
          monkeyName: 'أحمد',
          initialTarget: null,
          targets: const [
            ClaimTarget(name: 'نديم', quarters: 2, colorIndex: 4),
            ClaimTarget(name: 'سارة', quarters: 0, colorIndex: 6),
          ],
          onConfirm: (i) => confirmed = i,
        ),
      ),
    );
    await _tapText(tester, 'وقعته! رد عليا');
    expect(confirmed, isNull);
    await _tapText(tester, 'سارة');
    await _tapText(tester, 'وقعته! رد عليا');
    expect(confirmed, 1);
  });

  for (final MapEntry(key: suffix, value: size) in _sizes.entries) {
    testWidgets('لقطات اللعب $size', (tester) async {
      await _start(tester, size: size);
      void fits() {
        _expectInside(tester, find.text('أشك!'), size);
        expect(find.text('أشك!').hitTestable(), findsOneWidget);
        _expectInside(tester, find.byType(LetterKeyboard), size);
        _expectInside(tester, find.byType(LettersDisplay), size);
      }

      await tester.pump(const Duration(milliseconds: 1500));
      fits();
      await saveShot(tester, 'fresh$suffix');
      for (final letter in ['م', 'ا', 'ل']) {
        await _tapLetter(tester, letter);
      }
      await tester.pump(const Duration(milliseconds: 1500));
      fits();
      await saveShot(tester, 'mid_word$suffix');

      await tester.tap(_button('اخرج من الجيم'));
      await _settle(tester);
      await saveShot(tester, 'exit$suffix');
      await _tapText(tester, 'كمّل اللعب');

      await _tapText(tester, 'أشك!');
      await tester.enterText(find.byType(TextField), 'ماليزيا');
      await tester.pump(const Duration(milliseconds: 1000));
      await saveShot(tester, 'challenge$suffix');
      await tester.ensureVisible(find.text('دي الدولة'));
      await _tapText(tester, 'دي الدولة');
      await saveShot(tester, 'event$suffix');
      await _tapText(tester, 'تمام، كمّل');
      expect(find.text('دول اتلعبت ١ من ١٩٤'), findsOneWidget);

      await _makeMonkey(tester);
      await _tapLetter(tester, 'ن');
      fits();
      _expectInside(tester, find.text('وقعته! رد عليا'), size);
      await saveShot(tester, 'with_claim$suffix');
      await _tapText(tester, 'وقعته! رد عليا');
      await tester.pump(const Duration(milliseconds: 400));
      await saveShot(tester, 'claim$suffix');
      await _tapText(tester, 'وقعته! رد عليا');
      await saveShot(tester, 'claim_confirm$suffix');
      await _tapText(tester, 'لا، ما ردش');

      for (var i = 0; i < 2; i++) {
        await _makeMonkey(tester);
      }
      expect(find.text('الفائز'), findsOneWidget);
      final view = tester.widget<WinnerView>(find.byType(WinnerView));
      expect(view.standings.first.name, view.winnerName);
      expect(view.standings.first.isFullMonkey, isFalse);
      expect(view.challengesCount, 1);
      expect(view.countriesPlayed, 1);
      await saveShot(tester, 'winner$suffix');

      await tester.ensureVisible(find.text('جيم تاني بنفس الشلة'));
      await tester.pump();
      await _tapText(tester, 'جيم تاني بنفس الشلة');
      expect(_quarters(tester, 'نديم'), 0);
      expect(_letters(tester), '');
      await _end(tester);
    });

    testWidgets('8 لاعبين بأسماء طويلة $size', (tester) async {
      await _start(
        tester,
        configs: [
          for (var i = 0; i < 8; i++) const PlayerConfig(name: _longName),
        ],
        size: size,
      );
      for (final letter in ['ب', 'و', 'ر', 'ك', 'ي', 'ن', 'ا', 'ف']) {
        await _tapLetter(tester, letter);
      }
      expect(_letters(tester).length, 8);
      _expectInside(tester, find.text('أشك!'), size);
      _expectInside(tester, find.byType(LetterKeyboard), size);
      await saveShot(tester, 'long$suffix');
      await _tapText(tester, 'أشك!');
      await _tapText(tester, 'مش عارف');
      await _tapText(tester, 'تمام، كمّل');
      await _makeMonkey(tester);
      await _tapText(tester, 'وقعته! رد عليا');
      await tester.pump(const Duration(milliseconds: 400));
      await saveShot(tester, 'claim_long$suffix');
      expect(tester.takeException(), isNull);
      await _end(tester);
    });
  }
}
