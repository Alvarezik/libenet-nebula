import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../digital_id/digital_id_web_screen.dart';

/// Deliberately separate from a government-issued ID viewer.
/// A third-party client cannot claim verified identity without an approved API.
class DigitalIdEntryScreen extends StatelessWidget {
  const DigitalIdEntryScreen({super.key});

  Future<void> _openOfficialService(BuildContext context) async {
    final ok = await launchUrl(
      Uri.parse('https://max.ru/'),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось открыть официальный MAX')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Документы и Цифровой ID')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            const SizedBox(height: 24),
            Icon(Symbols.verified_user, size: 68, color: cs.primary),
            const SizedBox(height: 22),
            Text('Документы — только через проверенный сервис',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 14),
            Text('Nebula не выдаёт самостоятельно паспорт, QR для подтверждения возраста или статуса. Для официального предъявления используйте MAX или Госуслуги. Поддержка в стороннем клиенте требует отдельного разрешения.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.45)),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: () => _openOfficialService(context),
              icon: const Icon(Symbols.open_in_new),
              label: const Text('Открыть официальный MAX'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Symbols.language),
              label: const Text('Экспериментальный веб-просмотр'),
              onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const DigitalIdWebScreen())),
            ),
            const SizedBox(height: 12),
            Text('Веб-просмотр может не работать. Он не подтверждает подлинность документов или QR. Не вводите данные на незнакомых доменах.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
