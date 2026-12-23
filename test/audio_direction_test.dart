import 'dart:typed_data';

import 'package:erd_betklm/audio/game_audio.dart';
import 'package:erd_betklm/audio/sound_synth.dart';
import 'package:erd_betklm/data/countries_data.dart';
import 'package:erd_betklm/engine/country_bank.dart';
import 'package:erd_betklm/engine/game_engine.dart';
import 'package:erd_betklm/online/room_logic.dart';
import 'package:erd_betklm/ui/app_theme.dart';
import 'package:erd_betklm/ui/letters_display.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class FakeBackend implements AudioBackend {
  final List<String> sfx = [];
  final List<double> sfxVolumes = [];
  final List<double> musicVolumes = [];
  int musicStarts = 0;
  int musicStops = 0;

  @override
  Future<void> playSfx(String name, Uint8List wav, double volume) async {
    sfx.add(name);
    sfxVolumes.add(volume);
  }

  @override
  Future<void> startMusic(Uint8List wav, double volume) async {
    musicStarts++;
    musicVolumes.add(volume);
  }

  @override
  Future<void> setMusicVolume(double volume) async => musicVolumes.add(volume);

  @override
  Future<void> stopMusic() async => musicStops++;
}

bool isWav(Uint8List bytes) =>
    bytes.length > 44 &&
    String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
    String.fromCharCodes(bytes.sublist(8, 12)) == 'WAVE';

void main() {
  group('توليف الصوت', () {
    test('الموسيقى لوب WAV سليم 16 ثانية هادية', () {
      final wav = synthMusicLoop();
      expect(isWav(wav), isTrue);
      final seconds = (wav.length - 44) / 2 / synthSampleRate;
      expect(seconds, closeTo(16, 0.01));
      // ذروة الموسيقى واطية عمدًا: خلفية مش إزعاج.
      var peak = 0;
      for (var i = 44; i + 1 < wav.length; i += 2) {
        final v = wav[i] | (wav[i + 1] << 8);
        final signed = v > 32767 ? v - 65536 : v;
        if (signed.abs() > peak) peak = signed.abs();
      }
      expect(peak, lessThan(9000));
      expect(peak, greaterThan(1000));
    });

    test('كل مؤثر حدث بيطلع WAV غير صامت', () {
      for (final sound in GameSound.values) {
        final wav = synthSound(sound, variant: 3);
        expect(isWav(wav), isTrue, reason: sound.name);
        var peak = 0;
        for (var i = 44; i + 1 < wav.length; i += 2) {
          final v = wav[i] | (wav[i + 1] << 8);
          final signed = v > 32767 ? v - 65536 : v;
          if (signed.abs() > peak) peak = signed.abs();
        }
        expect(peak, greaterThan(3000), reason: '${sound.name} صامت');
      }
    });
  });

  group('مدير الصوت', () {
    test('المؤثرات والموسيقى حسب الإعدادات، والأونلاين من غير موسيقى', () async {
      final backend = FakeBackend();
      final audio = GameAudio(backend: backend);
      audio.play(GameSound.letter, variant: 2);
      expect(backend.sfx, ['letter_2']);

      audio.applySettings(music: true, sfx: false);
      await Future<void>.delayed(Duration.zero);
      expect(backend.musicStarts, 1);
      audio.play(GameSound.win);
      expect(backend.sfx.length, 1, reason: 'المؤثرات مقفولة');

      expect(backend.musicVolumes.last, GameAudio.musicVolume);

      // دخول غرفة أونلاين يقفل الموسيقى فورًا، والمؤثرات أوطى.
      audio.setInOnlineRoom(true);
      await Future<void>.delayed(Duration.zero);
      expect(audio.musicPlaying, isFalse);
      expect(backend.musicStops, 1);
      audio.applySettings(music: true, sfx: true);
      await Future<void>.delayed(Duration.zero);
      expect(backend.musicStarts, 1, reason: 'مفيش موسيقى أونلاين');
      audio.play(GameSound.monkeyLaugh);
      expect(backend.sfxVolumes.last, GameAudio.onlineSfxVolume);

      // الخروج من الغرفة يرجّع الموسيقى لو مفتوحة في الإعدادات.
      audio.setInOnlineRoom(false);
      await Future<void>.delayed(Duration.zero);
      expect(backend.musicStarts, 2);
      audio.play(GameSound.letter);
      expect(backend.sfxVolumes.last, GameAudio.sfxVolume);

      audio.applySettings(music: false, sfx: true);
      await Future<void>.delayed(Duration.zero);
      expect(backend.musicStops, 2);
    });
  });

  group('اتجاه الحروف', () {
    testWidgets('أول حرف على اليمين والجديد على شماله', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: LettersDisplay(letters: 'سعود')),
          ),
        ),
      );
      final first = tester.getCenter(
        find.byKey(const ValueKey('built-letter-0')),
      );
      final second = tester.getCenter(
        find.byKey(const ValueKey('built-letter-1')),
      );
      final last = tester.getCenter(
        find.byKey(const ValueKey('built-letter-3')),
      );
      expect(first.dx, greaterThan(second.dx));
      expect(second.dx, greaterThan(last.dx));
    });
  });

  aliasTests();

  group('الأوقات', () {
    test('خيارات وقت الدور 5/10/15/30/60 ومهلة أشك 15', () {
      expect(turnSecondOptions, [5, 10, 15, 30, 60]);
      expect(challengeSecondsDefault, 15);
      final engine = GameEngine(
        bank: CountryBank(allCountries),
        configs: const [
          PlayerConfig(name: 'أ'),
          PlayerConfig(name: 'ب'),
          PlayerConfig(name: 'ج'),
        ],
        turnSeconds: 60,
      );
      expect(engine.turnSeconds, 60);
      expect(engine.challengeSeconds, 15);
    });

    test('غرفة أونلاين بدقيقة: الموعد النهائي بعد 60 ثانية', () {
      const now = 1000000;
      var room = createRoom(
        code: 'ABC123',
        hostUid: 'h',
        hostName: 'أحمد',
        nowMs: now,
        turnSeconds: 60,
      );
      room = joinRoom(room, uid: 'g', name: 'سارة', nowMs: now);
      room = setReady(room, uid: 'g', ready: true);
      room = addBot(room, actorUid: 'h', difficulty: BotDifficulty.easy);
      room = startGame(
        room,
        actorUid: 'h',
        nowMs: now,
        bank: CountryBank(allCountries),
      );
      expect(room.turnSeconds, 60);
      expect(room.deadlineMs, now + 60000);
      expect(room.engine(CountryBank(allCountries)).challengeSeconds, 15);
    });
  });
}

