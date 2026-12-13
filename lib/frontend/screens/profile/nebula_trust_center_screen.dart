import 'dart:io';

import 'package:flutter/material.dart';
import 'package:libenet_nebula/core/privacy/nebula_privacy.dart';
import 'package:libenet_nebula/core/storage/nebula_cipher_database.dart';

/// Human-readable, locally computed disclosure of privacy controls.
/// No device identifiers, secrets, or telemetry are sent from this screen.
class NebulaTrustCenterScreen extends StatelessWidget {
  const NebulaTrustCenterScreen({super.key});

  static const _cyan = Color(0xFF3CEADD);

  @override
  Widget build(BuildContext context) {
    final isMobile = Platform.isAndroid || Platform.isIOS;
    final encryptedConfigured = isMobile && NebulaCipherDatabase.enabled;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Центр доверия Nebula')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                colors: [Color(0xFF063139), Color(0xFF08151F)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.shield_outlined, size: 38, color: _cyan),
                const SizedBox(height: 12),
                const Text('ПРИВАТНОСТЬ ПОД КОНТРОЛЕМ',
                    style: TextStyle(color: _cyan, letterSpacing: 1.4,
                        fontSize: 11, fontWeight: FontWeight.w700)),
                const SizedBox(height: 7),
                const Text('Только проверяемые утверждения',
                    style: TextStyle(color: Colors.white, fontSize: 21,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text('Настройки этой страницы работают локально. Сервер MAX '
                    'по-прежнему видит ваше соединение и аккаунт.',
                    style: textTheme.bodyMedium?.copyWith(color: const Color(0xFFB7CDD1))),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text('Защита на устройстве', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          _StatusTile(
            icon: Icons.storage_outlined,
            title: 'Шифрование основной базы',
            detail: encryptedConfigured
                ? 'SQLCipher включён параметром сборки; проверка на устройстве обязательна.'
                : 'SQLCipher не включён в этой сборке. SQLite не зашифрована.',
            enabled: encryptedConfigured,
          ),
          ValueListenableBuilder<bool>(
            valueListenable: NebulaPrivacy.notificationText,
            builder: (_, visible, __) => _StatusTile(
              icon: Icons.notifications_none,
              title: 'Текст уведомлений',
              detail: visible ? 'Может отображаться на экране' : 'Скрыт по настройке',
              enabled: !visible,
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: NebulaPrivacy.switcherShield,
            builder: (_, masked, __) => _StatusTile(
              icon: Icons.visibility_off_outlined,
              title: 'Маска при сворачивании',
              detail: masked ? 'Включена' : 'Выключена',
              enabled: masked,
            ),
          ),
          const SizedBox(height: 20),
          Text('Сеть и звонки', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          const _StatusTile(
            icon: Icons.vpn_lock_outlined,
            title: 'Маршрутизация VPN',
            detail: 'Nebula использует системную маршрутизацию, без обхода VPN. '
                'Проверить реальный IP можно только сетевым тестом.',
            enabled: true,
          ),
          ValueListenableBuilder<bool>(
            valueListenable: NebulaPrivacy.relayOnlyCalls,
            builder: (_, relayOnly, __) => _StatusTile(
              icon: Icons.call_outlined,
              title: 'Режим WebRTC',
              detail: relayOnly
                  ? 'P2P: только TURN-реле. Без TURN звонок может не состояться.'
                  : 'Обычный режим ICE; возможны прямые P2P-кандидаты.',
              enabled: relayOnly,
            ),
          ),
          const SizedBox(height: 20),
          Text('Ограничения стороннего клиента', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          const _StatusTile(
            icon: Icons.public_outlined,
            title: 'Сервер MAX',
            detail: 'Может видеть выходной IP, сессию, идентификаторы и '
                'метаданные сообщений. Без собственных серверов это не устранить.',
            enabled: false,
          ),
          const _StatusTile(
            icon: Icons.badge_outlined,
            title: 'Госуслуги и Цифровой ID',
            detail: 'Для юридически значимых документов используйте '
                'официальный сервис. Неавторизованные QR не создаются.',
            enabled: false,
          ),
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({
    required this.icon,
    required this.title,
    required this.detail,
    required this.enabled,
  });

  final IconData icon;
  final String title;
  final String detail;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Card(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: enabled ? const Color(0xFF28CFC6) :
                  Theme.of(context).colorScheme.onSurfaceVariant),
              const SizedBox(width: 12),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(detail, style: Theme.of(context).textTheme.bodySmall),
                ],
              )),
              Icon(enabled ? Icons.check_circle_outline : Icons.info_outline,
                  size: 18,
                  color: enabled ? const Color(0xFF28CFC6) :
                      Theme.of(context).colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      );
}
