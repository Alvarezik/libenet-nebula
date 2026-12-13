import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/background/nebula_background_health.dart';
import '../../../core/config/libenet_palette.dart';
import '../../../core/diagnostics/nebula_network_inspector.dart';
import '../../../core/modules/nebula_modules.dart';
import '../../../core/privacy/nebula_app_lock.dart';
import '../../../core/privacy/nebula_privacy.dart';
import '../../../core/push/fkm_controller.dart';
import '../../../core/storage/nebula_cipher_database.dart';
import 'libenet_settings_screen.dart';
import 'nebula_studio_screen.dart';
import 'nebula_trust_center_screen.dart';

class NebulaNetworkInspectorScreen extends StatefulWidget {
  const NebulaNetworkInspectorScreen({super.key});
  @override
  State<NebulaNetworkInspectorScreen> createState() =>
      _NebulaNetworkInspectorState();
}

class _NebulaNetworkInspectorState extends State<NebulaNetworkInspectorScreen> {
  bool errorsOnly = false;
  @override
  Widget build(BuildContext context) {
    final monitor = NebulaNetworkInspector.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Network Inspector')),
      body: AnimatedBuilder(animation: monitor, builder: (ctx, _) {
        final entries = monitor.samples.where((e) =>
          !errorsOnly || e.command == 'error').toList().reversed.toList();
        return Column(children: [
          Padding(padding: const EdgeInsets.all(16), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Метаданные операций libenet_pulse',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
              const SizedBox(height: 6),
              const Text('Только локальные opcode и типы ответов, без IP, '
                  'токенов, текста переписок или содержимого пакетов. '
                  'Серверные журналы MAX не доступны.'),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Записывать операции в память'),
                subtitle: const Text('Только до конца этой сессии; не более 300 записей'),
                value: monitor.enabled,
                onChanged: (enabled) => monitor.setEnabled(enabled),
              ),
              Row(children: [
                Expanded(child: _TinyCounter('Исходящие', '${monitor.sent}')),
                const SizedBox(width: 8),
                Expanded(child: _TinyCounter('Входящие', '${monitor.received}')),
              ]),
              Row(children: [
                FilterChip(label: const Text('Ошибки'),
                  selected: errorsOnly,
                  onSelected: (v) => setState(() => errorsOnly = v)),
                const Spacer(),
                IconButton(tooltip: 'Копировать отфильтрованное',
                  onPressed: entries.isEmpty ? null : () async {
                    await Clipboard.setData(ClipboardData(
                      text: monitor.exportFiltered(errorsOnly: errorsOnly)));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Отфильтрованные метаданные скопированы')));
                  }, icon: const Icon(Icons.copy_outlined)),
                IconButton(tooltip: 'Очистить', onPressed: monitor.clear,
                    icon: const Icon(Icons.delete_outline)),
              ]),
            ],
          )),
          Expanded(child: entries.isEmpty
            ? const Center(child: Text('Записей пока нет. Включи захват и '
                'выполни действие в MAX.'))
            : ListView.builder(itemCount: entries.length, itemBuilder: (ctx, i) {
                final entry = entries[i];
                return ListTile(
                  dense: true,
                  leading: Icon(entry.outgoing
                    ? Icons.north_east : Icons.south_west,
                    color: entry.command == 'error'
                      ? Theme.of(ctx).colorScheme.error : LibeNetPalette.cyan),
                  title: Text('Opcode ${entry.opcode} · ${entry.command}'),
                  subtitle: Text(entry.time.toLocal().toString()),
                );
              })),
        ]);
      }),
    );
  }
}

class _TinyCounter extends StatelessWidget {
  const _TinyCounter(this.caption, this.value);
  final String caption;
  final String value;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
      color: Theme.of(context).colorScheme.surfaceContainer),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(caption, style: TextStyle(fontSize: 12,
          color: Theme.of(context).colorScheme.onSurfaceVariant)),
      Text(value, style: const TextStyle(fontSize: 25,
          fontWeight: FontWeight.w800, color: LibeNetPalette.cyan)),
    ]),
  );
}

