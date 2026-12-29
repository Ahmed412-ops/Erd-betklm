import 'package:erd_betklm/engine/game_engine.dart';
import 'package:erd_betklm/online/room_logic.dart';
import 'package:erd_betklm/online/voice_service.dart';
import 'package:erd_betklm/ui/app_theme.dart';
import 'package:erd_betklm/ui/online/lobby_view.dart';
import 'package:erd_betklm/ui/online/online_entry_screen.dart';
import 'package:erd_betklm/ui/online/room_screen.dart';
import 'package:erd_betklm/ui/online/voice_bar.dart';
import 'package:erd_betklm/ui/widgets/common.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/design_shots.dart';

const _small = Size(360, 640);
const _long = 'عبدالرحمن المصراوي ج';

RoomData _room({int bots = 1, String hostName = 'نديم'}) {
  var room = createRoom(
    code: 'K7QX2M',
    hostUid: 'host',
    hostName: hostName,
    nowMs: 0,
  );
  room = joinRoom(room, uid: 'p2', name: 'أحمد', nowMs: 0);
  room = joinRoom(room, uid: 'p3', name: 'سارة', nowMs: 0);
  room = setReady(room, uid: 'p2', ready: true);
  for (var i = 0; i < bots; i++) {
    room = addBot(room, actorUid: 'host', difficulty: BotDifficulty.medium);
  }
  return room;
}

class _Calls {
  final kicked = <String>[];
  final bots = <BotDifficulty>[];
  final ready = <bool>[];
  var started = 0;
  var left = 0;
}

Widget _voice(
  RoomData room,
  VoiceState state, {
  VoidCallback? onStart,
  VoidCallback? onToggle,
}) => VoiceBar(
  room: room,
  voice: state,
  onStart: onStart ?? () {},
  onToggleMute: onToggle ?? () {},
);

Widget _lobby(RoomData room, _Calls calls, {String uid = 'host'}) => Scaffold(
  body: SafeArea(
    child: LobbyView(
      room: room,
      myUid: uid,
      isHost: uid == room.hostUid,
      onKick: calls.kicked.add,
      onAddBot: calls.bots.add,
      onStart: () => calls.started++,
      onSetReady: calls.ready.add,
      onLeave: () => calls.left++,
      voiceBar: _voice(
        room,
        const VoiceState(status: VoiceStatus.on, connectedUids: {'p2', 'p3'}),
      ),
    ),
  ),
);

