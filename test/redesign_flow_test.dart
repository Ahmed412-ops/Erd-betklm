import 'dart:math';

import 'package:erd_betklm/data/countries_data.dart';
import 'package:erd_betklm/engine/country_bank.dart';
import 'package:erd_betklm/engine/game_engine.dart';
import 'package:erd_betklm/main.dart';
import 'package:erd_betklm/online/room_logic.dart';
import 'package:erd_betklm/online/voice_service.dart';
import 'package:erd_betklm/ui/app_theme.dart';
import 'package:erd_betklm/ui/online/claim_banner.dart';
import 'package:erd_betklm/ui/online/lobby_view.dart';
import 'package:erd_betklm/ui/online/online_finished_view.dart';
import 'package:erd_betklm/ui/online/online_game_view.dart';
import 'package:erd_betklm/ui/online/room_screen.dart';
import 'package:erd_betklm/ui/online/voice_bar.dart';
import 'package:erd_betklm/ui/trap_coin.dart';
import 'package:erd_betklm/ui/widgets/avatars.dart';
import 'package:erd_betklm/ui/widgets/common.dart';
import 'package:erd_betklm/ui/widgets/game_widgets.dart';
import 'package:erd_betklm/ui/widgets/monkey_claim.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/design_shots.dart';

/// أصغر موبايل مدعوم وخط مكبّر: أي overflow بيوقّع الاختبار.
void _smallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(720, 1280);
  tester.view.devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void _keyboard(WidgetTester tester, {required bool open}) {
  tester.view.viewInsets = FakeViewPadding(bottom: open ? 560 : 0);
}

/// الأنيميشن بس؛ مؤقت الدور الدوري بيمنع pumpAndSettle.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 100));
  expect(tester.takeException(), isNull);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _tapText(WidgetTester tester, String text) =>
    _tap(tester, find.text(text));

Finder _squareButton(String tooltip) => find.byWidgetPredicate(
  (w) => w is SquareIconButton && w.tooltip == tooltip,
);

/// من الرئيسية لجيم محلي بـ3 بشر.
Future<void> _startLocalGame(WidgetTester tester) async {
  await _tapText(tester, 'العب محلي');
  expect(find.text('إعداد اللاعبين'), findsOneWidget);
  await _tap(tester, find.text('بوت متوسط').first); // بابون بقى بشر
  await _tap(
    tester,
    find
        .byWidgetPredicate((w) => w is IconButton && w.tooltip == 'شيل اللاعب')
        .at(2), // موزة
  );
  expect(find.text('بوت متوسط'), findsNothing);
  await _tapText(tester, 'ابدأ اللعب');
  expect(find.byType(LetterKeyboard), findsOneWidget);
}

/// حرف، «أشك!»، والمتشكك فيه بيستسلم.
Future<void> _loseRound(WidgetTester tester) async {
  await _tap(
    tester,
    find.descendant(of: find.byType(LetterKeyboard), matching: find.text('م')),
  );
  await _tapText(tester, 'أشك!');
  expect(find.byType(ChallengePanel), findsOneWidget);
  _keyboard(tester, open: true);
  await _settle(tester);
  _keyboard(tester, open: false);
  await _settle(tester);
  await _tapText(tester, 'مش عارف');
}

List<PlayerTile> _tiles(WidgetTester tester) =>
    tester.widgetList<PlayerTile>(find.byType(PlayerTile)).toList();

// ---------- أونلاين ----------

final _bank = CountryBank(allCountries);
int get _now => DateTime.now().millisecondsSinceEpoch;
final _names = [
  for (var i = 0; i < 8; i++) 'عبدالرحمن المصراوي ${'أبتثجحخد'[i]}',
];

RoomData _lobby() {
  var room = createRoom(
    code: 'K7QX2M',
    hostUid: 'u0',
    hostName: _names[0],
    nowMs: _now,
  );
  for (var i = 1; i < 7; i++) {
    room = joinRoom(room, uid: 'u$i', name: _names[i], nowMs: _now);
    room = setReady(room, uid: 'u$i', ready: true);
  }
  return room;
}

RoomData _playing({
  Map<int, int> quarters = const {},
  void Function(GameEngine engine)? play,
}) {
  final room = startGame(
    _lobby(),
    actorUid: 'u0',
    nowMs: _now,
    bank: _bank,
    random: Random(1),
  );
  final engine = room.engine(_bank);
  quarters.forEach((i, q) => engine.players[i].quarters = q);
  engine
    ..currentIndex = 0
    ..letters = 'مال'
    ..lastPlayerId = 6;
  play?.call(engine);
  return room.copyWith(engineJson: engine.toJson(), deadlineMs: _now + 2000);
}

