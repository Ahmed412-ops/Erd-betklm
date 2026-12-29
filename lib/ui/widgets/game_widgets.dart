import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../engine/normalize.dart';
import '../app_theme.dart';
import '../letters_display.dart';
import 'avatars.dart';
import 'common.dart';

/// من كام ثانية المؤقت يقلب مرجاني.
const _urgentSeconds = 3;

/// حلقة الوقت: بتفضى مع عقارب الساعة والثواني في النص.
class TimerRing extends StatelessWidget {
  const TimerRing({
    super.key,
    required this.fraction,
    required this.seconds,
    this.size = 50,
  });

  final double fraction;
  final int seconds;
  final double size;

  @override
  Widget build(BuildContext context) {
    final urgent = seconds <= _urgentSeconds;
    return Semantics(
      label: 'باقي ${arCount(seconds)} ثانية',
      excludeSemantics: true,
      child: CustomPaint(
        painter: _RingPainter(
          fraction.clamp(0.0, 1.0),
          urgent ? AppColors.coral : AppColors.brown,
        ),
        child: SizedBox.square(
          dimension: size,
          child: Center(
            // «٠» شكله نقطة، فلما الوقت يخلص بتظهر أيقونة.
            child: seconds <= 0
                ? Icon(
                    Icons.timer_off_rounded,
                    size: size * .46,
                    color: AppColors.coralDark,
                  )
                : Text(
                    arNum(seconds),
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: urgent ? AppColors.coralDark : AppColors.ink,
                      fontSize: size * .4,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.fraction, this.color);

  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .1;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = AppColors.outline;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * fraction,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.color != color;
}

/// كارت «الدور عليك» وجنبه حلقة الوقت.
class TurnCard extends StatelessWidget {
  const TurnCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.fraction,
    required this.seconds,
  });

  final String title;
  final String? subtitle;
  final double fraction;
  final int seconds;

  @override
  Widget build(BuildContext context) {
    return CreamCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        spacing: 16,
        children: [
          TimerRing(fraction: fraction, seconds: seconds),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.5,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// شريط الوقت الباقي (شاشة الشك).
class TimeBar extends StatelessWidget {
  const TimeBar({
    super.key,
    required this.fraction,
    required this.seconds,
    this.label = 'الوقت الباقي',
  });

  final double fraction;
  final int seconds;
  final String label;

  @override
  Widget build(BuildContext context) {
    final urgent = seconds <= _urgentSeconds;
    const style = TextStyle(fontSize: 15, fontWeight: FontWeight.w800);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
            Text(
              '${arCount(seconds)} ث',
              style: urgent
                  ? style.copyWith(color: AppColors.coralDark)
                  : style,
            ),
          ],
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 10,
            width: double.infinity,
            color: AppColors.cream,
            // زي الديزاين: الباقي ثابت على الشمال والفاضي بيزيد يمين.
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: fraction.clamp(0.0, 1.0),
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: urgent ? AppColors.coral : AppColors.brown,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// كيبورد الحروف 7×4 في صينية غامقة. المفتاح مش أقصر من 42.
class LetterKeyboard extends StatelessWidget {
  const LetterKeyboard({
    super.key,
    required this.enabled,
    required this.onLetter,
  });

  final bool enabled;
  final ValueChanged<String> onLetter;

  static const _columns = 7;
  static const _gap = 6.0;
  static const _padding = 10.0;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final keyWidth =
              (constraints.maxWidth - _padding * 2 - _gap * (_columns - 1)) /
              _columns;
          final keyHeight = (keyWidth * 1.1).clamp(42.0, 56.0);
          return Container(
            padding: const EdgeInsets.all(_padding),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: _gap,
              children: [
                for (var i = 0; i < keyboardLetters.length; i += _columns)
                  Row(
                    spacing: _gap,
                    children: [
                      for (final letter
                          in keyboardLetters.skip(i).take(_columns))
                        Expanded(child: _key(letter, keyHeight)),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _key(String letter, double height) => RaisedFace(
    height: height,
    edge: 3,
    radius: 12,
    color: enabled ? AppColors.cream : const Color(0xFFB39A63),
    edgeColor: enabled ? AppColors.outline : const Color(0xFF7A5A1C),
    onTap: enabled ? () => onLetter(letter) : null,
    child: Text(
      letter,
      textScaler: TextScaler.noScaling,
      style: const TextStyle(
        color: AppColors.ink,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        height: 1.2,
      ),
    ),
  );
}

/// محتوى شاشة «أشك» كله. بيتسحب لما كيبورد الموبايل يفتح، والعلامة
/// اللي فوق بتستخبى عشان الخانة والوقت يفضلوا باينين.
class ChallengePanel extends StatelessWidget {
  const ChallengePanel({
    super.key,
    required this.challengerName,
    required this.challengedName,
    required this.letters,
    required this.fraction,
    required this.seconds,
    required this.canAnswer,
    required this.controller,
    required this.onSubmit,
    required this.onGiveUp,
    this.waitingText = 'مستنيين الرد...',
  });

  final String challengerName;
  final String challengedName;
  final String letters;
  final double fraction;
  final int seconds;
  final bool canAnswer;
  final TextEditingController controller;
  final ValueChanged<String> onSubmit;
  final VoidCallback onGiveUp;

  /// بيظهر مكان الخانة والزراير لما [canAnswer] تبقى false.
  final String waitingText;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 440;
        final gap = compact ? 10.0 : 20.0;
        final title = '$challengerName شك في $challengedName!';
        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: AppDims.screenPadding,
            vertical: compact ? 8 : 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!compact) ...[
                const Center(child: _MagnifierBadge()),
                const SizedBox(height: 8),
              ],
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: displayStyle(
                  compact || title.length > 24 ? 26 : 36,
                  color: AppColors.coralDark,
                ),
              ),
              SizedBox(height: compact ? 4 : 10),
              Text(
                'يا $challengedName، إيه الدولة اللي في بالك؟ '
                'لازم تبدأ بالحروف دي.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: compact ? 14 : 16,
                  height: 1.6,
                ),
              ),
              SizedBox(height: compact ? 8 : 16),
              LettersDisplay(letters: letters, highlightLast: false),
              SizedBox(height: gap),
              TimeBar(fraction: fraction, seconds: seconds),
              SizedBox(height: gap),
              KeyedSubtree(
                key: const ValueKey('challenge-answer'),
                child: canAnswer ? _answer() : _waiting(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _answer() {
    OutlineInputBorder border(double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppDims.cardRadius),
      borderSide: BorderSide(color: AppColors.brown, width: width),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ExcludeSemantics(
          child: Text(
            'اسم الدولة',
            style: TextStyle(
              color: AppColors.inkSoft,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Semantics(
          label: 'اسم الدولة',
          child: TextField(
            controller: controller,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: onSubmit,
            // مساحة تحت الخانة عشان الزراير تبان فوق الكيبورد.
            scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 90),
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              height: 1.4,
            ),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 12,
              ),
              enabledBorder: border(AppDims.borderWidth),
              focusedBorder: border(AppDims.borderWidth + .5),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Expanded(
              flex: 2,
              child: ChunkyButton(
                label: 'دي الدولة',
                onPressed: () => onSubmit(controller.text),
              ),
            ),
            Expanded(
              child: OutlineButton2(
                label: 'مش عارف',
                height: 60 - AppDims.buttonEdge,
                onPressed: onGiveUp,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _waiting() => CreamCard(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 10,
      children: [
        const Icon(Icons.hourglass_top_rounded, color: AppColors.inkSoft),
        Flexible(
          child: Text(
            waitingText,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _MagnifierBadge extends StatelessWidget {
  const _MagnifierBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 104,
      height: 104,
      decoration: BoxDecoration(
        color: AppColors.coral,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.cream, width: 10),
      ),
      child: const Icon(Icons.search_rounded, size: 42, color: AppColors.ink),
    );
  }
}

/// قصاصات ورق ثابتة ورا الفايز.
class ConfettiPainter extends CustomPainter {
  const ConfettiPainter();

  /// (مكان من عرض 390، لون، زاوية، عرض، طول). زاوية null = نقطة.
  static const _pieces = [
    (Offset(199, 14), AppColors.coral, null, 9.0, 9.0),
    (Offset(44, 44), AppColors.brown, .35, 10.0, 18.0),
    (Offset(333, 66), AppColors.coral, -.45, 10.0, 18.0),
    (Offset(93, 122), AppColors.green, -.75, 8.0, 14.0),
    (Offset(301, 142), AppColors.violet, .6, 8.0, 14.0),
    (Offset(23, 166), AppColors.brown, null, 8.0, 8.0),
    (Offset(359, 176), AppColors.brown, null, 8.0, 8.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (final (position, color, angle, width, height) in _pieces) {
      canvas.save();
      canvas.translate(position.dx * size.width / 390, position.dy);
      canvas.rotate(angle ?? 0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: width, height: height),
          Radius.circular(angle == null ? width : 3),
        ),
        Paint()..color = color,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter old) => false;
}

/// بيانات صف في ترتيب آخر الجيم.
class StandingRow {
  const StandingRow({
    required this.name,
    required this.quarters,
    required this.colorIndex,
    required this.isFullMonkey,
  });

  final String name;
  final int quarters;
  final int colorIndex;
  final bool isFullMonkey;
}

/// شاشة آخر الجيم. [standings] بترتيب العرض (الأول فوق).
class WinnerView extends StatelessWidget {
  const WinnerView({
    super.key,
    required this.winnerName,
    required this.winnerColorIndex,
    required this.standings,
    required this.countriesPlayed,
    this.challengesCount,
    required this.actions,
  });

  /// null = الجيم خلص من غير فايز.
  final String? winnerName;
  final int winnerColorIndex;
  final List<StandingRow> standings;
  final int countriesPlayed;

  /// null = كارت الدول لوحده بالعرض كله.
  final int? challengesCount;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    final winner = winnerName;
    final challenges = challengesCount;
    return SingleChildScrollView(
      child: Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 190,
            child: CustomPaint(painter: ConfettiPainter()),
          ),
          Padding(
            padding: const EdgeInsets.all(AppDims.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: winner == null
                      ? const Padding(
                          padding: EdgeInsets.only(top: 24, bottom: 12),
                          child: MonkeyBadge(size: 124),
                        )
                      : _CrownedAvatar(
                          name: winner,
                          colorIndex: winnerColorIndex,
                        ),
                ),
                const SizedBox(height: 4),
                if (winner != null)
                  const Text(
                    'الفائز',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    winner ?? 'خلص الجيم',
                    maxLines: 1,
                    style: displayStyle(winner == null ? 40 : 52),
                  ),
                ),
                if (winner != null) ...[
                  const SizedBox(height: 4),
                  const Text(
                    'الباقيين بقوا قرود كاملة',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 16),
                  ),
                ],
                const SizedBox(height: 16),
                for (final (i, row) in standings.indexed) ...[
                  _StandingCard(rank: i + 1, row: row),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: [
                    Expanded(
                      child: _StatCard(
                        value: countriesPlayed,
                        label: 'دولة اتلعبت',
                      ),
                    ),
                    if (challenges != null)
                      Expanded(
                        child: _StatCard(
                          value: challenges,
                          label: 'مرة حد قال «أشك»',
                          color: AppColors.coralDark,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                actions,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// أفاتار الفايز بحلقة وتاج.
class _CrownedAvatar extends StatelessWidget {
  const _CrownedAvatar({required this.name, required this.colorIndex});

  final String name;
  final int colorIndex;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 124,
      height: 148,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          const Positioned(
            top: 0,
            child: CustomPaint(size: Size(65, 34), painter: _CrownPainter()),
          ),
          Container(
            width: 124,
            height: 124,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.yellow,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.brown, width: 4),
            ),
            child: LetterAvatar(name: name, colorIndex: colorIndex, size: 104),
          ),
        ],
      ),
    );
  }
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, h * .13)
      ..lineTo(w * .26, h * .54)
      ..lineTo(w * .5, 0)
      ..lineTo(w * .74, h * .54)
      ..lineTo(w, h * .13)
      ..lineTo(w * .96, h)
      ..lineTo(w * .04, h)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.brown);
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.brownEdge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CrownPainter old) => false;
}

class _StandingCard extends StatelessWidget {
  const _StandingCard({required this.rank, required this.row});

  final int rank;
  final StandingRow row;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: CreamCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          spacing: 12,
          children: [
            SizedBox(
              width: 20,
              child: Text(
                arNum(rank),
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            LetterAvatar(name: row.name, colorIndex: row.colorIndex, size: 34),
            Expanded(
              child: Text(
                row.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            QuarterDashes(quarters: row.isFullMonkey ? 4 : row.quarters),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.value,
    required this.label,
    this.color = AppColors.ink,
  });

  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: CreamCard(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Column(
          children: [
            Text(
              arCount(value),
              style: TextStyle(
                color: color,
                fontSize: 26,
                fontWeight: FontWeight.w900,
                height: 1.4,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: const TextStyle(color: AppColors.inkSoft, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// إعلان نتيجة حدث (شك، وقت خلص، دولة اتقفلت) بشكل كروت النتيجة.
/// ما بيتقفلش بالدوس برا.
Future<void> showEventDialog(
  BuildContext context, {
  required String title,
  required String body,
  required IconData icon,
  required Color accent,
  String button = 'تمام، كمّل',
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(AppDims.screenPadding),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDims.cardRadius),
        side: BorderSide(color: accent, width: AppDims.borderWidth),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 14,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: contentOn(accent)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          body,
                          style: const TextStyle(
                            color: AppColors.inkSoft,
                            fontSize: 15,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              ChunkyButton(
                label: button,
                height: 54,
                fontSize: 18,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