void main() {
  setUpAll(loadDesignFonts);

  testWidgets('صاحب الغرفة: بدء وبوتات وطرد وخروج', (tester) async {
    final calls = _Calls();
    await pumpDesign(tester, _lobby(_room(), calls));
    await saveShot(tester, 'lobby_host');
    expect(find.text('اللاعبين · ٤'), findsOneWidget);
    expect(find.text('انت · صاحب الغرفة'), findsOneWidget);
    expect(find.text('بوت ${BotDifficulty.medium.label}'), findsOneWidget);
    expect(find.text('دوس لما تجهز'), findsNothing);

    await tester.tap(find.text('ابدأ الجيم'));
    await tester.tap(find.byTooltip('اطرد').first);
    await tester.tap(find.byTooltip('شيل البوت'));
    await tester.tap(
      find.widgetWithIcon(SquareIconButton, Icons.chevron_left_rounded),
    );
    await tester.ensureVisible(find.text(BotDifficulty.values.last.label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(BotDifficulty.values.last.label));
    expect(calls.started, 1);
    expect(calls.left, 1);
    expect(calls.kicked.first, 'p2');
    expect(calls.kicked.length, 2);
    expect(calls.bots, [BotDifficulty.values.last]);
  });

  testWidgets('الضيف: جاهزية بس من غير طرد ولا بدء', (tester) async {
    final calls = _Calls();
    await pumpDesign(tester, _lobby(_room(), calls, uid: 'p3'));
    await saveShot(tester, 'lobby_guest');
    expect(find.text('ابدأ الجيم'), findsNothing);
    expect(find.text('ضيف بوت'), findsNothing);
    expect(find.byTooltip('اطرد'), findsNothing);
    await tester.tap(find.text('دوس لما تجهز'));
    expect(calls.ready, [true]);

    await pumpDesign(tester, _lobby(_room(), calls, uid: 'p2'));
    await tester.tap(find.widgetWithText(OutlineButton2, 'جاهز'));
    expect(calls.ready, [true, false]);
  });

  testWidgets('البدء مقفول بأقل من 3 لاعبين', (tester) async {
    var room = createRoom(
      code: 'K7QX2M',
      hostUid: 'host',
      hostName: 'نديم',
      nowMs: 0,
    );
    room = joinRoom(room, uid: 'p2', name: 'أحمد', nowMs: 0);
    final calls = _Calls();
    await pumpDesign(tester, _lobby(room, calls));
    await tester.tap(find.text('ابدأ الجيم'));
    expect(calls.started, 0);
  });

  testWidgets('8 لاعبين بأسماء طويلة على شاشة صغيرة', (tester) async {
    final calls = _Calls();
    final room = _room(bots: 5, hostName: _long);
    await pumpDesign(tester, _lobby(room, calls), size: _small);
    expect(tester.takeException(), isNull);
    await saveShot(tester, 'lobby_small');
    await tester.ensureVisible(find.text('ضيف بوت'));
    await tester.pumpAndSettle();
    await saveShot(tester, 'lobby_small_bottom');
    await tester.tap(find.text(BotDifficulty.medium.label));
    expect(calls.bots, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('المشاركة، ولو مش متاحة بينسخ', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    const channel = MethodChannel('erd_betklm/audio');
    Object? reply = true;
    final shared = <String>[];
    final copied = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      shared.add((call.arguments as Map)['text'] as String);
      return reply;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await pumpDesign(tester, _lobby(_room(), _Calls()));
    await tester.tap(find.text('ابعته لصحابك'));
    await tester.pumpAndSettle();
    expect(shared, ['تعالى العب معانا «القرد بيتكلم»! كود الغرفة: K7QX2M']);
    expect(copied, isEmpty);

    reply = null;
    await tester.tap(find.text('ابعته لصحابك'));
    await tester.pumpAndSettle();
    expect(copied, ['K7QX2M']);
    expect(find.text('الكود اتنسخ، ابعته لصحابك'), findsOneWidget);
  });

  testWidgets('حالات الصوت', (tester) async {
    var starts = 0;
    var toggles = 0;
    Future<void> show(VoiceState state) => pumpDesign(
      tester,
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              _voice(
                _room(),
                state,
                onStart: () => starts++,
                onToggle: () => toggles++,
              ),
            ],
          ),
        ),
      ),
      size: _small,
    );

    for (final (state, button) in [
      (const VoiceState(), 'افتح'),
      (const VoiceState(status: VoiceStatus.on), 'اكتم'),
      (const VoiceState(status: VoiceStatus.on, muted: true), 'اتكلم'),
      (const VoiceState(status: VoiceStatus.listenOnly), 'حاول تاني'),
      (const VoiceState(status: VoiceStatus.failed), 'حاول تاني'),
    ]) {
      await show(state);
      await tester.tap(find.text(button));
      expect(tester.getSize(find.byType(VoiceBar)).height, 56);
    }
    expect(starts, 3);
    expect(toggles, 2);

    await show(const VoiceState(status: VoiceStatus.starting));
    expect(find.byType(FilledButton), findsNothing);

    await show(const VoiceState(status: VoiceStatus.on, connectedUids: {'p2'}));
    expect(find.text('المايك مفتوح · ١ من ٢ متصلين'), findsOneWidget);

    await show(const VoiceState(status: VoiceStatus.on, speakingUids: {'p2'}));
    expect(find.text('بيتكلم دلوقتي: أحمد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('راس اللعب والخطأ وشرح المايك', (tester) async {
    var left = 0;
    var dismissed = 0;
    await pumpDesign(
      tester,
      Scaffold(
        body: Column(
          children: [
            RoomHeader(code: 'K7QX2M', onLeave: () => left++),
            RoomErrorCard(
              message: 'مشكلة اتصال، حاول تاني',
              onDismiss: () => dismissed++,
            ),
          ],
        ),
      ),
      size: _small,
    );
    await saveShot(tester, 'room_header');
    await tester.tap(
      find.widgetWithIcon(SquareIconButton, Icons.chevron_left_rounded),
    );
    await tester.tap(find.text('تمام'));
    expect((left, dismissed), (1, 1));

    await pumpDesign(
      tester,
      const Scaffold(body: VoicePromptDialog()),
      size: _small,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('افتح المايك'), findsOneWidget);
    await saveShot(tester, 'voice_prompt');
  });

  testWidgets('دخول الأونلاين', (tester) async {
    for (final (size, name) in [
      (const Size(390, 844), 'entry'),
      (_small, 'entry_small'),
    ]) {
      final settings = GameSettings();
      await pumpDesign(
        tester,
        OnlineEntryScreen(
          key: ValueKey(name),
          settings: settings,
          firebaseReady: false,
        ),
        size: size,
      );
      await tester.pumpAndSettle();
      await saveShot(tester, name);
      await tester.tap(find.text('دقيقة'));
      await tester.pump();
      expect(settings.turnSeconds, 60);
      await tester.ensureVisible(find.text('ادخل الغرفة'));
      await tester.tap(find.text('ادخل الغرفة'));
      await tester.pump();
      expect(find.textContaining('Firebase'), findsOneWidget);
      await tester.ensureVisible(find.textContaining('Firebase'));
      await tester.pumpAndSettle();
      await saveShot(tester, '${name}_error');
      expect(tester.takeException(), isNull);
    }
  });
}
