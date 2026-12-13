import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/config/libenet_palette.dart';
import '../../core/privacy/nebula_app_lock.dart';

/// The Flutter-side mask is best-effort for OS switcher snapshots. It does not
/// claim to prevent OS, hardware or external screen recording.
class NebulaSwitcherMask extends StatelessWidget {
  const NebulaSwitcherMask({super.key});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFF04171B),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Symbols.orbit, size: 60, color: LibeNetPalette.cyan),
          const SizedBox(height: 18),
          Text('LibeNet Nebula', style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Colors.white, fontWeight: FontWeight.bold,
          )),
          const SizedBox(height: 8),
          const Text('Экран скрыт для приватности',
            style: TextStyle(color: Color(0xFF92BBC2))),
        ],
      ),
    ),
  );
}

class NebulaPinUnlockOverlay extends StatefulWidget {
  const NebulaPinUnlockOverlay({super.key});

  @override
  State<NebulaPinUnlockOverlay> createState() => _NebulaPinUnlockOverlayState();
}

class _NebulaPinUnlockOverlayState extends State<NebulaPinUnlockOverlay> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_busy || _controller.text.isEmpty) return;
    setState(() { _busy = true; _error = null; });
    final pin = _controller.text;
    _controller.clear();
    final accepted = await NebulaAppLock.unlock(pin);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!accepted) {
        _error = NebulaAppLock.coolingDown
            ? 'Слишком много попыток. Повторите через 30 секунд.'
            : 'Неверный PIN или недоступно защищённое хранилище';
      }
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      backgroundColor: const Color(0xFF04171B),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 350),
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Symbols.lock, size: 54, color: LibeNetPalette.cyan),
                  const SizedBox(height: 18),
                  const Text('LibeNet Nebula',
                    style: TextStyle(color: Colors.white, fontSize: 26,
                      fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('Введите локальный PIN приложения',
                    style: TextStyle(color: Color(0xFF92BBC2))),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _controller,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(12)],
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _unlock(),
                    decoration: InputDecoration(
                      labelText: 'PIN',
                      errorText: _error,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : _unlock,
                      child: Text(_busy ? 'Проверка…' : 'Разблокировать'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
