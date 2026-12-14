import 'package:flutter/material.dart';

import '../../../core/config/nebula_theme_config.dart';
import '../../../core/storage/nebula_chat_theme_store.dart';
import '../../widgets/custom_notification.dart';

/// Theme selection is never sent to MAX. Each account/chat has independent
/// local state; normal/guest accounts without an ID cannot persist a choice.
class NebulaChatThemePicker extends StatefulWidget {
  const NebulaChatThemePicker({
    super.key,
    required this.accountId,
    required this.chatId,
  });

  final int accountId;
  final int chatId;

  @override
  State<NebulaChatThemePicker> createState() => _NebulaChatThemePickerState();
}

class _NebulaChatThemePickerState extends State<NebulaChatThemePicker> {
  NebulaThemeProfile? _selected;
  Map<String, NebulaThemeProfile> _named = {};
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await NebulaChatThemeStore.instance.load();
    final saved = await NebulaThemeConfig.savedThemes();
    if (!mounted) return;
    setState(() {
      _selected = NebulaChatThemeStore.instance.get(
        widget.accountId, widget.chatId);
      _named = saved;
      _busy = false;
    });
  }

  Future<void> _apply(NebulaThemeProfile? profile) async {
    if (_busy || widget.accountId <= 0) return;
    setState(() => _busy = true);
    final store = NebulaChatThemeStore.instance;
    if (profile == null) {
      await store.clear(widget.accountId, widget.chatId);
    } else {
      await store.set(widget.accountId, widget.chatId, profile);
    }
    if (!mounted) return;
    if (!store.securePersistenceAvailable.value) {
      showCustomNotification(
        context,
        'Защищённое хранилище недоступно. Настройка останется только в памяти.',
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Тема этого чата')),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 42), children: [
              Card(child: ListTile(
                leading: const Icon(Icons.auto_awesome_outlined),
                title: const Text('Как во всём приложении'),
                subtitle: const Text('Следовать общей теме Nebula Theme Studio'),
                trailing: _selected == null ? const Icon(Icons.check_circle) : null,
                onTap: () => _apply(null),
              )),
              const SizedBox(height: 16),
              Text('Готовые темы', style: t.textTheme.titleMedium),
              const SizedBox(height: 10),
              LayoutBuilder(builder: (context, constraints) {
                final columns = constraints.maxWidth >= 700 ? 3 : 2;
                final presets = NebulaThemePreset.values
                    .where((p) => p != NebulaThemePreset.custom).toList();
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: presets.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    childAspectRatio: 1.65,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemBuilder: (context, index) {
                    final profile = NebulaThemeProfile.fromPreset(presets[index]);
                    return _ThemeChoice(
                      label: presets[index].label,
                      profile: profile,
                      selected: _selected?.exportJson() == profile.exportJson(),
                      onTap: () => _apply(profile),
                    );
                  },
                );
              }),
              if (_named.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Мои темы', style: t.textTheme.titleMedium),
                const SizedBox(height: 10),
                for (final entry in _named.entries)
                  Card(child: ListTile(
                    leading: CircleAvatar(backgroundColor: entry.value.accent),
                    title: Text(entry.key),
                    subtitle: const Text('Локальная копия настроек темы'),
                    onTap: () => _apply(entry.value),
                  )),
              ],
              const SizedBox(height: 14),
              const Text('Видит только владелец устройства. Собеседнику тема не передаётся.'),
            ]),
    );
  }
}

class _ThemeChoice extends StatelessWidget {
  const _ThemeChoice({
    required this.label,
    required this.profile,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final NebulaThemeProfile profile;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    return Material(
      color: p.canvas,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? p.accent : p.border,
              width: selected ? 2.5 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(children: [
                Container(width: 22, height: 22,
                  decoration: BoxDecoration(color: p.accent,
                    borderRadius: BorderRadius.circular(8))),
                const SizedBox(width: 6),
                if (selected) Icon(Icons.check_circle, size: 16, color: p.accent),
              ]),
              Align(alignment: Alignment.centerRight,
                child: Container(width: 76, height: 18,
                  decoration: BoxDecoration(color: p.outgoing,
                    borderRadius: BorderRadius.circular(p.bubbleRadius)),
                  child: Center(child: Container(width: 36, height: 3,
                    color: p.outgoingText.withValues(alpha: .7))))),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: p.foreground,
                  fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
