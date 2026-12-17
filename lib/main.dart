import 'package:material_ui/material_ui.dart';

import 'ui/app_theme.dart';
import 'online/room_service.dart';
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

class _ErdBetklmAppState extends State<ErdBetklmApp> {
  final GameSettings _settings = GameSettings();

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'القرد بيتكلم',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: HomeScreen(
          settings: _settings,
          firebaseReady: widget.firebaseReady,
        ),
      ),
    );
  }
}
