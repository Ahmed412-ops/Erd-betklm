import 'package:material_ui/material_ui.dart';

import '../data/countries_data.dart';
import 'app_theme.dart';
import 'online_screen.dart';
import 'setup_screen.dart';
import 'widgets/avatars.dart';
import 'widgets/common.dart';

/// رقم النسخة اللي بيتعرض في الفوتر. لازم يفضل مطابق لـ pubspec.yaml
/// (قبل الـ +)، والاختبار بيتأكد من ده.
const appVersion = '0.4.5';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.settings,
    this.firebaseReady = false,
  });
  final GameSettings settings;
  final bool firebaseReady;

  /// فتح شاشة من الرئيسية مع صوت الزرار قبلها (زي ما كان).
  void _open(BuildContext context, WidgetBuilder builder) {
    FeedbackFx(settings).button();
    Navigator.of(context).push(MaterialPageRoute(builder: builder));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LeafBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDims.screenPadding,
              ),
              child: ConstrainedBox(
                // لو الشاشة طويلة الزراير تنزل تحت، ولو قصيرة الصفحة تسكرول.
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 32),
                      const Spacer(),
                      const Center(
                        child: MonkeyBadge(
                          talking: true,
                          bubbleText: 'رد عليا!',
                        ),
                      ),
                      const SizedBox(height: 24),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'القرد بيتكلم',
                          maxLines: 1,
                          style: displayStyle(54),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'زوّد حرف، بلّف، واقفل اسم دولة على اللي بعدك... '
                        'واللي يجمع ٤ أرباع يبقى قرد.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.5,
                          color: AppColors.inkSoft,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Spacer(flex: 4),
                      RaisedFace(
                        height: 104,
                        color: AppColors.brown,
                        edgeColor: AppColors.brownEdge,
                        onTap: () => _open(
                          context,
                          (_) => SetupScreen(settings: settings),
                        ),
                        child: _menuRow(
                          icon: Icons.smartphone_rounded,
                          title: 'العب محلي',
                          subtitle: '٣ لـ ٨ على نفس الموبايل + بوتات',
                          titleColor: AppColors.yellow,
                          subtitleColor: AppColors.cream,
                          iconColor: AppColors.yellow,
                        ),
                      ),
                      const SizedBox(height: 12),
                      CreamCard(
                        borderColor: AppColors.outline,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 14,
                        ),
                        onTap: () => _open(
                          context,
                          (_) => OnlineEntryScreen(
                            settings: settings,
                            firebaseReady: firebaseReady,
                          ),
                        ),
                        child: _menuRow(
                          icon: Icons.mic_rounded,
                          title: 'العب أونلاين',
                          subtitle: 'غرفة خاصة بكود، والمايك مفتوح',
                          titleColor: AppColors.ink,
                          subtitleColor: AppColors.inkSoft,
                          iconColor: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        spacing: 12,
                        children: [
                          Expanded(
                            child: OutlineButton2(
                              label: 'القواعد',
                              icon: Icons.menu_book_rounded,
                              onPressed: () =>
                                  _open(context, (_) => const RulesScreen()),
                            ),
                          ),
                          Expanded(
                            child: OutlineButton2(
                              label: 'الإعدادات',
                              icon: Icons.settings_rounded,
                              onPressed: () => _open(
                                context,
                                (_) => SettingsScreen(settings: settings),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Text(
                        '${arNum(allCountries.length)} دولة جوه اللعبة · v$appVersion',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.inkSoft,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// صف الكارت الكبير: أيقونة في البداية (يمين)، عنوان ووصف، وسهم في النهاية (شمال).
Widget _menuRow({
  required IconData icon,
  required String title,
  required String subtitle,
  required Color titleColor,
  required Color subtitleColor,
  required Color iconColor,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
    child: Row(
      children: [
        Icon(icon, size: 32, color: iconColor),
        const SizedBox(width: 14),
        Expanded(
          // لو الكلام اتزحم على شاشة صغيرة بيتصغّر بدل ما يفيض.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                    color: titleColor,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: AppFonts.body,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: subtitleColor,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        // السهم بيتعكس لوحده مع RTL، فبيشاور للشمال زي الديزاين.
        Icon(Icons.chevron_right_rounded, size: 28, color: iconColor),
      ],
    ),
  );
}

/// دايرة بنية فيها رقم القاعدة.
class _NumberCircle extends StatelessWidget {
  const _NumberCircle({required this.number});
  final int number;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.brown,
        shape: BoxShape.circle,
      ),
      child: Text(
        arNum(number),
        style: const TextStyle(
          color: AppColors.yellow,
          fontSize: 16,
          fontWeight: FontWeight.w800,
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
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDims.screenPadding),
          children: [
            ScreenHeader(
              title: 'قواعد اللعبة',
              onBack: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 20),
            for (final (i, (title, body)) in _rules.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: CreamCard(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _NumberCircle(number: i + 1),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              arNum(body),
                              style: const TextStyle(
                                fontSize: 15,
                                height: 1.6,
                                color: AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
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
      body: SafeArea(
        child: ListenableBuilder(
          listenable: settings,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.all(AppDims.screenPadding),
            children: [
              ScreenHeader(
                title: 'الإعدادات',
                onBack: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: 24),
              const Text(
                'وقت الدور',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                spacing: 8,
                children: [
                  for (final seconds in turnSecondOptions)
                    Expanded(
                      child: ChoicePill(
                        label: seconds == 60 ? 'دقيقة' : '${arNum(seconds)}ث',
                        selected: settings.turnSeconds == seconds,
                        onTap: () {
                          FeedbackFx(settings).button();
                          settings.setTurnSeconds(seconds);
                        },
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'رد «أشك» ثابت ١٥ ثانية',
                style: TextStyle(fontSize: 14, color: AppColors.inkSoft),
              ),
              const SizedBox(height: 24),
              _SwitchCard(
                title: 'الموسيقى الخلفية',
                subtitle: 'بتتوطى لوحدها أثناء مكالمة الأونلاين',
                value: settings.music,
                onChanged: settings.setMusic,
              ),
              const SizedBox(height: 12),
              _SwitchCard(
                title: 'المؤثرات الصوتية',
                value: settings.sound,
                onChanged: (v) {
                  settings.setSound(v);
                  if (v) FeedbackFx(settings).ready();
                },
              ),
              const SizedBox(height: 12),
              _SwitchCard(
                title: 'الاهتزاز',
                value: settings.vibration,
                onChanged: settings.setVibration,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// كارت إعداد بمفتاح تشغيل: بني لما يتفتح، أصفر للدايرة.
class _SwitchCard extends StatelessWidget {
  const _SwitchCard({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    return CreamCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.inkSoft,
                    ),
                  ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: AppColors.brown,
            activeThumbColor: AppColors.yellow,
            inactiveTrackColor: AppColors.creamLight,
            inactiveThumbColor: AppColors.brown,
            trackOutlineColor: const WidgetStatePropertyAll(AppColors.brown),
          ),
        ],
      ),
    );
  }
}
