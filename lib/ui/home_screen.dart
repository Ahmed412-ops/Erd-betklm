import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../data/logo_data.dart';
import 'app_theme.dart';
import 'online_screen.dart';
import 'setup_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.settings,
    this.firebaseReady = false,
  });
  final GameSettings settings;
  final bool firebaseReady;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Image.memory(
                  base64Decode(logoBase64),
                  width: 240,
                  height: 240,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'القرد بيتكلم',
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.tealDark,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'زوّد حرف، راوغ، واقفل اسم دولة على اللي بعدك... '
                'وخلي بالك، القرد اللي بيطلع بره ممكن يوقّعك ويرجع مكانك!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    FeedbackFx(settings).button();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SetupScreen(settings: settings),
                      ),
                    );
                  },
                  icon: const Icon(Icons.groups),
                  label: const Text('العب محلي — نفس الموبايل وبوتات'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    FeedbackFx(settings).button();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => OnlineEntryScreen(
                          settings: settings,
                          firebaseReady: firebaseReady,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.public),
                  label: const Text('العب أونلاين — غرف خاصة'),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        FeedbackFx(settings).button();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const RulesScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.menu_book),
                      label: const Text('القواعد'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        FeedbackFx(settings).button();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => SettingsScreen(settings: settings),
                          ),
                        );
                      },
                      icon: const Icon(Icons.settings),
                      label: const Text('الإعدادات'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  static const _rules = [
    (
      'الفكرة',
      'بنبني اسم دولة حرف حرف، كل لاعب في دوره يزوّد حرف واحد. ممكن تبلف بحرف مالوش دولة وراه، بس لو اتشك فيك هتتحاسب.',
    ),
    (
      'اقفل على اللي بعدك',
      'لو حرفك قفّل اسم دولة كاملة، اللي بعدك هو اللي يلبس ربع قرد ويبدأ كلمة جديدة. بس لو الدولة بداية دولة أطول (مالي وماليزيا) اللعب بيكمل.',
    ),
    (
      'أشك',
      'بدل ما تزوّد حرف، دوس «أشك» لو شاكك في اللي قبلك. لازم يقول دولة بتبدأ بالحروف في 15 ثانية. اللي يكسب التحدي يبدأ، والخسران يلبس ربع.',
    ),
    ('الوقت', 'لو وقت دورك خلص من غير ما تلعب، تلبس ربع وتبدأ انت من جديد.'),
    (
      'القرد الكامل بيتكلم',
      'اللي يجمع 4 أرباع يبقى قرد كامل ويطلع بره اللعب، بس يفضل يتكلم ويستفزكم. لو لاعب نشط رد عليه، القرد ينزل ربع ويرجع ويدخل مكان اللي رد، والدور يبدأ من عنده. ده في لعب البشر على نفس الموبايل بس.',
    ),
    (
      'الوقعة أونلاين',
      'القرد الكامل يدّعي «وقعته! رد عليا» وباقي اللي في الغرفة يصوّتوا في 15 ثانية: الأغلبية تحسم ويظهر عدد نعم ولا بس من غير أسماء. لو تعادلت الأصوات، العملة تحسمها على الشاشة كاملة: قرد يعني يرجع يلعب وموزة يعني ما يرجعش.',
    ),
    (
      'النهاية',
      'لو فضل لاعبين اتنين وواحد بقى قرد كامل، بيخسر خلاص والتاني يكسب، مفيش رجوع.',
    ),
    (
      'قاعدة «ال»',
      'الدول اللي بتبدأ بـ«ال» بتتلعب من غيرها: السعودية = سعودية، اليمن = يمن. إنما ألمانيا بتبدأ بألف أصلية. والدولة ما تتكررش في نفس الجيم.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('قواعد اللعبة')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (final (title, body) in _rules)
            Card(
              child: ListTile(
                title: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(body),
              ),
            ),
        ],
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});
  final GameSettings settings;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'وقت الدور',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final seconds in turnSecondOptions)
                  ChoiceChip(
                    label: Text(
                      seconds == 60 ? 'دقيقة كاملة' : '$seconds ثانية',
                    ),
                    selected: settings.turnSeconds == seconds,
                    onSelected: (_) {
                      FeedbackFx(settings).button();
                      settings.setTurnSeconds(seconds);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('الموسيقى الخلفية'),
              subtitle: const Text('بتتوطى لوحدها أثناء مكالمة الأونلاين'),
              value: settings.music,
              onChanged: settings.setMusic,
            ),
            SwitchListTile(
              title: const Text('المؤثرات الصوتية'),
              value: settings.sound,
              onChanged: (v) {
                settings.setSound(v);
                if (v) FeedbackFx(settings).ready();
              },
            ),
            SwitchListTile(
              title: const Text('الاهتزاز'),
              value: settings.vibration,
              onChanged: settings.setVibration,
            ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'وقت الرد على تحدي «أشك» ثابت 15 ثانية.',
                style: TextStyle(color: Colors.black54),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
