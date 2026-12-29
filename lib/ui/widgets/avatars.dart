import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

/// وش القرد بتاع الديزاين. [talking] = بق مفتوح أحمر.
class MonkeyFace extends StatelessWidget {
  const MonkeyFace({super.key, this.size = 64, this.talking = false});

  final double size;
  final bool talking;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _MonkeyFacePainter(talking),
    );
  }
}

class _MonkeyFacePainter extends CustomPainter {
  const _MonkeyFacePainter(this.talking);

  final bool talking;

  @override
  void paint(Canvas canvas, Size size) {
    // كل المقاسات نسبة من العرض (من الودن للودن).
    final w = size.shortestSide;
    canvas.translate(size.width / 2, size.height / 2);
    final fur = Paint()..color = AppColors.monkeyFur;
    final face = Paint()..color = AppColors.monkeyFace;
    final ink = Paint()..color = AppColors.ink;
    Rect oval(double y, double width, double height) => Rect.fromCenter(
      center: Offset(0, y * w),
      width: width * w,
      height: height * w,
    );

    for (final side in const [-1, 1]) {
      final ear = Offset(side * .352 * w, -.031 * w);
      canvas.drawCircle(ear, .148 * w, fur);
      canvas.drawCircle(ear, .085 * w, face);
    }
    canvas.drawCircle(Offset.zero, .365 * w, fur);
    canvas.drawOval(oval(.057, .504, .449), face);
    for (final side in const [-1, 1]) {
      canvas.drawCircle(Offset(side * .1 * w, 0), .05 * w, ink);
    }
    if (talking) {
      final mouth = oval(.182, .168, .117);
      canvas.drawOval(mouth, ink);
      canvas.save();
      canvas.clipPath(Path()..addOval(mouth.deflate(.008 * w)));
      canvas.drawOval(oval(.21, .102, .064), Paint()..color = AppColors.coral);
      canvas.restore();
    } else {
      canvas.drawArc(
        oval(.135, .17, .11),
        .35,
        math.pi - .7,
        false,
        Paint()
          ..color = AppColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = .028 * w
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_MonkeyFacePainter old) => old.talking != talking;
}

/// القرد في دايرة كريمي بحلقة بني، وفقاعة كلام اختيارية فوق
/// الشمال (بتطلع شوية برا مقاس الويدجت).
class MonkeyBadge extends StatelessWidget {
  const MonkeyBadge({
    super.key,
    this.size = 142,
    this.talking = false,
    this.bubbleText,
  });

  final double size;
  final bool talking;
  final String? bubbleText;

  @override
  Widget build(BuildContext context) {
    final bubble = bubbleText;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.cream,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.brown,
                width: math.max(2, size * .02),
              ),
            ),
            child: MonkeyFace(size: size * .785, talking: talking),
          ),
          if (bubble != null)
            Positioned(
              left: -size * .145,
              top: -size * .085,
              child: Container(
                constraints: BoxConstraints(maxWidth: size),
                padding: EdgeInsets.symmetric(
                  horizontal: size * .085,
                  vertical: size * .055,
                ),
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  borderRadius: BorderRadius.circular(size * .11)
                      .copyWith(bottomLeft: Radius.circular(size * .03)),
                ),
                child: Text(
                  bubble,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: AppColors.yellow,
                    fontSize: size * .105,
                    fontWeight: FontWeight.w900,
                    height: 1.6,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// دايرة ملوّنة بأول حرف من الاسم.
class LetterAvatar extends StatelessWidget {
  const LetterAvatar({
    super.key,
    required this.name,
    required this.colorIndex,
    this.size = 44,
  });

  final String name;
  final int colorIndex;
  final double size;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.player(colorIndex),
          shape: BoxShape.circle,
        ),
        child: Text(
          trimmed.isEmpty ? '؟' : trimmed.characters.first,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: AppColors.ink,
            fontSize: size * .46,
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

/// وصف الأرباع لقارئ الشاشة.
String _quartersLabel(int quarters) => quarters >= 4
    ? 'قرد كامل'
    : quarters <= 0
    ? 'من غير أرباع'
    : '${arNum(quarters)} من ${arNum(4)} أرباع';

/// أربع شرط: المرجاني ربع اتلبس، والباقي فاضي.
class QuarterDashes extends StatelessWidget {
  const QuarterDashes({super.key, required this.quarters, this.dashWidth = 12});

  final int quarters;
  final double dashWidth;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _quartersLabel(quarters),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: dashWidth * .25,
        children: [
          for (var i = 0; i < 4; i++)
            Container(
              width: dashWidth,
              height: dashWidth * .45,
              decoration: BoxDecoration(
                color: i < quarters ? AppColors.coral : AppColors.outline,
                borderRadius: BorderRadius.circular(dashWidth),
              ),
            ),
        ],
      ),
    );
  }
}

/// كارت لاعب في شريط اللاعبين.
class PlayerTile extends StatelessWidget {
  const PlayerTile({
    super.key,
    required this.name,
    required this.quarters,
    required this.colorIndex,
    required this.isCurrent,
    required this.isFullMonkey,
    this.speaking = false,
    this.left = false,
  });

