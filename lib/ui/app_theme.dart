import 'package:flutter/services.dart';

import '../audio/game_audio.dart';
import '../audio/sound_synth.dart';

import 'package:material_ui/material_ui.dart';

/// هوية الديزاين الجديد (برانش design/claude-redesign):
/// خلفية كريمي دافية، أصفر خردلي بطل، بني غامق جدًا للنصوص
/// والأزرار الأساسية، أحمر مرجاني للخطر والتحدي، وألوان
/// لاعيبة نعناعي/خوخي/لافندر. شكل بس — القواعد ثابتة.
class AppColors {
  static const cream = Color(0xFFFFF6E0);
  static const creamCard = Color(0xFFFFFDF4);
  static const mustard = Color(0xFFF5B301);
  static const mustardDark = Color(0xFFD99A00);
  static const ink = Color(0xFF2B1A10);
  static const inkSoft = Color(0xFF8A6F55);
  static const coral = Color(0xFFFF5A4E);
  static const coralDark = Color(0xFFD93A2E);
  static const mint = Color(0xFF9FE3C0);
  static const peach = Color(0xFFFFC4A3);
  static const lavender = Color(0xFFCDBCF2);
  static const sky = Color(0xFFA8D8F0);
  static const brown = Color(0xFF8D5A2B);

  // أسماء قديمة بقت بتشاور على الهوية الجديدة عشان الشاشات
  // اللي لسه بتستخدمها تتلون صح من غير تغيير منطق.
  static const tealDark = ink;
  static const teal = mustardDark;
  static const orange = mustard;

  /// ألوان اللاعيبة بالترتيب.
  static const playerColors = [
    mustard,
    mint,
    peach,
    lavender,
    sky,
    Color(0xFFF7A8B8),
    Color(0xFFB5E48C),
    Color(0xFFFFD6A5),
  ];

  static Color playerColor(int index) =>
      playerColors[index % playerColors.length];
}

/// أرقام عربية مشرقية للعرض بس (١٢٣) — ما بتأثرش على أي
/// منطق ولا أكواد غرف.
String arNum(Object value) {
  const eastern = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return value.toString().replaceAllMapped(
    RegExp(r'[0-9]'),
    (m) => eastern[int.parse(m.group(0)!)],
  );
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.mustard,
    primary: AppColors.ink,
    secondary: AppColors.coral,
    surface: AppColors.cream,
    onSurface: AppColors.ink,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.cream,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.cream,
      foregroundColor: AppColors.ink,
      elevation: 0,
      titleTextStyle: TextStyle(
        color: AppColors.ink,
        fontSize: 22,
        fontWeight: FontWeight.w900,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.ink,
        foregroundColor: AppColors.cream,
        disabledBackgroundColor: AppColors.ink.withValues(alpha: 0.35),
        disabledForegroundColor: AppColors.cream,
        textStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
        shape: const StadiumBorder(),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.creamCard,
        foregroundColor: AppColors.ink,
        side: const BorderSide(color: AppColors.ink, width: 2.5),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 15),
        shape: const StadiumBorder(),
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.creamCard,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.ink, width: 2.5),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.creamCard,
      selectedColor: AppColors.mustard,
      side: const BorderSide(color: AppColors.ink, width: 2),
      labelStyle: const TextStyle(
        color: AppColors.ink,
        fontWeight: FontWeight.w900,
      ),
      shape: const StadiumBorder(),
      showCheckmark: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.creamCard,
      labelStyle: const TextStyle(color: AppColors.inkSoft),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.ink, width: 2.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.ink, width: 2.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.mustardDark, width: 3),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: AppColors.ink, width: 2.5),
      ),
      titleTextStyle: const TextStyle(
        color: AppColors.ink,
        fontSize: 24,
        fontWeight: FontWeight.w900,
      ),
      contentTextStyle: const TextStyle(color: AppColors.ink, fontSize: 16),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: const TextStyle(color: AppColors.cream),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      behavior: SnackBarBehavior.floating,
    ),
    textTheme: const TextTheme(
      displaySmall: TextStyle(
        color: AppColors.ink,
        fontWeight: FontWeight.w900,
      ),
      headlineMedium: TextStyle(
        color: AppColors.ink,
        fontWeight: FontWeight.w900,
      ),
      headlineSmall: TextStyle(
        color: AppColors.ink,
        fontWeight: FontWeight.w900,
      ),
      titleMedium: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w900),
      bodyMedium: TextStyle(color: AppColors.ink, fontSize: 16),
      bodySmall: TextStyle(color: AppColors.inkSoft),
    ),
  );
}

