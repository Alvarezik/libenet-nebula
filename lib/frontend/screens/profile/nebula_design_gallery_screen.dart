import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/nebula_components.dart';
import '../../design/nebula_design_tokens.dart';
import 'libenet_settings_screen.dart';
import 'nebula_theme_studio_screen.dart';

/// Design specimens are real Flutter widgets bound to the active theme, not
/// screenshots, stock illustrations, fake feature statistics, or remote assets.
class NebulaDesignGalleryScreen extends StatelessWidget {
  const NebulaDesignGalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = NebulaDesignTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Визуальный язык')),
      body: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 650),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
          children: [
            NebulaHeroPanel(
              title: 'Содержание важнее эффектов.',
              subtitle: 'Один спокойный фон, один цвет действия, понятные отступы. Стекло — дополнительный материал, не оформление каждой кнопки.',
              action: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => Navigator.push(context,
                    MaterialPageRoute<void>(
                      builder: (_) => const NebulaThemeStudioScreen())),
                  child: const Text('Редактировать оформление'),
                ),
              ),
            ),
            _SectionLabel('ТИПОГРАФИКА'),
            const SizedBox(height: 14),
            Text('Там, где важно.', style: textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w600, color: t.foreground)),
            const SizedBox(height: 6),
            Text('Короткие заголовки, спокойный второй план, никаких декоративных капслоков в переписке.',
              style: textTheme.bodyMedium?.copyWith(
                height: 1.45, color: t.muted)),
            const SizedBox(height: 28),
            _SectionLabel('ПЕРЕПИСКА · ПРИМЕР'),
            const SizedBox(height: 14),
            NebulaPanel(
              padding: const EdgeInsets.all(18),
              child: Column(children: [
                Row(children: [
                  CircleAvatar(radius: 18,
                    backgroundColor: t.panelElevated,
                    child: Text('И', style: TextStyle(color: t.foreground))),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Ирина', style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600,
                    color: t.foreground))),
                  Icon(Icons.more_horiz, size: 21, color: t.muted),
                ]),
                const SizedBox(height: 14),
                Divider(height: 1, color: t.border),
                const SizedBox(height: 22),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _ExampleBubble(text: 'Встретимся в 18:30?',
                    color: t.incoming, foreground: t.incomingText,
                    radius: t.bubbleRadius),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: _ExampleBubble(text: 'Да, буду вовремя.',
                    color: t.outgoing, foreground: t.outgoingText,
                    radius: t.bubbleRadius),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: t.composer,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: t.border),
                  ),
                  child: Row(children: [
                    Expanded(child: Text('Сообщение', style: TextStyle(color: t.muted))),
                    Icon(Icons.send_outlined, size: 20, color: t.accent),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 28),
            _SectionLabel('ЦВЕТА ТЕМЫ'),
            const SizedBox(height: 12),
            Row(children: [
              _Swatch(name: 'Фон', color: t.background),
              _Swatch(name: 'Поверхность', color: t.panel),
              _Swatch(name: 'Текст', color: t.foreground),
              _Swatch(name: 'Акцент', color: t.accent),
            ]),
            const SizedBox(height: 20),
            NebulaFeatureCard(
              icon: Icons.tune,
              title: 'Настройки интерфейса',
              description: 'Внешний вид, плотность, анимация и поведение.',
              onTap: () => Navigator.push(context,
                MaterialPageRoute<void>(builder: (_) => const LibeNetSettingsScreen())),
            ),
            const Divider(height: 1),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () async {
                final colors = [t.background, t.panel, t.foreground, t.accent]
                  .map((c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}')
                  .join(' ');
                await Clipboard.setData(ClipboardData(text: colors));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Палитра скопирована')));
                }
              },
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Скопировать цвета'),
            ),
          ],
        ),
      )),
    );
  }
}

class _ExampleBubble extends StatelessWidget {
  const _ExampleBubble({required this.text, required this.color,
    required this.foreground, required this.radius});
  final String text;
  final Color color;
  final Color foreground;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    constraints: const BoxConstraints(maxWidth: 265),
    decoration: BoxDecoration(
      color: color, borderRadius: BorderRadius.circular(radius),
    ),
    child: Text(text, style: TextStyle(fontSize: 14, height: 1.36,
      color: foreground)),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(text, style: TextStyle(
    color: NebulaDesignTokens.of(context).muted,
    fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w600,
  ));
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.name, required this.color});
  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(height: 38,
          decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(7),
            border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
          )),
        const SizedBox(height: 7),
        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall),
      ]),
    ),
  );
}
