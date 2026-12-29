import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import 'avatars.dart';
import 'common.dart';

/// لاعب ينفع القرد الكامل يقول إنه رد عليه.
class ClaimTarget {
  const ClaimTarget({
    required this.name,
    required this.quarters,
    required this.colorIndex,
  });

  final String name;
  final int quarters;

  /// رقم اللاعب الثابت: لون الأفاتار، وبيه الاختيار بيفضل على نفس
  /// اللاعب لو القايمة اتغيرت.
  final int colorIndex;
}

/// محتوى شاشة «القرد بيتكلم»: القرد الكامل بيختار مين رد عليه.
/// بياخد الارتفاع المتاح كله: القايمة بتتسحب والتأكيد ثابت تحت.
/// محتاج Material فوقيه (Scaffold مثلًا) وما بيقفلش نفسه.
class MonkeyClaimPicker extends StatefulWidget {
  const MonkeyClaimPicker({
    super.key,
    required this.monkeyName,
    required this.targets,
    required this.onConfirm,
    this.monkeyNames = const [],
    this.monkeyIndex = 0,
    this.onMonkeyChanged,
    this.onClose,
    this.confirmLabel = 'وقعته! رد عليا',
    this.initialTarget = 0,
    this.enabled = true,
  });

  /// القرد اللي بيتكلم دلوقتي.
  final String monkeyName;
  final List<ClaimTarget> targets;

  /// بياخد مكان اللاعب المختار في [targets].
  final ValueChanged<int> onConfirm;

  /// لو أكتر من قرد كامل على نفس الموبايل: أساميهم والمختار منهم.
  /// أقل من اتنين = من غير اختيار.
  final List<String> monkeyNames;
  final int monkeyIndex;
  final ValueChanged<int>? onMonkeyChanged;

  /// null = من غير زرار قفل.
  final VoidCallback? onClose;
  final String confirmLabel;

  /// المختار في الأول (مكانه في [targets])، null = محدش.
  final int? initialTarget;

  /// false = الشاشة للعرض بس (مثلًا الطلب بيتبعت).
  final bool enabled;

  @override
  State<MonkeyClaimPicker> createState() => _MonkeyClaimPickerState();
}

