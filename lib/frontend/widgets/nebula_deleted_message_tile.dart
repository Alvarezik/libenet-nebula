import 'dart:io';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:open_filex/open_filex.dart';

import '../../backend/modules/messages.dart';
import '../../core/config/libenet_palette.dart';
import '../../core/privacy/nebula_deleted_archive.dart';
import '../../core/privacy/nebula_deleted_media_vault.dart';
import '../../core/storage/token_storage.dart';
import '../../core/storage/account_data_scope.dart';

/// A local-only deleted-message renderer. NEVER builds normal attachment
/// widgets here: those may resolve remote URLs and refetch deleted media.
class NebulaDeletedMessageTile extends StatelessWidget {
  const NebulaDeletedMessageTile({
    super.key,
    required this.message,
    required this.isMe,
    required this.chatType,
    this.senderName,
  });

  final CachedMessage message;
  final bool isMe;
  final String chatType;
  final String? senderName;

  static String deletedDate(int? millis) {
    if (millis == null || millis <= 0) return 'Дата удаления неизвестна';
    final time = DateTime.fromMillisecondsSinceEpoch(millis).toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(time.day)}.${two(time.month)}.${time.year} '
        '${two(time.hour)}:${two(time.minute)}';
  }

  Future<void> _showSavedCopy(BuildContext context) async {
    // Protect against an old message tile surviving a multi-account switch.
    if (await TokenStorage.getActiveAccountId() != message.accountId) return;
    if (!context.mounted) return;
    final cs = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheet).height * 0.8,
          ),
          child: ValueListenableBuilder<int?>(
            valueListenable: AccountDataScope.activeAccount,
            builder: (context, active, child) =>
                active == message.accountId ? child! :
                  const Center(child: Text('Аккаунт изменился')),
            child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 26),
            children: [
              Row(children: [
                const Icon(Symbols.delete_history, color: LibeNetPalette.cyan),
                const SizedBox(width: 10),
                Expanded(child: Text('Локальная копия удалённого',
                  style: Theme.of(sheet).textTheme.titleLarge)),
              ]),
              const SizedBox(height: 7),
              Text(deletedDate(message.deletedAt),
                style: TextStyle(color: cs.onSurfaceVariant)),
              const SizedBox(height: 14),
              SelectableText(message.text?.isNotEmpty == true
                ? message.text! : 'Текст не был сохранён.',
                style: Theme.of(sheet).textTheme.bodyLarge),
              if (message.archivedMedia.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Сохранённые вложения',
                  style: Theme.of(sheet).textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final name in message.archivedMedia.take(16))
                  NebulaArchivedMediaItem(accountId: message.accountId, name: name),
              ],
              if (message.archivedMedia.isEmpty && message.attachments?.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text('Вложение не найдено в локальном архиве. '
                    'После удаления файл не загружается повторно.',
                    style: TextStyle(color: cs.onSurfaceVariant)),
                ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        NebulaDeletedArchive.showInline,
        NebulaDeletedArchive.inlineStyle,
        NebulaDeletedArchive.inlineOpacity,
        NebulaDeletedArchive.showBadge,
        NebulaDeletedArchive.showDeletedTime,
        AccountDataScope.activeAccount,
      ]),
      builder: (context, _) {
        if (AccountDataScope.activeId != message.accountId ||
            !NebulaDeletedArchive.showInline.value) {
          return const SizedBox.shrink();
        }
        final cs = Theme.of(context).colorScheme;
        final style = NebulaDeletedArchive.inlineStyle.value;
        final alpha = NebulaDeletedArchive.inlineOpacity.value / 100.0;
        final compact = style == NebulaDeletedInlineStyle.compact;
        final muted = style == NebulaDeletedInlineStyle.muted;
        final tint = muted ? cs.onSurfaceVariant : LibeNetPalette.cyan;
        final line = tint.withValues(alpha: alpha * 0.48);
        final surface = (muted ? cs.surfaceContainerLow : cs.surfaceContainerHigh)
            .withValues(alpha: alpha * (muted ? 0.75 : 0.88));
        final label = message.text?.trim().isNotEmpty == true
            ? message.text!.trim()
            : 'Содержимое не сохранилось';
        final shownSender = senderName?.trim().isNotEmpty == true
            ? senderName! : 'Участник ${message.senderId}';
        final showName = chatType == 'CHAT' && !isMe;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Align(
            alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
            child: Semantics(
              label: 'Локальная копия удалённого сообщения',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _showSavedCopy(context),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 190),
                    curve: Curves.easeOutCubic,
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * 0.77),
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 11 : 14,
                      vertical: compact ? 8 : 12,
                    ),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: line, width: 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (NebulaDeletedArchive.showBadge.value || compact)
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Symbols.delete_history, size: 15, color: tint),
                            const SizedBox(width: 6),
                            Flexible(child: Text(
                              compact
                                ? (NebulaDeletedArchive.showBadge.value
                                    ? 'Удалено · открыть копию'
                                    : 'Открыть локальную копию')
                                : 'УДАЛЕНО · ЛОКАЛЬНАЯ КОПИЯ',
                              style: TextStyle(color: tint, fontSize: compact ? 11 : 10,
                                fontWeight: FontWeight.w700, letterSpacing: .45),
                            )),
                          ]),
                        if (showName && !compact) ...[
                          const SizedBox(height: 5),
                          Text(shownSender,
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: cs.primary, fontSize: 12,
                              fontWeight: FontWeight.w700)),
                        ],
                        if (!compact) ...[
                          const SizedBox(height: 7),
                          Text(label,
                            style: TextStyle(color: cs.onSurface.withValues(alpha: alpha),
                              fontSize: 14, height: 1.35,
                              fontStyle: muted ? FontStyle.italic : FontStyle.normal,
                              decoration: muted ? TextDecoration.lineThrough : null,
                              decorationColor: cs.onSurfaceVariant)),
                          if (message.archivedMedia.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Symbols.attach_file, size: 15, color: tint),
                              const SizedBox(width: 3),
                              Flexible(child: Text(
                                'Медиа в архиве: ${message.archivedMedia.length}',
                                style: TextStyle(color: tint, fontSize: 11))),
                            ]),
                          ] else if (message.attachments?.isNotEmpty == true) ...[
                            const SizedBox(height: 8),
                            Text('Вложение недоступно в локальном архиве',
                              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)),
                          ],
                        ],
                        if (NebulaDeletedArchive.showDeletedTime.value) ...[
                          const SizedBox(height: 6),
                          Text(deletedDate(message.deletedAt),
                            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 10)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Resolve only hash-named files in the vault. No remote fetch and no URLs.
class NebulaArchivedMediaItem extends StatelessWidget {
  const NebulaArchivedMediaItem({super.key, required this.accountId, required this.name});
  final int accountId;
  final String name;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int?>(
    valueListenable: AccountDataScope.activeAccount,
    builder: (context, active, _) => active != accountId
      ? const SizedBox.shrink()
      : FutureBuilder<File?>(
    future: NebulaDeletedMediaVault.resolve(accountId, name),
    builder: (context, snapshot) {
      final file = snapshot.data;
      if (file == null) {
        return const ListTile(
          leading: Icon(Symbols.hide_image),
          title: Text('Локальный файл недоступен'),
        );
      }
      final fileExt = name.split('.').last.toLowerCase();
      const imageExt = {'jpg', 'jpeg', 'png', 'webp', 'gif'};
      final image = imageExt.contains(fileExt);
      return Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            if (await TokenStorage.getActiveAccountId() != accountId) return;
            await OpenFilex.open(file.path);
          },
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (image)
              SizedBox(
                height: 150,
                width: double.infinity,
                child: Image.file(file, fit: BoxFit.cover, cacheWidth: 640,
                  errorBuilder: (context, error, stack) =>
                    const Center(child: Icon(Symbols.broken_image))),
              ),
            ListTile(
              leading: Icon(image ? Symbols.image : Symbols.attach_file),
              title: Text(image ? 'Локальная фотография' : 'Локальное вложение'),
              subtitle: const Text('Открыть сохранённый файл'),
              trailing: const Icon(Symbols.open_in_new, size: 18),
            ),
          ]),
        ),
      );
    },
    ),
  );
}
