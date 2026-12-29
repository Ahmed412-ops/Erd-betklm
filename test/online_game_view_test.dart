import 'dart:math';

import 'package:erd_betklm/data/countries_data.dart';
import 'package:erd_betklm/engine/country_bank.dart';
import 'package:erd_betklm/engine/game_engine.dart';
import 'package:erd_betklm/online/room_logic.dart';
import 'package:erd_betklm/online/room_service.dart';
import 'package:erd_betklm/online/voice_service.dart';
import 'package:erd_betklm/ui/app_theme.dart';
import 'package:erd_betklm/ui/letters_display.dart';
import 'package:erd_betklm/ui/online/claim_banner.dart';
import 'package:erd_betklm/ui/online/online_finished_view.dart';
import 'package:erd_betklm/ui/online/online_game_view.dart';
import 'package:erd_betklm/ui/online/room_screen.dart';
import 'package:erd_betklm/ui/online/voice_bar.dart';
import 'package:erd_betklm/ui/trap_coin.dart';
import 'package:erd_betklm/ui/widgets/avatars.dart';
import 'package:erd_betklm/ui/widgets/common.dart';
import 'package:erd_betklm/ui/widgets/game_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/design_shots.dart';

const _small = Size(360, 640);
const _design = Size(390, 844);
const _sizes = {'': _design, '_small': _small};
const _names = ['نديم', 'سارة', 'أحمد', 'بابون'];
const _claimLabel = 'وقعته! رد عليا';
const _warning = 'القرد الكامل بيتكلم... لو رديت عليه هيوقعك ويرجع مكانك!';

/// 8 أسامي مختلفة، كل واحد 20 حرف (الحد الأقصى).
final _longNames = [
  for (var i = 0; i < 8; i++) 'عبدالرحمن المصراوي ${'أبتثجحخد'[i]}',
];

final _bank = CountryBank(allCountries);
int get _now => DateTime.now().millisecondsSinceEpoch;

/// غرفة شغالة: اللاعب i بـuid «u<i>»، والدور على [current].
RoomData _room({
  List<String> names = _names,
  String letters = '',
  int current = 0,
  Map<int, int> quarters = const {},
  int secondsLeft = 7,
  void Function(GameEngine engine)? play,
}) {
  var room = createRoom(
    code: 'K7QX2M',
    hostUid: 'u0',
    hostName: names[0],
    nowMs: _now,
  );
  for (final (i, name) in names.indexed.skip(1)) {
    room = joinRoom(room, uid: 'u$i', name: name, nowMs: _now);
    room = setReady(room, uid: 'u$i', ready: true);
  }
  room = startGame(
    room,
    actorUid: 'u0',
    nowMs: _now,
    bank: _bank,
    random: Random(1),
  );
  final engine = room.engine(_bank);
  quarters.forEach((i, q) => engine.players[i].quarters = q);
  engine.currentIndex = current;
  if (letters.isNotEmpty) {
    engine.letters = letters;
    engine.lastPlayerId = (current - 1) % names.length;
  }
  play?.call(engine);
  return room.copyWith(
    engineJson: engine.toJson(),
    deadlineMs: _now + secondsLeft * 1000,
  );
}

RoomData _challenge({
  List<String> names = _names,
  Map<int, int> q = const {},
}) => _room(
  names: names,
  letters: 'مال',
  current: 0,
  quarters: q,
  secondsLeft: 12,
  play: (e) => e
    ..lastPlayerId = 1
    ..challenge(),
);

/// u3 قرد كامل بيقول إن u1 رد عليه؛ الشهود الباقيين.
RoomData _claim({List<String> names = _names}) => startVoiceTrapClaim(
  _room(names: names, letters: 'مال', quarters: {1: 2, 3: 4}),
  monkeyUid: 'u3',
  replierUid: 'u1',
  nowMs: _now,
  bank: _bank,
);

RoomData _vote(RoomData room, String uid, bool yes) => voteVoiceTrap(
  room,
  witnessUid: uid,
  yes: yes,
  nowMs: _now,
  bank: _bank,
  random: Random(1),
);