class _MonkeyClaimPickerState extends State<MonkeyClaimPicker> {
  /// رقم اللاعب ([ClaimTarget.colorIndex]) مش مكانه في القايمة.
  int? _selectedId;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTarget;
    if (initial != null && initial >= 0 && initial < widget.targets.length) {
      _selectedId = widget.targets[initial].colorIndex;
    }
  }

  @override
  Widget build(BuildContext context) {
    final targets = widget.targets;
    final selected = targets.indexWhere((t) => t.colorIndex == _selectedId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.onClose != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: SquareIconButton(
                icon: Icons.close_rounded,
                onPressed: widget.onClose,
                tooltip: 'رجوع للعب',
              ),
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(),
                const SizedBox(height: 18),
                if (widget.monkeyNames.length > 1) ...[
                  _question('مين القرد الكامل اللي وقّعه؟'),
                  const SizedBox(height: 8),
                  ..._monkeyChoices(),
                  const SizedBox(height: 10),
                ],
                _question('مين اللي رد عليك؟'),
                const SizedBox(height: 8),
                for (final (i, target) in targets.indexed) ...[
                  _TargetCard(
                    target: target,
                    selected: i == selected,
                    onTap: widget.enabled
                        ? () => setState(() => _selectedId = target.colorIndex)
                        : null,
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: ChunkyButton(
            label: widget.confirmLabel,
            icon: Icons.chat_bubble_outline_rounded,
            onPressed: widget.enabled && selected >= 0
                ? () => widget.onConfirm(selected)
                : null,
          ),
        ),
      ],
    );
  }

  Widget _header() {
    return Row(
      spacing: 14,
      children: [
        const ExcludeSemantics(child: MonkeyBadge(size: 112, talking: true)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.monkeyName} بقى قرد كامل',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  height: 1.4,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('القرد بيتكلم.', style: displayStyle(34)),
              ),
              const Text(
                'استفزهم، ولو حد رد عليك ترجع اللعب',
                style: TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _question(String text) => Semantics(
    header: true,
    child: Text(
      text,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
    ),
  );

  /// القرود صفين صفين عشان الأسامي الطويلة تفضل مقروءة.
  List<Widget> _monkeyChoices() {
    final names = widget.monkeyNames;
    Widget pill(int i) => Expanded(
      child: i < names.length
          ? ChoicePill(
              label: names[i],
              selected: i == widget.monkeyIndex,
              onTap: widget.enabled && widget.onMonkeyChanged != null
                  ? () => widget.onMonkeyChanged!(i)
                  : null,
            )
          : const SizedBox(),
    );
    return [
      for (var i = 0; i < names.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(spacing: 8, children: [pill(i), pill(i + 1)]),
        ),
    ];
  }
}

class _TargetCard extends StatelessWidget {
  const _TargetCard({
    required this.target,
    required this.selected,
    required this.onTap,
  });

  final ClaimTarget target;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: CreamCard(
          borderColor: selected ? AppColors.brown : AppColors.outline,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          onTap: onTap,
          child: Row(
            spacing: 12,
            children: [
              LetterAvatar(
                name: target.name,
                colorIndex: target.colorIndex,
                size: 36,
              ),
              Expanded(
                child: Text(
                  target.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                // الصفر العربي (٠) شبه النقطة، فبنكتبه كلام.
                target.quarters == 0
                    ? 'من غير أرباع'
                    : '${arNum(target.quarters)} ربع',
                style: const TextStyle(color: AppColors.inkSoft, fontSize: 14),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppColors.brown : AppColors.outline,
                size: 26,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// زراير «رد فعلًا ولا لأ»: أخضر مليان وأحمر بحدود. null = مقفول.
class MonkeyClaimAnswerButtons extends StatelessWidget {
  const MonkeyClaimAnswerButtons({
    super.key,
    required this.onYes,
    required this.onNo,
  });

  final VoidCallback? onYes;
  final VoidCallback? onNo;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: OutlineButton2(
            label: 'أيوه، رد عليه',
            onPressed: onYes,
            color: AppColors.yellow,
            background: AppColors.green,
            borderColor: AppColors.green,
          ),
        ),
        Expanded(
          child: OutlineButton2(
            label: 'لا، ما ردش',
            onPressed: onNo,
            color: AppColors.coralDark,
            borderColor: AppColors.coralDark,
          ),
        ),
      ],
    );
  }
}

/// يفتح صفحة الوقعة للمحلي (نفس الموبايل) ويرجّع مكان القرد في
/// [monkeyNames] ومكان اللي رد في [targets]، أو null لو اتقفلت.
Future<({int monkey, int target})?> showMonkeyClaimPage(
  BuildContext context, {
  required List<String> monkeyNames,
  required List<ClaimTarget> targets,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<({int monkey, int target})>(
      fullscreenDialog: true,
      builder: (_) =>
          _MonkeyClaimPage(monkeyNames: monkeyNames, targets: targets),
    ),
  );
}

class _MonkeyClaimPage extends StatefulWidget {
  const _MonkeyClaimPage({required this.monkeyNames, required this.targets});

  final List<String> monkeyNames;
  final List<ClaimTarget> targets;

  @override
  State<_MonkeyClaimPage> createState() => _MonkeyClaimPageState();
}

class _MonkeyClaimPageState extends State<_MonkeyClaimPage> {
  int _monkey = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: MonkeyClaimPicker(
          monkeyName: widget.monkeyNames[_monkey],
          monkeyNames: widget.monkeyNames,
          monkeyIndex: _monkey,
          onMonkeyChanged: (i) => setState(() => _monkey = i),
          targets: widget.targets,
          onClose: () => Navigator.of(context).pop(),
          onConfirm: (target) =>
              Navigator.of(context).pop((monkey: _monkey, target: target)),
        ),
      ),
    );
  }
}

/// تأكيد الوقعة من لاعب تاني (المحلي). true = رد فعلًا.
/// ما بيتقفلش بالدوس برا.
Future<bool?> showMonkeyClaimConfirm(
  BuildContext context, {
  required String monkeyName,
  required String replierName,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(AppDims.screenPadding),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(
          color: AppColors.outline,
          width: AppDims.borderWidth,
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'تأكيد الوقعة',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'لاعب تاني غير $monkeyName و$replierName '
                'يدوس تأكيد لو $replierName رد فعلًا على القرد.',
                style: const TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: 15,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 16),
              MonkeyClaimAnswerButtons(
                onYes: () => Navigator.of(context).pop(true),
                onNo: () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