Widget _voiceBar(RoomData room) => VoiceBar(
  room: room,
  voice: const VoiceState(status: VoiceStatus.listenOnly),
  onStart: () {},
  onToggleMute: () {},
);

/// نفس عمود [RoomScreen] وقت اللعب.
Widget _board(RoomData room, String uid) => Scaffold(
  body: SafeArea(
    child: Column(
      children: [
        RoomHeader(code: room.code, onLeave: () {}),
        Expanded(
          child: OnlineGameView(
            room: room,
            engine: room.engine(_bank),
            myUid: uid,
            speakingUids: const {'u1'},
            answerController: TextEditingController(),
            onClaimTrap: () {},
            onLetter: (_) {},
            onChallenge: () {},
            onSubmitAnswer: (_) {},
          ),
        ),
        if (room.trapClaim != null)
          ClaimBanner(room: room, myUid: uid, onVote: (_) {}),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: _voiceBar(room),
        ),
      ],
    ),
  ),
);

Future<void> _show(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(const SizedBox());
  await pumpDesign(tester, child, size: const Size(360, 640));
  await _settle(tester);
}

// ---------- التباين ----------

double _contrast(Color a, Color b) {
  final la = a.computeLuminance() + 0.05;
  final lb = b.computeLuminance() + 0.05;
  return la > lb ? la / lb : lb / la;
}