class NebulaBackgroundScreen extends StatelessWidget {
  const NebulaBackgroundScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final health = NebulaBackgroundHealth.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Background Engine')),
      body: AnimatedBuilder(animation: health, builder: (ctx, _) =>
        ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
          const Card(child: ListTile(
            leading: Icon(Icons.info_outline, color: LibeNetPalette.cyan),
            title: Text('Диагностика без новых фоновых сервисов'),
            subtitle: Text('Здесь показаны события только текущего процесса. '
              'Android может останавливать фоновую работу, '
              'поэтому непрерывная доставка не гарантируется.'),
          )),
          const SizedBox(height: 12),
          Card(child: Column(children: [
            ListTile(leading: const Icon(Icons.wifi_rounded),
              title: const Text('Сессия MAX'), subtitle: Text(health.connection)),
            ListTile(leading: const Icon(Icons.history),
              title: const Text('Последний online'),
              subtitle: Text(health.lastOnline?.toLocal().toString() ??
                'В этой сессии не зафиксирован')),
            ListTile(leading: const Icon(Icons.mark_email_unread_outlined),
              title: Text('Push-события: ${health.pushCount}'),
              subtitle: Text(health.lastPush?.toLocal().toString() ?? 'Нет событий')),
            ListTile(leading: const Icon(Icons.restore_from_trash_outlined),
              title: Text('События удаления: ${health.deletionCount}'),
              subtitle: Text(health.lastDeletion?.toLocal().toString() ?? 'Нет событий')),
            ListTile(leading: const Icon(Icons.restart_alt),
              title: Text('Повторные подключения: ${health.reconnectCount}')),
          ])),
          if (Platform.isAndroid) ...[
            const SizedBox(height: 12),
            ValueListenableBuilder<bool>(
              valueListenable: FkmController.instance.enabled,
              builder: (ctx, value, _) => SwitchListTile.adaptive(
                title: const Text('FKM: фоновое соединение'),
                subtitle: const Text('Системное уведомление и ограничения батареи'),
                value: value,
                onChanged: FkmController.instance.isSupported ? (v) async {
                  final ok = await FkmController.instance.setEnabled(v);
                  if (!ok && ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                      content: Text('Нужно разрешение на уведомления')));
                  }
                } : null,
              ),
            ),
            FutureBuilder<PermissionStatus>(
              future: Permission.notification.status,
              builder: (ctx, s) => ListTile(
                leading: const Icon(Icons.notifications_outlined),
                title: const Text('Разрешение уведомлений'),
                trailing: Text(s.data?.name ?? 'Недоступно'),
              ),
            ),
            FutureBuilder<PermissionStatus>(
              future: Permission.ignoreBatteryOptimizations.status,
              builder: (ctx, s) => ListTile(
                leading: const Icon(Icons.battery_saver_outlined),
                title: const Text('Исключение из экономии заряда'),
                trailing: Text(s.data?.name ?? 'Недоступно'),
              ),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.tonalIcon(onPressed: openAppSettings,
            icon: const Icon(Icons.settings_outlined),
            label: const Text('Настройки приложения в системе')),
          OutlinedButton.icon(onPressed: health.reset,
            icon: const Icon(Icons.restart_alt),
            label: const Text('Сбросить только эти счётчики')),
          const SizedBox(height: 15),
          const Text('События, произошедшие при полностью остановленном '
              'приложении, нельзя восстановить из этого монитора.'),
        ]),
      ),
    );
  }
}

class NebulaVaultScreen extends StatelessWidget {
  const NebulaVaultScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final mobile = Platform.isAndroid || Platform.isIOS;
    final sqlcipherRequested = mobile && NebulaCipherDatabase.enabled;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Vault')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 42), children: [
        Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(sqlcipherRequested ? Icons.lock_outline : Icons.warning_amber,
                size: 36, color: sqlcipherRequested
                    ? LibeNetPalette.cyan : Theme.of(context).colorScheme.error),
            const SizedBox(height: 10),
            Text(sqlcipherRequested ? 'SQLCipher запрошен при сборке'
                : 'Основная SQLite-база не зашифрована',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text('Успех шифрования и миграции требует проверки '
                'реальной базы на устройстве. Наличие настройки в исходниках '
                'не доказывает защиту данных.'),
          ],
        ))),
        const SizedBox(height: 12),
        ValueListenableBuilder<bool>(valueListenable: NebulaAppLock.configured,
          builder: (ctx, enabled, _) => Card(child: ListTile(
            leading: const Icon(Icons.pin_outlined),
            title: const Text('Локальная блокировка PIN'),
            subtitle: Text(enabled ? 'Настроена' : 'Не настроена'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(ctx,
              MaterialPageRoute<void>(builder: (_) => const LibeNetSettingsScreen())),
          ))),
        ValueListenableBuilder<bool>(valueListenable: NebulaPrivacy.switcherShield,
          builder: (ctx, masked, _) => SwitchListTile.adaptive(
            title: const Text('Скрывать экран при сворачивании'),
            value: masked, onChanged: NebulaPrivacy.setSwitcherShield,
          )),
        if (Platform.isAndroid) ValueListenableBuilder<bool>(
          valueListenable: NebulaPrivacy.protectedScreen,
          builder: (ctx, enabled, _) => SwitchListTile.adaptive(
            title: const Text('Запретить скриншоты'),
            value: enabled,
            onChanged: NebulaPrivacy.setProtectedScreen,
          ),
        ),
        const SizedBox(height: 12),
        const ListTile(
          leading: Icon(Icons.phonelink_lock_outlined),
          title: Text('Архивные медиа'),
          subtitle: Text('Сохранены в приватном каталоге, но не '
            'зашифрованы отдельным ключом. Не экспортируй их без защиты.'),
        ),
        FilledButton.tonalIcon(
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('Полный статус защиты'),
          onPressed: () => Navigator.push(context,
            MaterialPageRoute<void>(builder: (_) => const NebulaTrustCenterScreen())),
        ),
      ]),
    );
  }
}

class NebulaModulesScreen extends StatelessWidget {
  const NebulaModulesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nebula Modules')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      const Card(child: ListTile(
        leading: Icon(Icons.widgets_outlined, color: LibeNetPalette.cyan),
        title: Text('Встроенные модули'),
        subtitle: Text('Это маршруты к функциям Nebula, не сторонние '
          'исполняемые плагины. Доступ к токенам не выдаётся другим приложениям.'),
      )),
      const SizedBox(height: 12),
      for (final tool in NebulaModules.catalog)
        Card(child: ListTile(
          title: Text(tool.title),
          subtitle: Text(tool.description),
          trailing: const Icon(Icons.chevron_right),
          onTap: tool.id == NebulaTool.modules ? null :
              () => NebulaStudioScreen.openTool(context, tool.id),
        )),
    ]),
  );
}
