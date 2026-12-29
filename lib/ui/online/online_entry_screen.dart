import 'package:material_ui/material_ui.dart';

import '../../online/room_logic.dart';
import '../../online/room_service.dart';
import '../app_theme.dart';
import '../widgets/common.dart';
import 'room_screen.dart';

/// دخول الأونلاين: إنشاء غرفة خاصة أو انضمام بكود دعوة.
class OnlineEntryScreen extends StatefulWidget {
  const OnlineEntryScreen({
    super.key,
    required this.settings,
    required this.firebaseReady,
  });

  final GameSettings settings;
  final bool firebaseReady;

  @override
  State<OnlineEntryScreen> createState() => _OnlineEntryScreenState();
}

class _OnlineEntryScreenState extends State<OnlineEntryScreen> {
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  RoomService? _service;
  bool _busy = false;
  int? _turnSeconds;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  String get _name {
    final name = _nameController.text.trim();
    return name.isEmpty ? 'لاعب' : name;
  }

  Future<void> _run(
    Future<RoomData> Function(RoomService service) action,
  ) async {
    if (!widget.firebaseReady) {
      setState(
        () => _error =
            'الأونلاين مش متاح دلوقتي (Firebase ما اتهيأش). '
            'اتأكد من النت وحاول تاني، والمود المحلي شغال عادي.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _service ??= RoomService();
      final room = await action(_service!);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RoomScreen(
            service: _service!,
            code: room.code,
            myName: _name,
            settings: widget.settings,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is RoomException ? e.message : 'حصلت مشكلة: $e',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(
      color: AppColors.ink,
      fontSize: 16,
      fontWeight: FontWeight.w800,
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: ScreenHeader(
                title: 'العب أونلاين',
                onBack: () => Navigator.of(context).maybePop(),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'غرف خاصة بكود دعوة: اعمل غرفة وابعت الكود لصحابك، '
                      'أو ادخل بكود وصلك. البوتات تقدر تكمل العدد.',
                      style: TextStyle(color: AppColors.inkSoft, fontSize: 15),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'اسمك في اللعبة',
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('وقت الدور في الغرفة', style: label),
                    const SizedBox(height: 8),
                    Row(
                      spacing: 6,
                      children: [
                        for (final seconds in turnSecondOptions)
                          Expanded(
                            child: ChoicePill(
                              label: seconds == 60
                                  ? 'دقيقة'
                                  : '${arNum(seconds)}ث',
                              selected:
                                  (_turnSeconds ??
                                      widget.settings.turnSeconds) ==
                                  seconds,
                              onTap: () {
                                FeedbackFx(widget.settings).button();
                                setState(() => _turnSeconds = seconds);
                                widget.settings.setTurnSeconds(seconds);
                              },
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ChunkyButton(
                      label: 'اعمل غرفة جديدة',
                      icon: Icons.add_rounded,
                      onPressed: _busy
                          ? null
                          : () => _run(
                              (s) => s.createRoom(
                                name: _name,
                                turnSeconds:
                                    _turnSeconds ?? widget.settings.turnSeconds,
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),
                    const Row(
                      spacing: 12,
                      children: [
                        Expanded(child: Divider(color: AppColors.outline)),
                        Text('أو', style: label),
                        Expanded(child: Divider(color: AppColors.outline)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _joinCard(),
                    if (_busy) ...[
                      const SizedBox(height: 16),
                      const Center(child: CircularProgressIndicator()),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      CreamCard(
                        child: Row(
                          spacing: 10,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.coralDark,
                            ),
                            Expanded(
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: AppColors.coralDark,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// كارت غامق للدخول بكود، زي كارت الكود في اللوبي.
  Widget _joinCard() {
    final code = displayStyle(30).copyWith(letterSpacing: 6);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'كود الغرفة',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.cream,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            label: 'كود الغرفة',
            child: TextField(
              controller: _codeController,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              enableSuggestions: false,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: code,
              decoration: InputDecoration(
                fillColor: AppColors.creamLight,
                hintText: 'مثال: K7QX2M',
                hintTextDirection: TextDirection.rtl,
                hintStyle: const TextStyle(
                  fontFamily: AppFonts.body,
                  fontSize: 16,
                  color: AppColors.inkSoft,
                  letterSpacing: 0,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _run(
                    (s) => s.joinRoom(code: _codeController.text, name: _name),
                  ),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.yellow,
              foregroundColor: AppColors.ink,
              disabledBackgroundColor: AppColors.inkSoft,
              disabledForegroundColor: AppColors.cream,
              minimumSize: const Size(0, 52),
            ),
            icon: const Icon(Icons.login_rounded),
            label: const Text('ادخل الغرفة'),
          ),
        ],
      ),
    );
  }
}
