import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../widgets/connection_status.dart';

import '../../../core/config/libenet_settings.dart';
import '../../../core/privacy/privacy_guard.dart';
import '../../../core/privacy/nebula_privacy.dart';
import '../../../core/privacy/nebula_app_lock.dart';
import 'nebula_outbox_screen.dart';
import 'nebula_connection_screen.dart';
import 'nebula_trust_center_screen.dart';
import 'nebula_studio_screen.dart';
import 'nebula_permissions_screen.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;
import '../../../core/storage/draft_store.dart';
import '../../../core/config/app_phonebook_names.dart';
import '../../../core/config/app_link_preview.dart';
import '../../../core/contacts/device_contacts_service.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../main.dart';
import '../../widgets/section_header.dart';
import '../../widgets/settings_card.dart';

class LibeNetSettingsScreen extends StatelessWidget {
  const LibeNetSettingsScreen({super.key});

  /// One-touch restrictive on-device profile. It does not promise server
  /// invisibility; explicit user commands and calls still contact MAX.
  Future<void> _enableStrictPrivacy(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Строгая приватность'),
        content: const Text(
          'Скрыть текст и имена в уведомлениях, отключить телефонную книгу, '
          'предпросмотры ссылок и фоновую проверку статуса? На Android '
          'также будет заблокировано создание скриншотов. '
          'Настройки можно изменить по отдельности.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Включить'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await NebulaPrivacy.setSwitcherShield(true);
    await NebulaPrivacy.setConfirmExternalLinks(true);
    await NebulaPrivacy.setNotificationText(false);
    await NebulaPrivacy.setNotificationSender(false);
    await AppPhonebookNames.save(false);
    DeviceContactsService.clearCache();
    await AppLinkPreview.save(false);
    await LibeNetSettings.setSelfOnlineCheck(false);
    await LibeNetSettings.setTypingIndicators(false);
    if (Platform.isAndroid) await NebulaPrivacy.setProtectedScreen(true);
  }

  Future<void> _configurePin(BuildContext context, bool enable) async {
    try {
      final pin = await showDialog<String>(
        context: context,
        builder: (_) => _NebulaPinConfigDialog(enable: enable),
      );
      if (pin == null || !context.mounted) return;
      if (enable) {
        await NebulaAppLock.enable(pin);
      } else if (!await NebulaAppLock.disable(pin)) {
        throw const FormatException('Неверный PIN');
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось изменить PIN: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: ConnectionTitleBar(
        titleText: 'LibeNet Nebula',
        backgroundColor: cs.surface,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  cs.surfaceContainerHigh,
                  cs.surfaceContainer,
                ]),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: cs.primary.withValues(alpha: 0.32)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Symbols.shield_lock, color: cs.primary, size: 26),
                    const SizedBox(width: 12),
                    Expanded(child: Text('Центр приватности',
                      style: Theme.of(context).textTheme.titleLarge)),
                  ]),
                  const SizedBox(height: 10),
                  Text(
                    'Nebula не включает собственную аналитику. '
                    'Вы управляете локальными разрешениями, уведомлениями '
                    'и необязательными запросами. Серверные метаданные MAX '
                    'остаются вне контроля клиента.',
                    style: TextStyle(color: cs.onSurfaceVariant, height: 1.45),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _enableStrictPrivacy(context),
                      icon: const Icon(Symbols.security),
                      label: const Text('Включить строгую приватность'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionHeader(
              'Приватность Nebula',
              padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
              fontSize: 14,
            ),
            SettingsCard(children: [
              ListTile(
                leading: const Icon(Icons.blur_circular_rounded,
                    color: Color(0xFF00DCCE)),
                title: const Text('Nebula Studio · 8 инструментов'),
                subtitle: const Text('Архив, поиск, фон, сетевые события, '
                    'Vault и контроль приватности'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const NebulaStudioScreen())),
              ),
              ListTile(
                leading: Icon(Symbols.shield_lock, color: cs.primary),
                title: const Text('Центр доверия Nebula'),
                subtitle: const Text('Что реально защищено, какие данные видны серверам и что ещё не проверено'),
                trailing: const Icon(Symbols.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const NebulaTrustCenterScreen(),
                  ),
                ),
              ),
              ListTile(
                leading: Icon(Symbols.shield_lock, color: cs.primary),
                title: const Text('Локальная диагностика'),
                subtitle: Text(PrivacyGuard.localDiagnostics
                    ? 'Включена тестовой сборкой; может сохранять пакеты'
                    : 'Выключена: содержимое пакетов не записывается'),
              ),
              const ListTile(
                leading: Icon(Symbols.vpn_lock),
                title: Text('VPN: системная маршрутизация'),
                subtitle: Text('Nebula не проверяет, включён ли VPN, и не пытается подключиться в обход него. MAX может отклонить соединение на стороне сервера.'),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: NebulaPrivacy.relayOnlyCalls,
                builder: (context, value, _) => SettingsToggleTile(
                  icon: Symbols.vpn_lock,
                  label: 'Звонки: только TURN-реле',
                  subtitle: 'Ограничивает P2P WebRTC до TURN. Если MAX не выдаст TURN, звонок не начнётся; SFU и серверная сигнализация не скрываются.',
                  value: value,
                  onChanged: NebulaPrivacy.setRelayOnlyCalls,
                ),
              ),
              const ListTile(
                leading: Icon(Symbols.public_off),
                title: Text('Внешние трекеры'),
                subtitle: Text('Нет встроенной аналитики Nebula; сторонние мини-приложения и сервер MAX имеют собственные правила'),
              ),
              const ListTile(
                leading: Icon(Symbols.badge),
                title: Text('Документы и Госуслуги'),
                subtitle: Text('Предъявление только через официальный сервис до подтверждённой интеграции'),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: DraftStore.instance.securePersistenceAvailable,
                builder: (context, available, _) => ListTile(
                  leading: Icon(available ? Symbols.lock : Symbols.warning),
                  title: const Text('Защита черновиков'),
                  subtitle: Text(available
                      ? 'Черновики хранятся в защищённом хранилище устройства.'
                      : 'Защищённое хранилище недоступно: черновики останутся только в памяти до закрытия приложения.'),
                ),
              ),
            ]),
            const SizedBox(height: 20),
            const SectionHeader(
              'Контроль данных на устройстве',
              padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
              fontSize: 14,
            ),
            SettingsCard(children: [
              ValueListenableBuilder<bool>(
                valueListenable: NebulaPrivacy.switcherShield,
                builder: (context, value, _) => SettingsToggleTile(
                  icon: Symbols.visibility_off,
                  label: 'Скрывать экран при сворачивании',
                  subtitle: 'Маска экрана в переключателе приложений. На iOS это программная защита, не гарантия от системного снимка.',
                  value: value,
                  onChanged: NebulaPrivacy.setSwitcherShield,
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: NebulaAppLock.configured,
                builder: (context, value, _) => SettingsToggleTile(
                  icon: Symbols.password,
                  label: 'Локальный PIN для Nebula',
                  subtitle: 'Запрос PIN после запуска и возвращения из фона. PIN хранится как стойкий хеш в хранилище ОС.',
                  value: value,
                  onChanged: (enabled) => _configurePin(context, enabled),
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: NebulaPrivacy.confirmExternalLinks,
                builder: (context, value, _) => SettingsToggleTile(
                  icon: Symbols.link,
                  label: 'Подтверждать внешние ссылки',
                  subtitle: 'Показывать домен до открытия стороннего сайта. HTTP и подозрительные адреса требуют подтверждения всегда.',
                  value: value,
                  onChanged: NebulaPrivacy.setConfirmExternalLinks,
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: NebulaPrivacy.notificationText,
                builder: (context, value, _) => SettingsToggleTile(
                  icon: Symbols.chat,
                  label: 'Текст в уведомлениях',
                  subtitle: 'По умолчанию скрыт даже при разрешении на сервере MAX. Для FKM и нативных Android-уведомлений.',
                  value: value,
                  onChanged: NebulaPrivacy.setNotificationText,
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: NebulaPrivacy.notificationSender,
                builder: (context, value, _) => SettingsToggleTile(
                  icon: Symbols.person_off,
                  label: 'Имена в уведомлениях',
                  subtitle: 'По умолчанию скрыты отправители и названия чатов в Android-уведомлениях.',
                  value: value,
                  onChanged: NebulaPrivacy.setNotificationSender,
                ),
              ),
              if (Platform.isAndroid)
                ValueListenableBuilder<bool>(
                  valueListenable: NebulaPrivacy.protectedScreen,
                  builder: (context, value, _) => SettingsToggleTile(
                    icon: Symbols.visibility_off,
                    label: 'Запретить скриншоты',
                    subtitle: 'Защита экрана и миниатюры недавних приложений Android. Отключает и ваши скриншоты.',
                    value: value,
                    onChanged: (v) async {
                      final applied = await NebulaPrivacy.setProtectedScreen(v);
                      if (!applied && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Не удалось изменить защиту экрана')),
                        );
                      }
                    },
                  ),
                ),
              ValueListenableBuilder<bool>(
                valueListenable: AppPhonebookNames.current,
                builder: (context, value, _) => SettingsToggleTile(
                  icon: Symbols.contacts,
                  label: 'Локальная телефонная книга',
                  subtitle: 'По умолчанию выключена. Нужна только для отображения имён из контактов.',
                  value: value,
                  onChanged: (v) async {
                    await AppPhonebookNames.save(v);
                    if (!v) {
                      DeviceContactsService.clearCache();
                    } else {
                      final loaded = await DeviceContactsService.ensureLoadedInteractive();
                      if (!loaded && !DeviceContactsService.isLoaded) {
                        await AppPhonebookNames.save(false);
                      }
                    }
                  },
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: AppLinkPreview.current,
                builder: (context, value, _) => SettingsToggleTile(
                  icon: Symbols.link,
                  label: 'Предпросмотр ссылок',
                  subtitle: 'Загрузка превью может подключаться к сторонним сайтам. По умолчанию выключена.',
                  value: value,
                  onChanged: AppLinkPreview.save,
                ),
              ),
              ListTile(
                leading: const Icon(Symbols.admin_panel_settings),
                title: const Text('Аудит разрешений'),
                subtitle: const Text('Посмотреть доступ к камере, микрофону, контактам и местоположению без запроса новых прав'),
                trailing: const Icon(Symbols.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const NebulaPermissionsScreen()),
                ),
              ),
              const ListTile(
                leading: Icon(Symbols.security),
                title: Text('Что видно серверам MAX'),
                subtitle: Text('Сервер видит аккаунт, IP и события соединения. Эти настройки не делают вас невидимым для MAX.'),
              ),
            ]),
            const SizedBox(height: 20),
            SettingsCard(children: [
              ListTile(
                leading: const Icon(Symbols.network_check),
                title: const Text('Состояние соединения'),
                subtitle: const Text('Проверка текущей сессии, маршрута и сервера без сторонних запросов'),
                trailing: const Icon(Symbols.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const NebulaConnectionScreen()),
                ),
              ),
              ListTile(
                leading: const Icon(Symbols.outbox),
                title: const Text('Очередь исходящих'),
                subtitle: const Text('Посмотреть неотправленные сообщения и повторить отправку вручную'),
                trailing: const Icon(Symbols.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const NebulaOutboxScreen(),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 20),
            const SectionHeader(
              'Сообщения',
              padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
              fontSize: 14,
            ),
            SettingsCard(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: LibeNetSettings.viewRedacted,
                  builder: (context, value, _) => SettingsToggleTile(
                    icon: Symbols.history_edu,
                    label: 'View redacted message history',
                    subtitle: 'Показывать историю у редактированных сообщений',
                    value: value,
                    onChanged: LibeNetSettings.setViewRedacted,
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: LibeNetSettings.fullTimestamp,
                  builder: (context, value, _) => SettingsToggleTile(
                    icon: Symbols.schedule,
                    label: 'View full timestamp',
                    subtitle: 'Показывать время в секундах у сообщений',
                    value: value,
                    onChanged: LibeNetSettings.setFullTimestamp,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const SectionHeader(
              'Папки',
              padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
              fontSize: 14,
            ),
            SettingsCard(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: LibeNetSettings.hideAllChatsFolder,
                  builder: (context, value, _) => SettingsToggleTile(
                    icon: Symbols.folder_off,
                    label: 'Hide "All" folder',
                    subtitle:
                        'Скрыть папку «Все», когда есть другие папки. '
                        'Чаты сортируются только по вашим папкам',
                    value: value,
                    onChanged: LibeNetSettings.setHideAllChatsFolder,
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: LibeNetSettings.showHiddenChats,
                  builder: (context, value, _) => SettingsToggleTile(
                    icon: Symbols.visibility_lock,
                    label: 'Show hidden chats',
                    subtitle:
                        'Показывать скрытые чаты (например, от групповых '
                        'звонков), которые обычно не отображаются в списке',
                    value: value,
                    onChanged: LibeNetSettings.setShowHiddenChats,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const SectionHeader(
              'Ghost Mode',
              padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
              fontSize: 14,
            ),
            SettingsCard(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: LibeNetSettings.ghostMode,
                  builder: (context, value, _) => SettingsToggleTile(
                    icon: Symbols.visibility_off,
                    label: 'Ghost Mode',
                    subtitle: 'Отключает передачу статуса, но сервер всё равно видит соединение',
                    value: value,
                    onChanged: _setGhostMode,
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: LibeNetSettings.antiRead,
                  builder: (context, value, _) => SettingsToggleTile(
                    icon: Symbols.mark_chat_read,
                    label: 'Anti read',
                    subtitle: 'Нечиталка сообщений',
                    value: value,
                    onChanged: LibeNetSettings.setAntiRead,
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: LibeNetSettings.typingIndicators,
                  builder: (context, value, _) => SettingsToggleTile(
                    icon: Symbols.keyboard,
                    label: 'Передавать «печатает…»',
                    subtitle: 'По умолчанию выключено для чатов, комментариев и отправки файлов. Собеседник всё равно видит сами отправленные сообщения.',
                    value: value,
                    onChanged: LibeNetSettings.setTypingIndicators,
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: LibeNetSettings.selfOnlineCheck,
                  builder: (context, value, _) => SettingsToggleTile(
                    icon: Symbols.radar,
                    label: 'Self Online Check',
                    subtitle:
                        'Опциональная проверка статуса раз в 10 секунд. '
                        'По умолчанию выключена ради приватности',
                    value: value,
                    onChanged: LibeNetSettings.setSelfOnlineCheck,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setGhostMode(bool value) async {
    await LibeNetSettings.setGhostMode(value);
    api.sendPing(interactive: !value);
  }
}

/// Owns sensitive text controllers for the entire dialog route lifetime.
class _NebulaPinConfigDialog extends StatefulWidget {
  const _NebulaPinConfigDialog({required this.enable});

  final bool enable;

  @override
  State<_NebulaPinConfigDialog> createState() => _NebulaPinConfigDialogState();
}

class _NebulaPinConfigDialogState extends State<_NebulaPinConfigDialog> {
  final _first = TextEditingController();
  final _repeat = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _repeat.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _first.text;
    if (!RegExp(r'^\d{6,12}$').hasMatch(pin)) {
      setState(() => _error = 'От 6 до 12 цифр');
      return;
    }
    if (widget.enable && pin != _repeat.text) {
      setState(() => _error = 'PIN-коды не совпадают');
      return;
    }
    Navigator.pop(context, pin);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.enable ? 'Создать PIN Nebula' : 'Отключить PIN'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Локальный PIN защищает экран, но не шифрует SQLite '
            'и не заменяет пароль учётной записи MAX.'),
          const SizedBox(height: 16),
          TextField(
            controller: _first,
            obscureText: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(12)],
            decoration: InputDecoration(labelText: 'PIN', errorText: _error),
          ),
          if (widget.enable) TextField(
            controller: _repeat,
            obscureText: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(12)],
            decoration: const InputDecoration(labelText: 'Повторите PIN'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context),
        child: const Text('Отмена')),
      FilledButton(onPressed: _submit, child: const Text('Сохранить')),
    ],
  );
}
