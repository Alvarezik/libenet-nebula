import 'package:flutter/material.dart';
import '../../../core/config/libenet_palette.dart';

import '../../design/nebula_components.dart';
import 'nebula_design_gallery_screen.dart';
import '../../../core/modules/nebula_modules.dart';
import '../../../core/storage/token_storage.dart';
import 'nebula_deleted_archive_explorer.dart';
import 'nebula_local_search_screen.dart';
import 'nebula_permissions_screen.dart';
import 'nebula_studio_tools.dart';
import 'nebula_trust_center_screen.dart';

/// A straightforward, readable tool directory. The sections intentionally
/// replace the earlier eight brightly colored dashboard tiles.
class NebulaStudioScreen extends StatelessWidget {
  const NebulaStudioScreen({super.key});

  static const _icons = <NebulaTool, IconData>{
    NebulaTool.archivePro: Icons.history_rounded,
    NebulaTool.networkInspector: Icons.route_outlined,
    NebulaTool.backgroundEngine: Icons.notifications_none_outlined,
    NebulaTool.privacyVault: Icons.lock_outline_rounded,
    NebulaTool.nebulaUi: Icons.tune_rounded,
    NebulaTool.localSearch: Icons.search_rounded,
    NebulaTool.privacyMonitor: Icons.privacy_tip_outlined,
    NebulaTool.modules: Icons.extension_outlined,
  };

  static void openTool(BuildContext context, NebulaTool tool) async {
    Widget? screen;
    switch (tool) {
      case NebulaTool.archivePro:
        final id = await TokenStorage.getActiveAccountId();
        if (!context.mounted) return;
        if (id == null) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Сначала выбери аккаунт')));
          return;
        }
        screen = NebulaArchiveProScreen(accountId: id);
      case NebulaTool.networkInspector:
        screen = const NebulaNetworkInspectorScreen();
      case NebulaTool.backgroundEngine:
        screen = const NebulaBackgroundScreen();
      case NebulaTool.privacyVault:
        screen = const NebulaVaultScreen();
      case NebulaTool.nebulaUi:
        screen = const NebulaDesignGalleryScreen();
      case NebulaTool.localSearch:
        screen = const NebulaLocalSearchScreen();
      case NebulaTool.privacyMonitor:
        screen = const NebulaPermissionsScreen();
      case NebulaTool.modules:
        screen = const NebulaModulesScreen();
    }
    if (!context.mounted) return;
    final reduce = MediaQuery.of(context).disableAnimations;
    await Navigator.of(context).push(PageRouteBuilder<void>(
      pageBuilder: (_, __, ___) => screen!,
      transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 190),
      reverseTransitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 160),
      transitionsBuilder: (_, animation, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Инструменты Nebula')),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
          children: [
            NebulaHeroPanel(
              title: 'Только нужное.',
              subtitle: 'Локальный архив, диагностика соединения, контроль данных и оформление — в одном месте.',
              action: TextButton(
                onPressed: () => Navigator.push(context,
                  MaterialPageRoute<void>(builder: (_) => const NebulaTrustCenterScreen())),
                child: const Text('Состояние защиты'),
              ),
            ),
            const _StudioSection(
              title: 'СООБЩЕНИЯ',
              tools: [NebulaTool.archivePro, NebulaTool.localSearch],
            ),
            const _StudioSection(
              title: 'СЕТЬ И ФОН',
              tools: [NebulaTool.networkInspector, NebulaTool.backgroundEngine],
            ),
            const _StudioSection(
              title: 'КОНТРОЛЬ ДАННЫХ',
              tools: [NebulaTool.privacyVault, NebulaTool.privacyMonitor],
            ),
            const _StudioSection(
              title: 'НАСТРОЙКА',
              tools: [NebulaTool.nebulaUi, NebulaTool.modules],
            ),
            const SizedBox(height: 12),
            Text(
              'Диагностика показывает события, доступные клиенту, а не внутренние журналы серверов MAX.',
              style: theme.textTheme.bodySmall?.copyWith(
                height: 1.45, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ))),
    );
  }
}

class _StudioSection extends StatelessWidget {
  const _StudioSection({required this.title, required this.tools});

  final String title;
  final List<NebulaTool> tools;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
          child: Text(title, style: TextStyle(
            color: cs.onSurfaceVariant, fontSize: 11,
            fontWeight: FontWeight.w600, letterSpacing: 1.2,
          )),
        ),
        for (final tool in tools) ...[
          Builder(builder: (context) {
            final entry = NebulaModules.catalog.firstWhere((e) => e.id == tool);
            return NebulaFeatureCard(
              icon: NebulaStudioScreen._icons[tool] ?? Icons.tune,
              title: entry.title,
              description: entry.description,
              onTap: () => NebulaStudioScreen.openTool(context, tool),
            );
          }),
          const Divider(height: 1, thickness: 0.5),
        ],
      ]),
    );
  }
}


/// Single entry point to the existing deletion archive and local edit history.
/// Nothing here re-fetches an event that the MAX server already deleted.
class NebulaArchiveProScreen extends StatelessWidget {
  const NebulaArchiveProScreen({super.key, required this.accountId});
  final int accountId;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Archive Pro')),
    body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 42), children: [
      Card(child: Padding(padding: const EdgeInsets.all(22), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.auto_stories_outlined,
              size: 34, color: LibeNetPalette.cyan),
          const SizedBox(height: 10),
          Text('История, которая осталась на устройстве',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('Удалёнки и прошлые версии сообщений доступны только '
              'если клиент получил и сохранил их заранее. Архив локальный.'),
        ],
      ))),
      const SizedBox(height: 12),
      Card(child: Column(children: [
        ListTile(
          leading: const Icon(Icons.restore_from_trash_outlined),
          title: const Text('Удалённые сообщения и медиа'),
          subtitle: const Text('По отправителям, беседам и датам'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute<void>(
            builder: (_) => NebulaDeletedArchiveExplorer(accountId: accountId))),
        ),
        const Divider(height: 1),
        ListTile(
          leading: const Icon(Icons.edit_note_outlined),
          title: const Text('История редактирования'),
          subtitle: const Text('Поиск в сохранённых предыдущих версиях'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute<void>(
            builder: (_) => const NebulaLocalSearchScreen(initialEditsOnly: true))),
        ),
        const Divider(height: 1),
        ListTile(
          leading: const Icon(Icons.manage_search_outlined),
          title: const Text('Найти текст в архиве'),
          subtitle: const Text('Только данные активного аккаунта'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute<void>(
            builder: (_) => const NebulaLocalSearchScreen(initialDeletedOnly: true))),
        ),
      ])),
    ]),
  );
}