  final String name;
  final int quarters;
  final int colorIndex;
  final bool isCurrent;
  final bool isFullMonkey;

  /// بيتكلم في المايك دلوقتي.
  final bool speaking;

  /// خرج من الغرفة.
  final bool left;

  static const _avatarSize = 46.0;

  /// أقل من كده الاسم الباهت تباينه على الأصفر بيقل عن 4.5.
  static const fadedNameOpacity = .7;

  @override
  Widget build(BuildContext context) {
    final faded = isFullMonkey || left;
    final badge = speaking
        ? (Icons.mic, AppColors.green)
        : left
        ? (Icons.logout, AppColors.ink)
        : null;
    final avatar = isFullMonkey
        ? Container(
            width: _avatarSize,
            height: _avatarSize,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.creamLight,
              shape: BoxShape.circle,
            ),
            child: const MonkeyFace(size: _avatarSize * .94),
          )
        : LetterAvatar(name: name, colorIndex: colorIndex, size: _avatarSize);

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: [
        name,
        if (isCurrent) 'الدور عليه',
        _quartersLabel(isFullMonkey ? 4 : quarters),
        if (speaking) 'بيتكلم',
        if (left) 'خرج',
      ].join('، '),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: isCurrent ? AppColors.cream : null,
          borderRadius: BorderRadius.circular(AppDims.cardRadius),
          border: Border.all(
            color: isCurrent
                ? AppColors.creamLight
                : AppColors.cream.withValues(alpha: faded ? .55 : 1),
            width: AppDims.borderWidth,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Opacity(opacity: faded ? .6 : 1, child: avatar),
                if (speaking)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.green, width: 3),
                      ),
                    ),
                  ),
                if (badge != null)
                  Positioned(
                    bottom: -3,
                    left: -5,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: badge.$2,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(badge.$1, size: 13, color: AppColors.cream),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Opacity(
              opacity: faded ? fadedNameOpacity : 1,
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Opacity(
              opacity: faded ? .6 : 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: QuarterDashes(quarters: isFullMonkey ? 4 : quarters),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// شريط اللاعبين: لحد 4 بيقسموا العرض، وأكتر من كده بيتسحب
/// بالجنب وبيروح لوحده للاعب اللي عليه الدور.
class PlayersStrip extends StatefulWidget {
  const PlayersStrip({
    super.key,
    required this.tiles,
    this.currentIndex,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppDims.screenPadding,
    ),
  });

  final List<PlayerTile> tiles;

  /// null = أول كارت isCurrent.
  final int? currentIndex;

  /// هوامش الجنبين (جوه السحب، فالكروت بتعدي لحد حافة الشاشة).
  final EdgeInsets padding;

  @override
  State<PlayersStrip> createState() => _PlayersStripState();
}

class _PlayersStripState extends State<PlayersStrip> {
  static const _tileWidth = 84.0;
  static const _gap = 8.0;

  final _scroll = ScrollController();
  int _shownIndex = -1;

  int get _current =>
      widget.currentIndex ?? widget.tiles.indexWhere((t) => t.isCurrent);

  @override
  void initState() {
    super.initState();
    _showCurrent(animate: false);
  }

  @override
  void didUpdateWidget(PlayersStrip old) {
    super.didUpdateWidget(old);
    _showCurrent(animate: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// بيتحرك بس لما الدور يتغير، فمش بيخطف السحب من إيد اللاعب.
  void _showCurrent({required bool animate}) {
    final index = _current;
    if (index < 0 || index == _shownIndex) return;
    _shownIndex = index;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final position = _scroll.position;
      final center =
          widget.padding.right + index * (_tileWidth + _gap) + _tileWidth / 2;
      final target = (center - position.viewportDimension / 2).clamp(
        0.0,
        position.maxScrollExtent,
      );
      if (animate && !MediaQuery.disableAnimationsOf(context)) {
        _scroll.animateTo(
          target,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      } else {
        _scroll.jumpTo(target);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tiles = widget.tiles;
    if (tiles.length <= 4) {
      return Padding(
        padding: widget.padding,
        child: Row(
          spacing: _gap,
          children: [for (final tile in tiles) Expanded(child: tile)],
        ),
      );
    }
    return SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      padding: widget.padding,
      child: Row(
        spacing: _gap,
        children: [
          for (final tile in tiles) SizedBox(width: _tileWidth, child: tile),
        ],
      ),
    );
  }
}
