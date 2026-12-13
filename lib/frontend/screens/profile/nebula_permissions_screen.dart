import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:permission_handler/permission_handler.dart';

/// Avenarius-inspired transparency: inspect current OS grants locally.
/// This screen never requests a permission on its own.
class NebulaPermissionsScreen extends StatefulWidget {
  const NebulaPermissionsScreen({super.key});

  @override
  State<NebulaPermissionsScreen> createState() => _NebulaPermissionsScreenState();
}

class _NebulaPermissionsScreenState extends State<NebulaPermissionsScreen> {
  late Future<List<({String name, String reason, String status})>> _data;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _data = _readPermissions();

  Future<List<({String name, String reason, String status})>> _readPermissions() async {
    final requested = <(String, String, Permission)>[
      ('Контакты', 'Имена из телефонной книги (по согласию)', Permission.contacts),
      ('Камера', 'Фото, видео и видеозвонки', Permission.camera),
      ('Микрофон', 'Голосовые сообщения и звонки', Permission.microphone),
      ('Геолокация', 'Отправка местоположения по вашему действию', Permission.location),
      ('Фото', 'Выбор медиафайлов для отправки', Permission.photos),
      ('Уведомления', 'Локальные сообщения о входящих', Permission.notification),
    ];
    final result = <({String name, String reason, String status})>[];
    for (final (name, reason, permission) in requested) {
      String status;
      try {
        final value = await permission.status;
        status = value.isGranted
            ? 'Разрешено'
            : value.isPermanentlyDenied
                ? 'Запрещено системой'
                : value.isLimited
                    ? 'Ограничено'
                    : 'Не разрешено';
      } catch (_) {
        status = 'Недоступно на этой платформе';
      }
      result.add((name: name, reason: reason, status: status));
    }
    return result;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Разрешения устройства')),
    body: FutureBuilder<List<({String name, String reason, String status})>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('Не удалось прочитать разрешения'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        return RefreshIndicator(
          onRefresh: () async { setState(_reload); await _data; },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
            children: [
              const Text('Это только проверка уже выданных разрешений. '
                'Nebula не обращается к камере, микрофону, геолокации или контактам '
                'ради проверки. Права изменяются в настройках системы.'),
              const SizedBox(height: 16),
              for (final item in snapshot.data!)
                Card(child: ListTile(
                  leading: const Icon(Symbols.admin_panel_settings),
                  title: Text(item.name),
                  subtitle: Text('${item.reason}\n${item.status}'),
                  isThreeLine: true,
                )),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: openAppSettings,
                icon: const Icon(Symbols.settings),
                label: const Text('Открыть системные настройки'),
              ),
            ],
          ),
        );
      },
    ),
  );
}
