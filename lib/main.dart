import 'package:material_ui/material_ui.dart';

import 'ui/app_theme.dart';
import 'ui/home_screen.dart';

void main() {
  runApp(const ErdBetklmApp());
}

/// القرد بيتكلم — لعبة ربع قرد الجماعية (دول بس في النسخة الأولى).
/// المود المحلي: لعب على نفس الموبايل + بوتات، والأونلاين مرحلة تانية.
class ErdBetklmApp extends StatefulWidget {
  const ErdBetklmApp({super.key});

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
        child: HomeScreen(settings: _settings),
      ),
    );
  }
}
