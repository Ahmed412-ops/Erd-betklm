import 'package:flutter/services.dart';

import '../audio/game_audio.dart';
import '../audio/sound_synth.dart';

import 'package:material_ui/material_ui.dart';

/// ألوان الهوية من اللوجو المختار: أخضر غامق وبرتقالي وكريمي.
class AppColors {
  static const tealDark = Color(0xFF0B3B4D);
  static const teal = Color(0xFF0E556E);
  static const orange = Color(0xFFF07D1A);
  static const cream = Color(0xFFFFF3D6);
  static const brown = Color(0xFF8D5A2B);
  static const ink = Color(0xFF26221F);
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.teal,
    primary: AppColors.orange,
    surface: AppColors.cream,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.cream,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.tealDark,
      foregroundColor: AppColors.cream,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.orange,
        foregroundColor: Colors.white,
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  );
}

/// خيارات وقت الدور المتاحة (ثواني). مهلة رد «أشك» ثابتة لوحدها.
const List<int> turnSecondOptions = [5, 10, 15, 30, 60];

/// إعدادات اللعبة: وقت الدور والموسيقى والمؤثرات والاهتزاز.
/// بتتحفظ على الجهاز (SharedPreferences أندرويد عبر نفس قناة الصوت)
/// فتفضل بعد قفل التطبيق.
class GameSettings extends ChangeNotifier {
  GameSettings({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('erd_betklm/audio');

  final MethodChannel _channel;

  int turnSeconds = 10;
  bool music = true;

  /// المؤثرات الصوتية (اسمها القديم sound).
  bool sound = true;
  bool vibration = true;

  void _syncAudio() =>
      GameAudio.instance.applySettings(music: music, sfx: sound);

  Future<void> load() async {
    try {
      final prefs = await _channel.invokeMapMethod<String, Object?>('getPrefs');
      if (prefs != null) {
        final turn = (prefs['turnSeconds'] as num?)?.toInt();
        if (turn != null && turnSecondOptions.contains(turn)) {
          turnSeconds = turn;
        }
        music = prefs['music'] as bool? ?? music;
        sound = prefs['sound'] as bool? ?? sound;
        vibration = prefs['vibration'] as bool? ?? vibration;
      }
    } catch (_) {
      // من غير حفظ متاح (اختبارات مثلًا) الإعدادات تفضل افتراضية.
    }
    _syncAudio();
    notifyListeners();
  }

  void _save(String key, Object value) {
    _channel
        .invokeMethod<void>('setPref', {'key': key, 'value': value})
        .catchError((_) {});
  }

  void setTurnSeconds(int value) {
    if (!turnSecondOptions.contains(value)) return;
    turnSeconds = value;
    _save('turnSeconds', value);
    notifyListeners();
  }

  void setMusic(bool value) {
    music = value;
    _save('music', value);
    _syncAudio();
    notifyListeners();
  }

  void setSound(bool value) {
    sound = value;
    _save('sound', value);
    _syncAudio();
    notifyListeners();
  }

  void setVibration(bool value) {
    vibration = value;
    _save('vibration', value);
    notifyListeners();
  }
}

enum _Haptic { selectionClick, lightImpact, mediumImpact, heavyImpact, vibrate }

/// مؤثرات أحداث اللعبة: صوت مولّف لكل حدث + اهتزاز مناسب.
class FeedbackFx {
  FeedbackFx(this.settings, {GameAudio? audio})
    : _audio = audio ?? GameAudio.instance;
  final GameSettings settings;
  final GameAudio _audio;

  void _play(GameSound sound, {int variant = 0, _Haptic? haptic}) {
    _audio.sfxOn = settings.sound;
    _audio.play(sound, variant: variant);
    if (settings.vibration && haptic != null) {
      switch (haptic) {
        case _Haptic.selectionClick:
          HapticFeedback.selectionClick();
        case _Haptic.lightImpact:
          HapticFeedback.lightImpact();
        case _Haptic.mediumImpact:
          HapticFeedback.mediumImpact();
        case _Haptic.heavyImpact:
          HapticFeedback.heavyImpact();
        case _Haptic.vibrate:
          HapticFeedback.vibrate();
      }
    }
  }

  void button() => _play(GameSound.button, haptic: _Haptic.selectionClick);
  void tap() => button();
  void letter(int wordLength) => _play(
    GameSound.letter,
    variant: wordLength,
    haptic: _Haptic.selectionClick,
  );
  void closeCountry() =>
      _play(GameSound.closeCountry, haptic: _Haptic.mediumImpact);
  void quarter() => _play(GameSound.quarter, haptic: _Haptic.heavyImpact);
  void challenge() => _play(GameSound.challenge, haptic: _Haptic.mediumImpact);
  void challengeWin() =>
      _play(GameSound.challengeWin, haptic: _Haptic.mediumImpact);
  void challengeFail() =>
      _play(GameSound.challengeFail, haptic: _Haptic.heavyImpact);
  void timeout() => _play(GameSound.timeout, haptic: _Haptic.heavyImpact);
  void fullMonkey() => _play(GameSound.fullMonkey, haptic: _Haptic.vibrate);
  void monkeyLaugh() =>
      _play(GameSound.monkeyLaugh, haptic: _Haptic.vibrate);
  void trap() => _play(GameSound.trap, haptic: _Haptic.vibrate);
  void win() => _play(GameSound.win, haptic: _Haptic.vibrate);
  void coinFlip() => _play(GameSound.coinFlip, haptic: _Haptic.mediumImpact);
  void join() => _play(GameSound.join);
  void ready() => _play(GameSound.ready);
  void good() => challengeWin();
  void bad() => quarter();
}