/// زرار pill بحافة سفلية أغمق بتدي إحساس 3D ملموس،
/// وبيغوص لتحت لما يتداس.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.background = AppColors.ink,
    this.foreground = AppColors.cream,
    this.edge,
    this.fontSize = 20,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color background;
  final Color foreground;

  /// لون الحافة السفلية؛ الافتراضي أغمق من الخلفية.
  final Color? edge;
  final double fontSize;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final bg = enabled
        ? widget.background
        : widget.background.withValues(alpha: 0.4);
    final edge =
        widget.edge ??
        Color.lerp(widget.background, Colors.black, 0.45) ??
        widget.background;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTap: widget.onPressed,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 70),
        transform: Matrix4.translationValues(0, _down ? 4 : 0, 0),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.ink, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: enabled ? edge : edge.withValues(alpha: 0.4),
              offset: Offset(0, _down ? 1 : 5),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.icon != null) ...[
              Icon(widget.icon, color: widget.foreground, size: 24),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(
                widget.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: widget.foreground,
                  fontSize: widget.fontSize,
                  fontWeight: FontWeight.w900,
                  height: 1.15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// شيب معلومات/اختيار بالستايل الجديد.
class DesignChip extends StatelessWidget {
  const DesignChip({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.onTap,
    this.background,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color:
            background ?? (selected ? AppColors.mustard : AppColors.creamCard),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.ink, width: 2),
        boxShadow: selected
            ? const [BoxShadow(color: AppColors.ink, offset: Offset(0, 3))]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 17, color: AppColors.ink),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 15,
                fontWeight: FontWeight.w900,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: chip,
    );
  }
}

/// كارت بحدود منقطة (مكان فاضي / ضيف لاعب).
class DashedBox extends StatelessWidget {
  const DashedBox({super.key, required this.child, this.onTap, this.color});

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final box = CustomPaint(
      painter: _DashedBorderPainter(color ?? AppColors.inkSoft),
      child: child,
    );
    if (onTap == null) return box;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: box,
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(24),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 9), paint);
        distance += 16;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color;
}

/// صف موز للزخرفة.
class BananaRow extends StatelessWidget {
  const BananaRow({super.key, this.count = 5});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Transform.rotate(
              angle: (i.isEven ? -0.28 : 0.28),
              child: const Text('🍌', style: TextStyle(fontSize: 26)),
            ),
          ),
      ],
    );
  }
}

/// أفاتار لاعب ملون بحرف اسمه وحدود غامقة سميكة،
/// وشارة صغيرة اختيارية (أنت/بوت/مضيف).
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({
    super.key,
    required this.name,
    required this.colorIndex,
    this.size = 52,
    this.badge,
    this.isFullMonkey = false,
    this.highlight = false,
  });

  final String name;
  final int colorIndex;
  final double size;
  final String? badge;
  final bool isFullMonkey;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty ? '؟' : name.trim().characters.first;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isFullMonkey
                ? AppColors.coral
                : AppColors.playerColor(colorIndex),
            shape: BoxShape.circle,
            border: Border.all(
              color: highlight ? AppColors.mustard : AppColors.ink,
              width: highlight ? 4.5 : 3,
            ),
            boxShadow: highlight
                ? const [BoxShadow(color: AppColors.ink, offset: Offset(0, 3))]
                : null,
          ),
          child: isFullMonkey
              ? Text('🐒', style: TextStyle(fontSize: size * 0.52))
              : Text(
                  letter,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: size * 0.46,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
        ),
        if (badge != null)
          PositionedDirectional(
            end: -8,
            bottom: -6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.cream, width: 1.5),
              ),
              child: Text(
                badge!,
                style: const TextStyle(
                  color: AppColors.cream,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  height: 1.1,
                ),
              ),
            ),
          ),
      ],
    );
  }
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
