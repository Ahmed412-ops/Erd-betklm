import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const ErdBetklmApp());
}

/// القرد بيتكلم — لعبة ربع قرد الجماعية (دول بس في النسخة الأولى).
/// دي شاشة بداية تجريبية للتأكد من خط البناء والـ release،
/// محرك اللعبة نفسه هيتبني بعد كده على القواعد في RULES.md.
class ErdBetklmApp extends StatelessWidget {
  const ErdBetklmApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'القرد بيتكلم',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFF2B705)),
        useMaterial3: true,
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: HomeScreen(),
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('🐒', style: TextStyle(fontSize: 96)),
                const SizedBox(height: 16),
                Text(
                  'القرد بيتكلم',
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  'لعبة ربع قرد: زوّد حرف، راوغ، واقفل اسم دولة على اللي بعدك... '
                  'بس خلي بالك، القرد اللي بيطلع بره ممكن يوقّعك ويرجع مكانك!',
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                FilledButton(
                  onPressed: null,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    child: Text('العب — قريبًا'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