void main() {
  setUpAll(loadDesignFonts);

  testWidgets('من الرئيسية لجيم محلي والخروج منه', (tester) async {
    _smallPhone(tester);
    await tester.pumpWidget(const ErdBetklmApp());
    await _settle(tester);

    await _tapText(tester, 'القواعد');
    await _tap(tester, _squareButton('رجوع'));
    await _tapText(tester, 'الإعدادات');
    await _tap(tester, _squareButton('رجوع'));
    await _tapText(tester, 'العب أونلاين');
    await _tap(tester, _squareButton('رجوع'));

    await _startLocalGame(tester);
    await _loseRound(tester);
    expect(find.text('الشك في محله!'), findsOneWidget);
    await _tapText(tester, 'تمام، كمّل');

    await _tap(tester, _squareButton('اخرج من الجيم'));
    expect(find.text('تخرج من الجيم؟'), findsOneWidget);
    await _tapText(tester, 'اخرج');
    expect(find.text('إعداد اللاعبين'), findsOneWidget);
    expect(find.byType(LetterKeyboard), findsNothing);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('جيم كامل لحد الفايز وبعدين جيم تاني نضيف', (tester) async {
    _smallPhone(tester);
    await tester.pumpWidget(const ErdBetklmApp());
    await _settle(tester);
    await _startLocalGame(tester);

    // 3 لاعبين: أول قرد كامل بيخلص الجيم، يعني 10 جولات بالكتير.
    for (var i = 0; i < 16; i++) {
      if (find.byType(WinnerView).evaluate().isNotEmpty) break;
      await _loseRound(tester);
      final resume = find.text('تمام، كمّل');
      if (resume.evaluate().isNotEmpty) await _tap(tester, resume);
    }
    expect(find.byType(WinnerView), findsOneWidget);

    await _tapText(tester, 'جيم تاني بنفس الشلة');
    expect(find.byType(WinnerView), findsNothing);
    expect(_tiles(tester), hasLength(3));
    for (final tile in _tiles(tester)) {
      expect(tile.quarters, 0);
      expect(tile.isFullMonkey, isFalse);
    }
    expect(find.text('لسه مفيش دول اتلعبت'), findsOneWidget);
    expect(find.text('ابدأ كلمة جديدة بأي حرف'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('صفحة الوقعة وتأكيدها بخط مكبّر', (tester) async {
    _smallPhone(tester);
    await tester.pumpWidget(const ErdBetklmApp());
    await _settle(tester);
    await _tapText(tester, 'العب محلي');
    // البوتين بقوا بشر: الوقعة في المحلي للبشر بس.
    await _tap(tester, find.text('بوت متوسط').first);
    await _tap(tester, find.text('بوت متوسط').first);
    await _tapText(tester, 'ابدأ اللعب');

    final claim = find.text('وقعته! رد عليا');
    for (var i = 0; i < 24; i++) {
      if (claim.evaluate().isNotEmpty) break;
      await _loseRound(tester);
      final resume = find.text('تمام، كمّل');
      if (resume.evaluate().isNotEmpty) await _tap(tester, resume);
    }
    await _tap(tester, claim);
    expect(find.byType(MonkeyClaimPicker), findsOneWidget);
    await _tap(
      tester,
      find.descendant(
        of: find.byType(MonkeyClaimPicker),
        matching: find.byType(ChunkyButton),
      ),
    );
    await _tapText(tester, 'أيوه، رد عليه');
    expect(find.text('القرد اتكلم ووقّعه!'), findsOneWidget);
    await _tapText(tester, 'تمام، كمّل');
    expect(find.byType(MonkeyClaimPicker), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('شاشات الأونلاين من غير overflow بخط مكبّر', (tester) async {
    _smallPhone(tester);
    final lobby = _lobby();
    for (final uid in ['u0', 'u1']) {
      await _show(
        tester,
        Scaffold(
          body: SafeArea(
            child: LobbyView(
              room: lobby,
              myUid: uid,
              isHost: uid == 'u0',
              onKick: (_) {},
              onAddBot: (_) {},
              onStart: () {},
              onSetReady: (_) {},
              onLeave: () {},
              voiceBar: _voiceBar(lobby),
            ),
          ),
        ),
      );
    }

    await _show(tester, _board(_playing(), 'u0'));
    await _show(tester, _board(_playing(quarters: {1: 4}), 'u1'));

    final challenge = _playing(play: (e) => e.challenge());
    final challenged = challenge.engine(_bank).challengedId!;
    await _show(tester, _board(challenge, 'u$challenged'));

    final voting = startVoiceTrapClaim(
      _playing(quarters: {3: 4}),
      monkeyUid: 'u3',
      replierUid: 'u1',
      nowMs: _now,
      bank: _bank,
    );
    await _show(tester, _board(voting, 'u0'));
    var result = voting;
    for (final uid in voting.trapClaim!.witnessUids) {
      if (result.trapClaim?.phase != TrapClaimPhase.voting) break;
      result = voteVoiceTrap(
        result,
        witnessUid: uid,
        yes: true,
        nowMs: _now,
        bank: _bank,
        random: Random(1),
      );
    }
    expect(result.trapClaim?.phase, TrapClaimPhase.result);
    await _show(tester, _board(result, 'u0'));

    final engine = _playing().engine(_bank);
    await _show(
      tester,
      Scaffold(
        body: SafeArea(
          child: OnlineFinishedView(
            engine: engine,
            isHost: true,
            onBackToLobby: () {},
          ),
        ),
      ),
    );
    await _show(
      tester,
      OnlineClaimPage(
        monkeyName: _names[3],
        targets: [
          for (var i = 0; i < 3; i++)
            ClaimTarget(name: _names[i], quarters: i, colorIndex: i),
        ],
        onClose: () {},
        onConfirm: (_) {},
      ),
    );
    await _show(
      tester,
      Stack(
        children: [
          const Scaffold(),
          TrapCoinOverlay(
            resultMonkey: true,
            yesCount: 3,
            noCount: 3,
            phaseExpiresMs: 0,
            totalMs: trapCoinFlipMs,
            debugElapsedMs: trapCoinFlipMs,
            monkeyName: _names[3],
            replierName: _names[1],
          ),
        ],
      ),
    );
    await _show(tester, const Scaffold(body: VoicePromptDialog()));
    await tester.pumpWidget(const SizedBox());
  });

  test('تباين ألوان النصوص مع خلفياتها', () {
    const c = AppColors.yellow;
    // (نص، خلفية): النص العادي 4.5 على الأقل.
    const normal = [
      (AppColors.ink, c),
      (AppColors.ink, AppColors.cream),
      (AppColors.ink, AppColors.creamLight),
      (AppColors.ink, AppColors.leaf),
      (AppColors.inkSoft, c),
      (AppColors.inkSoft, AppColors.cream),
      (AppColors.inkSoft, AppColors.creamLight),
      (AppColors.inkSoft, AppColors.leaf),
      (AppColors.coralDark, c),
      (AppColors.coralDark, AppColors.cream),
      (AppColors.green, c),
      (AppColors.green, AppColors.cream),
      (c, AppColors.green),
      (c, AppColors.brown),
      (c, AppColors.ink),
      (AppColors.cream, AppColors.brown),
      (AppColors.cream, AppColors.ink),
      (AppColors.creamLight, AppColors.brown),
      (AppColors.outline, AppColors.ink),
    ];
    for (final (text, background) in normal) {
      expect(
        _contrast(text, background),
        greaterThanOrEqualTo(4.5),
        reason: '$text على $background',
      );
    }
    for (final player in AppColors.players) {
      expect(_contrast(AppColors.ink, player), greaterThanOrEqualTo(4.5));
    }
    // حروف كبيرة وتقيلة (18+): زرار «أشك!» وبلاطة آخر حرف.
    expect(_contrast(AppColors.ink, AppColors.coral), greaterThanOrEqualTo(3));
    // اسم القرد الكامل أو اللي خرج باهت بس لسه مقروء.
    final faded = Color.alphaBlend(
      AppColors.ink.withValues(alpha: PlayerTile.fadedNameOpacity),
      c,
    );
    expect(_contrast(faded, c), greaterThanOrEqualTo(4.5));
  });
}
