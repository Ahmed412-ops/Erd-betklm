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
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IconButton(
                  tooltip: 'الإعدادات',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.creamCard,
                    side: const BorderSide(color: AppColors.ink, width: 2.5),
                  ),
                  onPressed: () {
                    FeedbackFx(settings).button();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SettingsScreen(settings: settings),
                      ),
                    );
                  },
                  icon: const Icon(Icons.settings, color: AppColors.ink),
                ),
              ),
              // اللوجو الأصلي جوه الدايرة الصفرا بتاعة الديزاين.
              Container(
                width: 216,
                height: 216,
                decoration: BoxDecoration(
                  color: AppColors.mustard,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.ink, width: 4),
                  boxShadow: const [
                    BoxShadow(color: AppColors.ink, offset: Offset(0, 6)),
                  ],
                ),
                padding: const EdgeInsets.all(14),
                child: ClipOval(
                  child: Image.memory(
                    base64Decode(logoBase64),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'القرد بيتكلم',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 52,
                  fontWeight: FontWeight.w900,
                  color: AppColors.ink,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'لعبة كلمات الشلة — على موبايل واحد',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: AppColors.inkSoft,
                ),
              ),
              const SizedBox(height: 14),
              const BananaRow(),
              const SizedBox(height: 26),
              SizedBox(
                width: double.infinity,
                child: ChunkyButton(
                  label: 'العب مع الشلة',
                  icon: Icons.groups,
                  fontSize: 23,
                  onPressed: () {
                    FeedbackFx(settings).button();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SetupScreen(settings: settings),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ChunkyButton(
                  label: 'غرفة أونلاين',
                  icon: Icons.public,
                  background: AppColors.creamCard,
                  foreground: AppColors.ink,
                  fontSize: 21,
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
                ),
              ),
              const SizedBox(height: 18),
              TextButton.icon(
                onPressed: () {
                  FeedbackFx(settings).button();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RulesScreen()),
                  );
                },
                icon: const Icon(Icons.menu_book, color: AppColors.ink),
                label: const Text(
                  'إزاي تلعب؟',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    decoration: TextDecoration.underline,
                    decorationThickness: 2,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  DesignChip(label: '٣ لـ ٨ لاعيبة', icon: Icons.groups),
                  DesignChip(label: 'بوت يلعب معاك', icon: Icons.smart_toy),
                  DesignChip(label: 'من غير نت', icon: Icons.wifi_off),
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
                      seconds == 60 ? 'دقيقة كاملة' : '${arNum(seconds)} ثانية',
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
              subtitle: const Text(
                'محلي بس — الأونلاين من غير موسيقى عشان المايك',
              ),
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
                'وقت الرد على تحدي «أشك» ثابت ١٥ ثانية.',
                style: TextStyle(color: AppColors.inkSoft),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
