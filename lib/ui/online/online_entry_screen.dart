import 'package:material_ui/material_ui.dart';

import '../../online/room_logic.dart';
import '../../online/room_service.dart';
import '../app_theme.dart';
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
    return Scaffold(
      appBar: AppBar(title: const Text('العب أونلاين')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'غرف خاصة بكود دعوة: اعمل غرفة وابعت الكود لصحابك، '
                'أو ادخل بكود وصلك. البوتات تقدر تكمل العدد.',
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 20),
              const Text(
                'وقت الدور في الغرفة',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
                      selected:
                          (_turnSeconds ?? widget.settings.turnSeconds) ==
                          seconds,
                      onSelected: (_) {
                        FeedbackFx(widget.settings).button();
                        setState(() => _turnSeconds = seconds);
                        widget.settings.setTurnSeconds(seconds);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'اسمك في اللعبة',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(
                        (s) => s.createRoom(
                          name: _name,
                          turnSeconds:
                              _turnSeconds ?? widget.settings.turnSeconds,
                        ),
                      ),
                icon: const Icon(Icons.add_circle),
                label: const Text('اعمل غرفة جديدة'),
              ),
              const SizedBox(height: 28),
              const Divider(),
              const SizedBox(height: 12),
              TextField(
                controller: _codeController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'كود الغرفة',
                  hintText: 'مثال: K7QX2M',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(
                        (s) =>
                            s.joinRoom(code: _codeController.text, name: _name),
                      ),
                icon: const Icon(Icons.login),
                label: const Text('ادخل الغرفة'),
              ),
              if (_busy) ...[
                const SizedBox(height: 20),
                const Center(child: CircularProgressIndicator()),
              ],
              if (_error != null) ...[
                const SizedBox(height: 20),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