class _Calls {
  final letters = <String>[];
  final answers = <String?>[];
  final votes = <bool>[];
  var challenges = 0;
  var claims = 0;
}

/// نفس عمود [RoomScreen]: راس، لعب، كارت الوقعة، وشريط الصوت.
Widget _column(
  RoomData room,
  String uid,
  _Calls calls, {
  Set<String> speaking = const {},
}) => Scaffold(
  body: SafeArea(
    child: Column(
      children: [
        RoomHeader(code: room.code, onLeave: () {}),
        Expanded(
          child: OnlineGameView(
            room: room,
            engine: room.engine(_bank),
            myUid: uid,
            speakingUids: speaking,
            answerController: TextEditingController(),
            onClaimTrap: () => calls.claims++,
            onLetter: calls.letters.add,
            onChallenge: () => calls.challenges++,
            onSubmitAnswer: calls.answers.add,
          ),
        ),
        if (room.trapClaim != null)
          ClaimBanner(room: room, myUid: uid, onVote: calls.votes.add),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: VoiceBar(
            room: room,
            voice: VoiceState(
              status: VoiceStatus.on,
              connectedUids: const {'u1', 'u2'},
              speakingUids: speaking,
            ),
            onStart: () {},
            onToggleMute: () {},
          ),
        ),
      ],
    ),
  ),
);

Future<_Calls> _pump(
  WidgetTester tester,
  RoomData room,
  String uid, {
  Size size = _design,
  String? shot,
  Set<String> speaking = const {},
}) async {
  final calls = _Calls();
  await pumpDesign(
    tester,
    _column(room, uid, calls, speaking: speaking),
    size: size,
  );
  await tester.pump(const Duration(milliseconds: 400));
  expect(tester.takeException(), isNull);
  if (shot != null) await saveShot(tester, shot);
  return calls;
}

Finder _key(String letter) => find.descendant(
  of: find.byType(LetterKeyboard),
  matching: find.text(letter),
);

ChunkyButton _doubt(WidgetTester tester) =>
    tester.widget(find.widgetWithText(ChunkyButton, 'أشك!'));

/// خدمة غرفة من غير Firebase: بتعرض [room] وتسجل اللي اتطلب.
class _FakeService implements RoomService {
  _FakeService(this.room, this.uid);

  RoomData room;
  @override
  final String uid;
  final calls = <String>[];
  RoomException? error;

