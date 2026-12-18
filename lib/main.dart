import 'package:material_ui/material_ui.dart';

import 'audio/game_audio.dart';
import 'online/room_service.dart';
import 'ui/app_theme.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // لو Firebase ما اتهيأش، المحلي يشتغل والأونلاين يتعطل برسالة.
  final firebaseReady = await tryInitFirebase();
  runApp(ErdBetklmApp(firebaseReady: firebaseReady));
}

/// القرد بيتكلم — لعبة ربع قرد الجماعية (دول بس في النسخة الأولى).
/// مودين: محلي على نفس الموبايل + بوتات (أوفلاين)،
/// وأونلاين غرف خاصة بكود دعوة عبر Firebase.
class ErdBetklmApp extends StatefulWidget {
  const ErdBetklmApp({super.key, this.firebaseReady = false});

  final bool firebaseReady;

  @override
  State<ErdBetklmApp> createState() => _ErdBetklmAppState();
}

class _ErdBetklmAppState extends State<ErdBetklmApp>
    with WidgetsBindingObserver {
  final GameSettings _settings = GameSettings();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // الإعدادات المحفوظة الأول، وبعدها الموسيقى تشتغل حسب اختيار اللاعب.
    _settings.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    GameAudio.instance.stopMusic();
    _settings.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_settings.music) GameAudio.instance.startMusic();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      GameAudio.instance.stopMusic();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'القرد بيتكلم',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      // العربي RTL على التطبيق كله وكل الشاشات اللي بتتفتح منه،
      // مش الشاشة الرئيسية بس (كانت الحروف بتتمشي من الشمال).
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: HomeScreen(
        settings: _settings,
        firebaseReady: widget.firebaseReady,
      ),
    );
  }
}
