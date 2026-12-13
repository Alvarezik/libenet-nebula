import 'package:flutter/foundation.dart';

/// Stable navigation registry, not a runtime plugin loader. In particular,
/// untrusted modules never gain access to MAX tokens, contacts, or sockets.
/// Each tool uses the existing native/Flutter feature implementation.
enum NebulaTool {
  archivePro,
  networkInspector,
  backgroundEngine,
  privacyVault,
  nebulaUi,
  localSearch,
  privacyMonitor,
  modules,
}

@immutable
class NebulaToolInfo {
  const NebulaToolInfo(this.id, this.title, this.description, this.shortLabel);
  final NebulaTool id;
  final String title;
  final String description;
  final String shortLabel;
}

abstract final class NebulaModules {
  static const List<NebulaToolInfo> catalog = [
    NebulaToolInfo(NebulaTool.archivePro, 'Archive Pro',
        'Удалённые сообщения, локальные медиа и история редактирования.', 'ARCHIVE'),
    NebulaToolInfo(NebulaTool.networkInspector, 'Network Inspector',
        'Наблюдаемые операции MAX без payload, токенов и адресов пользователей.', 'NETWORK'),
    NebulaToolInfo(NebulaTool.backgroundEngine, 'Background Engine',
        'Состояние FKM, разрешения уведомлений и ограничения Android.', 'BACKGROUND'),
    NebulaToolInfo(NebulaTool.privacyVault, 'Privacy Vault',
        'Локальная блокировка и честный статус шифрования базы.', 'VAULT'),
    NebulaToolInfo(NebulaTool.nebulaUi, 'Nebula UI 2.0',
        'Единый космический интерфейс с доступностью и Reduce Motion.', 'INTERFACE'),
    NebulaToolInfo(NebulaTool.localSearch, 'Локальный поиск',
        'Поиск по уже загруженной переписке без запросов к MAX.', 'SEARCH'),
    NebulaToolInfo(NebulaTool.privacyMonitor, 'Privacy Monitor',
        'Разрешения устройства и активные параметры приватности.', 'PRIVACY'),
    NebulaToolInfo(NebulaTool.modules, 'Nebula Modules',
        'Один каталог встроенных функций без выполнения внешнего кода.', 'MODULES'),
  ];

  static NebulaToolInfo info(NebulaTool id) =>
      catalog.firstWhere((entry) => entry.id == id);
}