  @override
  Stream<RoomData?> watchRoom(String code) => Stream.value(room);
  @override
  Future<void> heartbeat(String code) async {}
  @override
  Future<void> claimHostIfStale(String code) async {}
  @override
  Future<void> startVoiceTrapClaim(String code, String replierUid) async =>
      calls.add('claim $replierUid');
  @override
  Future<void> voteVoiceTrap(String code, bool yes) async =>
      calls.add('vote $yes');
  @override
  Future<void> move(String code, RoomMove move, int expectedVersion) async {
    calls.add('${move.runtimeType}');
    if (error != null) throw error!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _openRoom(
  WidgetTester tester,
  _FakeService service, {
  Size size = _design,
}) async {
  await pumpDesign(
    tester,
    RoomScreen(
      service: service,
      code: service.room.code,
      myName: 'أنا',
      settings: GameSettings()
        ..music = false
        ..sound = false
        ..vibration = false,
    ),
    size: size,
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.text('العب من غير صوت'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _closeRoom(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 11));
}

void main() {
  setUpAll(loadDesignFonts);

  testWidgets('دوري: الحروف و«أشك» شغالين', (tester) async {
    final calls = await _pump(
      tester,
      _room(letters: 'مال', quarters: {1: 2, 2: 1}),
      'u0',
      shot: 'my_turn',
      speaking: {'u1'},
    );
    expect(find.text('الدور عليك!'), findsOneWidget);
    expect(find.text('زوّد حرف... أو اشك في بابون'), findsOneWidget);
    expect(find.textContaining('آخر حرف «ل» من بابون'), findsOneWidget);
    final tiles = tester.widget<PlayersStrip>(find.byType(PlayersStrip)).tiles;
    expect([for (final t in tiles) t.speaking], [false, true, false, false]);
    expect([for (final t in tiles) t.colorIndex], [0, 1, 2, 3]);
    await tester.tap(_key('ي'));
    await tester.tap(find.text('أشك!'));
    expect(calls.letters, ['ي']);
    expect(calls.challenges, 1);
    expect(find.text(_warning), findsNothing);
  });

  testWidgets('أول الكلمة مفيش شك', (tester) async {
    final calls = await _pump(tester, _room(), 'u0', shot: 'new_word');
    expect(find.text('ابدأ كلمة جديدة بأي حرف'), findsOneWidget);
    expect(_doubt(tester).onPressed, isNull);
    await tester.tap(_key('ي'));
    expect(calls.letters, ['ي']);
  });

  testWidgets('دور غيري: كله مقفول والحروف باينة', (tester) async {
    final calls = await _pump(
      tester,
      _room(letters: 'مال', current: 1),
      'u0',
      shot: 'others_turn',
    );
    expect(find.text('الدور على سارة'), findsOneWidget);
    expect(find.text('استنى دورك'), findsOneWidget);
    expect(_doubt(tester).onPressed, isNull);
    await tester.tap(_key('ي'), warnIfMissed: false);
    expect(calls.letters, isEmpty);
    expect(find.byType(LettersDisplay), findsOneWidget);
  });

  testWidgets('اللي خرج بيبان في شريط اللاعبين', (tester) async {
    final room = _room(letters: 'م');
    final left = removePlayer(room, actorUid: 'u2', targetUid: 'u2');
    await _pump(tester, left, 'u0', shot: 'left');
    expect(
      tester.widget<PlayersStrip>(find.byType(PlayersStrip)).tiles[2].left,
      isTrue,
    );
  });

  testWidgets('آخر حدث بنفس النص من غير إيموجي', (tester) async {
    final names = {
      'countryClosed': ('نديم قفّل «مصر» وسارة لبس ربع!', Icons.flag_rounded),
      'timeout': ('وقت نديم خلص ولبس ربع!', Icons.timer_rounded),
      'challengeAnswered': (
        'الشك كان غلط، الدولة كانت «مصر» وسارة لبس ربع!',
        Icons.check_rounded,
      ),
      'challengeFailed': ('الشك في محله، سارة لبس ربع!', Icons.search_rounded),
      'monkeyTrap': (
        'سارة رد على القرد نديم فوقع ورجع القرد مكانه!',
        Icons.chat_bubble_rounded,
      ),
    };
    for (final MapEntry(key: type, value: (text, icon)) in names.entries) {
      final base = _room();
      final room = base.copyWith(
        engineJson: {
          ...base.engineJson!,
          'lastEvent': {
            'type': type,
            'actorId': 0,
            'targetId': 1,
            'country': 'مصر',
          },
        },
      );
      await _pump(
        tester,
        room,
        'u0',
        shot: type == 'countryClosed' ? 'event' : null,
      );
      expect(find.text(text), findsOneWidget);
      if (type != 'challengeFailed') {
        expect(find.byIcon(icon), findsOneWidget, reason: type);
      }
    }
  });

  testWidgets('التحدي: المشكوك فيه بيكتب والباقي مستنيين', (tester) async {
    var calls = await _pump(tester, _challenge(), 'u1', shot: 'challenged');
    expect(find.byType(LetterKeyboard), findsNothing);
    await tester.enterText(find.byType(TextField), 'مالي');
    await tester.tap(find.text('دي الدولة'));
    await tester.tap(find.text('مش عارف'));
    expect(calls.answers, ['مالي', null]);

    calls = await _pump(
      tester,
      _challenge(q: {3: 4}),
      'u2',
      shot: 'challenge_spectator',
    );
    expect(find.text('مستنيين الرد...'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text(_warning), findsOneWidget);

    // القرد الكامل بيتفرج، ومفيش وقعة وقت التحدي.
    await _pump(tester, _challenge(q: {3: 4}), 'u3');
    expect(find.text(_claimLabel), findsNothing);
    expect(find.text('مستنيين الرد...'), findsOneWidget);
  });

  testWidgets('القرد الكامل: زرار الوقعة بدل الكيبورد', (tester) async {
    final room = _room(letters: 'مال', quarters: {3: 4});
    for (final MapEntry(key: suffix, value: size) in _sizes.entries) {
      final calls = await _pump(
        tester,
        room,
        'u3',
        size: size,
        shot: 'full_monkey$suffix',
      );
      expect(find.byType(LetterKeyboard), findsNothing);
      expect(find.text('انت بقيت قرد كامل'), findsOneWidget);
      expect(find.text(_warning), findsNothing);
      await tester.tap(find.text(_claimLabel));
      expect(calls.claims, 1);
    }
    // لغيره: الكيبورد والتحذير، من غير زرار وقعة.
    await _pump(tester, room, 'u0', shot: 'monkey_warning');
    expect(find.byType(LetterKeyboard), findsOneWidget);
    expect(find.text(_warning), findsOneWidget);
    expect(find.text(_claimLabel), findsNothing);
  });

  testWidgets('كارت التصويت لكل واحد حسب دوره', (tester) async {
    final room = _claim(names: _longNames.take(5).toList());
    // شاهد لسه ما صوّتش.
    var calls = await _pump(tester, room, 'u0');
    expect(find.byType(LetterKeyboard), findsNothing);
    expect(find.text('أشك!'), findsNothing);
    expect(find.byType(LettersDisplay), findsOneWidget);
    expect(find.text('لسه محدش صوّت'), findsOneWidget);
    await tester.tap(find.text('أيوه، رد عليه'));
    await tester.tap(find.text('لا، ما ردش'));
    expect(calls.votes, [true, false]);

    final voted = _vote(room, 'u0', true);
    for (final (uid, text) in [
      ('u0', 'صوّتت خلاص'),
      ('u1', 'التصويت شغال عليك'),
      ('u3', 'مستني نتيجة التصويت...'),
    ]) {
      await _pump(tester, voted, uid, shot: 'voting_$uid');
      expect(find.text(text), findsOneWidget);
      expect(find.text('أيوه، رد عليه'), findsNothing);
      expect(find.text(_claimLabel), findsNothing);
      // التقسيمة ما تبانش قبل ما التصويت يخلص.
      expect(find.text('صوّت ١ من ٣'), findsOneWidget);
      expect(find.textContaining('نعم'), findsNothing);
    }
    calls = await _pump(tester, voted, 'u2');
    await tester.tap(find.text('لا، ما ردش'));
    expect(calls.votes, [false]);
  });

  testWidgets('المؤقت واقف على الوقت الباقي لحظة الادعاء', (tester) async {
    await _pump(tester, _claim(), 'u0', shot: 'voting_witness');
    final ring = tester.widget<TimerRing>(find.byType(TimerRing));
    expect(ring.seconds, 7);
    expect(ring.fraction, closeTo(.7, .02));
  });

  testWidgets('نتيجة التصويت: التقسيمة والحكم', (tester) async {
    final names = [..._names, 'شيتا'];
    var room = _claim(names: names);
    for (final uid in ['u0', 'u2', 'u4']) {
      if (room.trapClaim!.phase == TrapClaimPhase.voting) {
        room = _vote(room, uid, uid != 'u0');
      }
    }
    expect(room.trapClaim!.phase, TrapClaimPhase.result);
    await _pump(tester, room, 'u0', shot: 'result_yes');
    expect(find.text('نعم ٢'), findsOneWidget);
    expect(find.text('لا ١'), findsOneWidget);
    expect(find.text('الوقعة اتحسبت! بابون راجع مكان سارة.'), findsOneWidget);
    expect(find.byType(LetterKeyboard), findsNothing);

    room = _claim(names: names);
    room = _vote(_vote(room, 'u0', false), 'u2', false);
    await _pump(tester, room, 'u0', shot: 'result_no');
    expect(find.text('نعم صفر'), findsOneWidget);
    expect(
      find.text('الادعاء ما عدّاش، والجيم هيكمل من حيث وقف.'),
      findsOneWidget,
    );
  });

  testWidgets('آخر الجيم: صاحب الغرفة والضيف', (tester) async {
    final engine = _room(
      quarters: {0: 4, 1: 1, 2: 4, 3: 4},
      play: (e) => e
        ..phase = GamePhase.finished
        ..winnerId = 1
        ..usedCountries.addAll(['مصر', 'مالي']),
    ).engine(_bank);
    var again = 0;
    Widget view(bool host) => Scaffold(
      body: SafeArea(
        child: OnlineFinishedView(
          engine: engine,
          isHost: host,
          onBackToLobby: () => again++,
        ),
      ),
    );
    await pumpDesign(tester, view(true));
    await saveShot(tester, 'finished_host');
    await tester.tap(find.text('جيم تاني بنفس الشلة'));
    expect(again, 1);
    final winner = tester.widget<WinnerView>(find.byType(WinnerView));
    expect(winner.winnerName, 'سارة');
    expect(winner.countriesPlayed, 2);
    expect(winner.challengesCount, isNull);
    expect(winner.standings.first.name, 'سارة');

    await pumpDesign(tester, view(false), size: _small);
    await saveShot(tester, 'finished_guest_small');
    expect(find.text('جيم تاني بنفس الشلة'), findsNothing);
    expect(find.text('صاحب الغرفة يقدر يبدأ جيم تاني.'), findsOneWidget);
  });

  testWidgets('8 لاعبين بأسماء 20 حرف: مفيش زحمة', (tester) async {
    RoomData withEvent(RoomData room) => room.copyWith(
      engineJson: {
        ...room.engineJson!,
        'lastEvent': {
          'type': 'challengeAnswered',
          'actorId': 0,
          'targetId': 1,
          'country': 'جمهورية أفريقيا الوسطى',
        },
      },
    );
    for (final MapEntry(key: suffix, value: size) in _sizes.entries) {
      final states = {
        // أسوأ حالة: حدث من سطرين مع تحذير القرد.
        'full_turn': (
          withEvent(_room(names: _longNames, quarters: {3: 4})),
          'u0',
        ),
        'full_word': (
          _room(names: _longNames, letters: 'افريقياالوسط', current: 1),
          'u0',
        ),
        'full_warning': (
          _room(names: _longNames, letters: 'مال', quarters: {3: 4}),
          'u0',
        ),
        'full_out': (
          withEvent(_room(names: _longNames, quarters: {3: 4})),
          'u3',
        ),
        'full_voting': (_claim(names: _longNames), 'u0'),
        'full_challenged': (_challenge(names: _longNames, q: {3: 4}), 'u1'),
        'full_spectator': (_challenge(names: _longNames, q: {3: 4}), 'u0'),
      };
      for (final MapEntry(key: name, value: (room, uid)) in states.entries) {
        await _pump(tester, room, uid, size: size, shot: '$name$suffix');
        final letters = tester.getRect(find.byType(LettersDisplay));
        expect(letters.height, greaterThan(24), reason: '$name$suffix');
        expect(letters.top, greaterThan(58));
        expect(letters.bottom, lessThan(size.height - 68));
        if (find.byType(LetterKeyboard).evaluate().isNotEmpty) {
          final keyboard = tester.getRect(find.byType(LetterKeyboard));
          final doubt = tester.getRect(
            find.widgetWithText(ChunkyButton, 'أشك!'),
          );
          expect(letters.bottom, lessThan(doubt.top));
          expect(doubt.bottom, lessThan(keyboard.top));
          expect(keyboard.bottom, lessThan(size.height - 64));
        }
      }
    }
  });

  group('RoomScreen', () {
    // أصوات واهتزاز وإعدادات من غير جهاز.
    setUp(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('erd_betklm/audio'),
            (_) async => null,
          ),
    );

    testWidgets('صفحة الوقعة بتبعت uid المختار', (tester) async {
      for (final MapEntry(key: suffix, value: size) in _sizes.entries) {
        final service = _FakeService(
          _room(letters: 'مال', current: 1, quarters: {0: 4, 1: 2, 2: 1}),
          'u0',
        );
        await _openRoom(tester, service, size: size);
        await saveShot(tester, 'room_monkey$suffix');
        await tester.tap(find.text(_claimLabel));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await saveShot(tester, 'claim_page$suffix');
        expect(find.text('نديم بقى قرد كامل'), findsOneWidget);
        expect(find.textContaining('العملة تحسمها'), findsOneWidget);
        // محدش متختار في الأول.
        Finder confirm() => find.widgetWithText(ChunkyButton, _claimLabel).last;
        expect(tester.widget<ChunkyButton>(confirm()).onPressed, isNull);

        // القفل ما بيبعتش حاجة.
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(service.calls, isEmpty);

        await tester.tap(find.text(_claimLabel));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.ensureVisible(find.text('أحمد').last);
        await tester.pump();
        await tester.tap(find.text('أحمد').last);
        await tester.pump();
        await tester.tap(confirm());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(service.calls, ['claim u2']);
        await _closeRoom(tester);
      }
    });

    testWidgets('كيبورد الموبايل: الحروف والخانة باينين والتركيز ثابت', (
      tester,
    ) async {
      final service = _FakeService(_challenge(names: _longNames), 'u1');
      await _openRoom(tester, service, size: _small);
      await tester.enterText(find.byType(TextField), 'مالي');
      final state = tester.state(find.byType(EditableText));
      tester.view.viewInsets = const FakeViewPadding(bottom: 280 * 2);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await saveShot(tester, 'challenge_typing_small');
      expect(tester.takeException(), isNull);
      expect(tester.state(find.byType(EditableText)), same(state));
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(find.byType(VoiceBar), findsNothing);
      final letters = tester.getRect(find.byType(LettersDisplay));
      expect(letters.top, greaterThanOrEqualTo(0));
      expect(
        tester.getRect(find.byType(TextField)).bottom,
        lessThanOrEqualTo(360),
      );
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump();
      expect(find.byType(VoiceBar), findsOneWidget);
      expect(find.byType(RoomHeader), findsOneWidget);
      expect(find.text('مالي'), findsOneWidget);
      await _closeRoom(tester);
    });

    testWidgets('الخطأ فوق البورد من غير ما يصغّر الحروف', (tester) async {
      final service = _FakeService(_room(letters: 'مال'), 'u0')
        ..error = RoomException('مش دورك');
      await _openRoom(tester, service, size: _small);
      final before = tester.getRect(find.byType(LettersDisplay));
      await tester.tap(_key('ي'));
      await tester.pump();
      await tester.pump();
      expect(service.calls, ['LetterMove']);
      expect(find.text('مش دورك'), findsOneWidget);
      await saveShot(tester, 'room_error_small');
      expect(tester.getRect(find.byType(LettersDisplay)), before);
      await tester.tap(find.text('تمام'));
      await tester.pump();
      expect(find.text('مش دورك'), findsNothing);
      await _closeRoom(tester);
    });

    testWidgets('التصويت والعملة بأسامي القرد واللي رد', (tester) async {
      final service = _FakeService(_claim(), 'u0');
      await _openRoom(tester, service, size: _small);
      await saveShot(tester, 'room_voting_small');
      await tester.tap(find.text('أيوه، رد عليه'));
      expect(service.calls, ['vote true']);
      await _closeRoom(tester);

      service.room = _vote(_vote(_claim(), 'u0', true), 'u2', false);
      expect(service.room.trapClaim!.phase, TrapClaimPhase.coinFlip);
      await pumpDesign(
        tester,
        RoomScreen(
          service: service,
          code: 'K7QX2M',
          myName: 'أنا',
          settings: GameSettings()
            ..music = false
            ..sound = false
            ..vibration = false,
        ),
      );
      await tester.pump();
      final coin = tester.widget<TrapCoinOverlay>(find.byType(TrapCoinOverlay));
      expect(coin.monkeyName, 'بابون');
      expect(coin.replierName, 'سارة');
      expect(find.byType(ClaimBanner), findsNothing);
      await _closeRoom(tester);
    });
  });
}