void aliasTests() {
  group('الأسماء الدارجة البديلة', () {
    final bank = CountryBank(allCountries);

    test('بنغال هي بنغلاديش وتقفل الكلمة', () {
      expect(bank.exact('بنغال')?.display, 'بنغلاديش');
      expect(bank.hasLongerExtension('بنغال', {}), isFalse);
      expect(bank.validateAnswer('بنغال', 'بنغ', {})?.display, 'بنغلاديش');
      expect(bank.validateAnswer('بنجلاديش', 'بنج', {})?.display, 'بنغلاديش');
    });

    test('أمريكا وإنجلترا ونيدرلاند وكوريا', () {
      expect(bank.exact('الولاياتالمتحدة')?.display, 'أمريكا');
      expect(
        bank.validateAnswer('الولايات المتحدة', 'ولا', {})?.display,
        'أمريكا',
      );
      expect(bank.exact('إنجلترا')?.display, 'بريطانيا');
      expect(bank.exact('المملكةالمتحدة')?.display, 'بريطانيا');
      expect(bank.exact('نيدرلاند')?.display, 'هولندا');
      expect(
        bank.validateAnswer('كوريا', 'كور', {})?.display,
        'كوريا الجنوبية',
      );
      // كوريا بداية كوريا الجنوبية/الشمالية فاللعب بيكمل مش بيقفل.
      expect(bank.hasLongerExtension('كوريا', {}), isTrue);
    });

    test('البديل والرسمي نفس الدولة وما تتكررش', () {
      final engine = GameEngine(
        bank: bank,
        configs: const [
          PlayerConfig(name: 'أ'),
          PlayerConfig(name: 'ب'),
          PlayerConfig(name: 'ج'),
        ],
      );
      // بناء «بنغال» حرف حرف يقفل بنغلاديش هجوميًا.
      GameEvent? last;
      for (final letter in 'بنغال'.split('')) {
        last = engine.addLetter(letter);
      }
      expect(last!.type, GameEventType.countryClosed);
      expect(last.country?.display, 'بنغلاديش');
      expect(engine.usedCountries, contains('بنغلاديش'));
      // بعدها لا الرسمي ولا البديل يتقبلوا تاني في نفس الجيم.
      expect(
        bank.validateAnswer('بنغلاديش', 'بنغ', engine.usedCountries),
        isNull,
      );
      expect(bank.validateAnswer('بنغال', 'بنغ', engine.usedCountries), isNull);
      expect(
        bank.startingWith('بنغ', engine.usedCountries),
        isNot(contains(predicate<Country>((c) => c.display == 'بنغلاديش'))),
      );
    });

    test('مالي لسه ما بتقفلش عشان ماليزيا', () {
      expect(bank.exact('مالي')?.display, 'مالي');
      expect(bank.hasLongerExtension('مالي', {}), isTrue);
      expect(bank.hasLongerExtension('مالي', {'ماليزيا'}), isFalse);
    });
  });
}
