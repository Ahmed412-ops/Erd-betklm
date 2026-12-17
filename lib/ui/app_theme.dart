import 'package:flutter/services.dart';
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

/// إعدادات الجلسة: وقت الدور والصوت والاهتزاز.
class GameSettings extends ChangeNotifier {
  int turnSeconds = 10;
  bool sound = true;
  bool vibration = true;

  void setTurnSeconds(int value) {
    turnSeconds = value;
    notifyListeners();
  }

  void setSound(bool value) {
    sound = value;
    notifyListeners();
  }

  void setVibration(bool value) {
    vibration = value;
    notifyListeners();
  }
}

/// صوت واهتزاز خفيف من غير أصول خارجية.
class FeedbackFx {
  FeedbackFx(this.settings);
  final GameSettings settings;

  void tap() {
    if (settings.sound) SystemSound.play(SystemSoundType.click);
    if (settings.vibration) HapticFeedback.selectionClick();
  }

  void good() {
    if (settings.sound) SystemSound.play(SystemSoundType.click);
    if (settings.vibration) HapticFeedback.mediumImpact();
  }

  void bad() {
    if (settings.sound) SystemSound.play(SystemSoundType.alert);
    if (settings.vibration) HapticFeedback.heavyImpact();
  }
}
