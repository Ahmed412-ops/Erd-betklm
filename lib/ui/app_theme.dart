import 'package:flutter/services.dart';

import '../audio/game_audio.dart';
import '../audio/sound_synth.dart';

import 'package:material_ui/material_ui.dart';

/// ألوان الديزاين: خلفية صفرا، كروت كريمي، بني غامق للأساسي،
/// ومرجاني للتحدي والخطر.
class AppColors {
  static const yellow = Color(0xFFFFC52E);
  static const cream = Color(0xFFFFE9A6);
  static const creamLight = Color(0xFFFFF3D6);

  /// أوراق الموز الباهتة في الخلفية.
  static const leaf = Color(0xFFFFD66B);

  /// حدود الأزرار والكروت الثانوية على الأصفر.
  static const outline = Color(0xFFD99A00);

  static const brown = Color(0xFF3B2110);
  static const brownEdge = Color(0xFF1A0D04);
  static const ink = Color(0xFF2B1B0E);

  /// نص ثانوي مقروء على الأصفر والكريمي.
  static const inkSoft = Color(0xFF6B4715);

  static const coral = Color(0xFFE9553A);
  static const coralEdge = Color(0xFFA0321A);

  /// نص أحمر على الأصفر أو الكريمي.
  static const coralDark = Color(0xFFB02E18);

  static const green = Color(0xFF1B6440);
  static const violet = Color(0xFF573ACA);

  static const monkeyFur = Color(0xFF8D5A2B);
  static const monkeyFace = Color(0xFFF2C9A0);
  static const gold = Color(0xFFF5B316);

  /// ألوان أفاتارات اللاعبين بالترتيب (لحد 8)، كلها فاتحة بحرف غامق.
  static const players = [
    Color(0xFFFFF3D6),
    Color(0xFFFFA38A),
    Color(0xFF9FE0C0),
    Color(0xFFCBB8FF),
    Color(0xFFA8D8F0),
    Color(0xFFF7A8C4),
    Color(0xFFC5E58A),
    Color(0xFFFFB56B),
  ];

  static Color player(int index) => players[index % players.length];

  // أسماء قديمة لحد ما كل الشاشات تتنقل للديزاين الجديد.
  static const tealDark = ink;
  static const teal = brown;
  static const orange = coral;
}

/// خطوط الديزاين: Lalezar للعناوين الكبيرة، Cairo لكل حاجة تانية.
class AppFonts {
  static const display = 'Lalezar';
  static const body = 'Cairo';
}

/// أنصاف أقطار ومسافات ثابتة.
class AppDims {
  static const screenPadding = 20.0;
  static const cardRadius = 18.0;
  static const buttonRadius = 20.0;

  /// سمك الحافة الغامقة تحت الأزرار البارزة.
  static const buttonEdge = 5.0;
  static const borderWidth = 2.0;
}

/// أرقام عربية للعرض بس (١٢٣). ما تتستخدمش لأكواد الغرف.
String arNum(Object value) {
  const digits = '٠١٢٣٤٥٦٧٨٩';
  return value.toString().replaceAllMapped(
    RegExp('[0-9]'),
    (m) => digits[int.parse(m[0]!)],
  );
}

/// عنوان كبير بخط الديزاين.
TextStyle displayStyle(double size, {Color color = AppColors.ink}) => TextStyle(
  fontFamily: AppFonts.display,
  fontSize: size,
  color: color,
  height: 1.2,
);

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.yellow,
    primary: AppColors.brown,
    onPrimary: AppColors.yellow,
    secondary: AppColors.coral,
    error: AppColors.coralDark,
    surface: AppColors.cream,
    onSurface: AppColors.ink,
  );
  const buttonText = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 18,
    fontWeight: FontWeight.w800,
  );
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppDims.buttonRadius),
  );
  OutlineInputBorder inputBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppDims.cardRadius),
    borderSide: BorderSide(color: color, width: AppDims.borderWidth),
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: AppFonts.body,
    scaffoldBackgroundColor: AppColors.yellow,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.yellow,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: displayStyle(26),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.yellow,
        textStyle: buttonText,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: buttonShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        side: const BorderSide(
          color: AppColors.outline,
          width: AppDims.borderWidth,
        ),
        textStyle: buttonText,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: buttonShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.ink,
        textStyle: buttonText.copyWith(fontSize: 16),
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.cream,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDims.cardRadius),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.cream,
      labelStyle: const TextStyle(color: AppColors.inkSoft),
      hintStyle: const TextStyle(color: AppColors.inkSoft),
      border: inputBorder(AppColors.outline),
      enabledBorder: inputBorder(AppColors.outline),
      focusedBorder: inputBorder(AppColors.brown),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: displayStyle(26),
      contentTextStyle: const TextStyle(
        fontFamily: AppFonts.body,
        fontSize: 16,
        color: AppColors.ink,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: const TextStyle(
        fontFamily: AppFonts.body,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.yellow,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.brown,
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
  void monkeyLaugh() => _play(GameSound.monkeyLaugh, haptic: _Haptic.vibrate);
  void trap() => _play(GameSound.trap, haptic: _Haptic.vibrate);
  void win() => _play(GameSound.win, haptic: _Haptic.vibrate);
  void coinFlip() => _play(GameSound.coinFlip, haptic: _Haptic.mediumImpact);
  void join() => _play(GameSound.join);
  void ready() => _play(GameSound.ready);
  void good() => challengeWin();
  void bad() => quarter();
}
