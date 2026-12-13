import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../backend/modules/messages.dart';
import '../../../core/config/libenet_palette.dart';
import '../../../core/privacy/nebula_deleted_archive.dart';
import '../../../core/privacy/nebula_deleted_media_vault.dart';
import '../../../core/storage/app_database.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/storage/account_data_scope.dart';
import '../../widgets/nebula_deleted_message_tile.dart';

/// Private offline archive browser; all queries are scoped to accountId.
/// The server is never contacted by this screen.
class NebulaDeletedArchiveExplorer extends StatefulWidget {
  const NebulaDeletedArchiveExplorer({
    super.key,
    required this.accountId,
    this.initialSenderId,
    this.initialChatId,
  });

  final int accountId;
  final int? initialSenderId;
  final int? initialChatId;

  @override
  State<NebulaDeletedArchiveExplorer> createState() =>
      _NebulaDeletedArchiveExplorerState();
}

enum _ExplorerSection { senders, chats, entries }

class _NebulaDeletedArchiveExplorerState
    extends State<NebulaDeletedArchiveExplorer> {
  final _searchController = TextEditingController();
  _ExplorerSection _section = _ExplorerSection.senders;
  int? _senderId;
  int? _chatId;
  List<Map<String, dynamic>> _senders = const [];
  List<Map<String, dynamic>> _chats = const [];
  List<Map<String, dynamic>> _rows = const [];
  bool _loading = true;
  bool _loadingNext = false;
  bool _hasMore = true;
  String? _error;
  Timer? _debounce;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _senderId = widget.initialSenderId;
    _chatId = widget.initialChatId;
    if (_senderId != null || _chatId != null) {
      _section = _ExplorerSection.entries;
    }
    AccountDataScope.activeAccount.addListener(_onAccountChanged);
    _refresh();
  }

  void _onAccountChanged() {
    if (!mounted || AccountDataScope.activeId == widget.accountId) return;
    _request++;
    setState(() {
      _rows = const [];
      _senders = const [];
      _chats = const [];
      _error = 'Активный аккаунт изменился. Открой архив из нужного аккаунта.';
      _loading = false;
      _hasMore = false;
    });
  }

  @override
  void dispose() {
    _request++;
    AccountDataScope.activeAccount.removeListener(_onAccountChanged);
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<bool> _isCurrentAccount() async =>
      await TokenStorage.getActiveAccountId() == widget.accountId;

  Future<void> _refresh() async {
    final token = ++_request;
    if (mounted) setState(() {
      _loading = true;
      _error = null;
      _rows = const [];
      _hasMore = true;
      _loadingNext = false;
    });
    try {
      if (!await _isCurrentAccount()) throw StateError('Account changed');
      await NebulaDeletedArchive.prune(widget.accountId);
      final senders = await AppDatabase.deletedArchiveSenders(widget.accountId);
      final chats = await AppDatabase.deletedArchiveChats(
        widget.accountId, senderId: _senderId);
      if (!mounted || token != _request) return;
      setState(() {
        _senders = senders;
        _chats = chats;
        _loading = false;
      });
      await _nextPage();
    } catch (_) {
      if (!mounted || token != _request) return;
      setState(() {
        _error = 'Архив недоступен или активный аккаунт изменился.';
        _loading = false;
      });
    }
  }

  Future<void> _nextPage() async {
    if (_loadingNext || !_hasMore || !mounted) return;
    final token = _request;
    setState(() => _loadingNext = true);
    try {
      if (!await _isCurrentAccount()) throw StateError('Account changed');
      final page = await AppDatabase.loadDeletedArchive(
        widget.accountId,
        senderId: _senderId,
        chatId: _chatId,
        search: _searchController.text,
        limit: 70,
        offset: _rows.length,
      );
      if (!mounted || token != _request) return;
      setState(() {
        _rows = [..._rows, ...page];
        _hasMore = page.length == 70;
        _loadingNext = false;
      });
    } catch (_) {
      if (!mounted || token != _request) return;
      setState(() {
        _error = 'Не удалось загрузить записи. Проверь активный аккаунт.';
        _loadingNext = false;
      });
    }
  }

  void _chooseSender(int? id) {
    setState(() {
      _senderId = id;
      _chatId = null;
      _section = _ExplorerSection.entries;
    });
    _refresh();
  }

  void _chooseChat(int? id) {
    setState(() {
      _chatId = id;
      _section = _ExplorerSection.entries;
    });
    _refresh();
  }

  String _senderLabel(int senderId) {
    for (final r in _senders) {
      if (r['sender_id'] == senderId) {
        final n = r['sender_name'];
        if (n is String && n.trim().isNotEmpty) return n.trim();
        break;
      }
    }
    return 'Участник $senderId';
  }

  String _chatLabel(int chatId) {
    for (final r in _chats) {
      if (r['chat_id'] == chatId) {
        final name = r['chat_title'];
        if (name is String && name.trim().isNotEmpty) return name;
        break;
      }
    }
    return 'Беседа $chatId';
  }

  Future<void> _showDetails(Map<String, dynamic> row) async {
    if (!await _isCurrentAccount() || !mounted) return;
    final message = CachedMessage.fromDbRow(row);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.84),
          child: ValueListenableBuilder<int?>(
            valueListenable: AccountDataScope.activeAccount,
            builder: (context, active, child) => active == widget.accountId
                ? child! : const Center(child: Text('Аккаунт изменился')),
            child: ListView(shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 30),
            children: [
              Row(children: [
                const Icon(Symbols.delete_history, color: LibeNetPalette.cyan),
                const SizedBox(width: 10),
                Expanded(child: Text('Сохранённая удалёнка',
                  style: Theme.of(ctx).textTheme.titleLarge)),
              ]),
              const SizedBox(height: 8),
              Text('${_senderLabel(message.senderId)} · ${_chatLabel(message.chatId)}',
                style: Theme.of(ctx).textTheme.bodySmall),
              Text(NebulaDeletedMessageTile.deletedDate(message.deletedAt),
                style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: 16),
              SelectableText(message.text?.isNotEmpty == true
                  ? message.text! : 'Сохранённого текста нет.',
                style: Theme.of(ctx).textTheme.bodyLarge),
              if (message.archivedMedia.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text('Локальные медиа',
                  style: Theme.of(ctx).textTheme.titleMedium),
                for (final name in message.archivedMedia)
                  NebulaArchivedMediaItem(accountId: widget.accountId, name: name),
              ],
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () async {
                  final text = message.text;
                  if (text == null || text.isEmpty) return;
                  await Clipboard.setData(ClipboardData(text: text));
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                icon: const Icon(Symbols.content_copy),
                label: const Text('Скопировать сохранённый текст'),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _clearSelected() async {
    if (_senderId == null && _chatId == null) return;
    if (!await _isCurrentAccount() || !mounted) return;
    final description = _senderId != null
        ? _senderLabel(_senderId!) : _chatLabel(_chatId!);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Очистить локальный архив?'),
        content: Text('Удалить сохранённые сообщения и медиа для «$description»'
            '${_chatId != null && _senderId != null ? ' в выбранной беседе' : ''}? '
            'Это не удалит сообщения с сервера MAX.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Удалить локально')),
        ],
      ),
    );
    if (confirmed != true || !await _isCurrentAccount()) return;
    try {
      final names = await AppDatabase.clearDeletedArchiveScope(
        widget.accountId, senderId: _senderId, chatId: _chatId);
      await NebulaDeletedMediaVault.remove(widget.accountId, names);
      await _refresh();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Локальные записи очищены')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось очистить архив')));
    }
  }

  Widget _filters() => Column(children: [
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: TextField(
        controller: _searchController,
        onChanged: (_) {
          _debounce?.cancel();
          _debounce = Timer(const Duration(milliseconds: 300), _refresh);
        },
        decoration: InputDecoration(
          prefixIcon: const Icon(Symbols.search),
          hintText: 'Найти текст в локальном архиве',
          suffixIcon: IconButton(
            tooltip: 'Сбросить поиск', icon: const Icon(Symbols.close),
            onPressed: () { _searchController.clear(); _refresh(); }),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
        ),
      ),
    ),
    SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        for (final (section, text) in [
          (_ExplorerSection.senders, 'Отправители'),
          (_ExplorerSection.chats, 'Беседы'),
          (_ExplorerSection.entries, 'Сообщения'),
        ]) ...[
          ChoiceChip(label: Text(text), selected: _section == section,
            onSelected: (_) => setState(() => _section = section)),
          const SizedBox(width: 8),
        ],
      ]),
    ),
    if (_senderId != null || _chatId != null)
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
        child: Wrap(spacing: 8, children: [
          if (_senderId != null) InputChip(
            label: Text(_senderLabel(_senderId!)),
            onDeleted: () => _chooseSender(null)),
          if (_chatId != null) InputChip(
            label: Text(_chatLabel(_chatId!)),
            onDeleted: () => _chooseChat(null)),
        ]),
      ),
    const SizedBox(height: 5),
  ]);

  Widget _groupList({required bool isSender}) {
    final candidates = isSender ? _senders : _chats;
    final query = _searchController.text.trim().toLowerCase();
    final list = query.isEmpty ? candidates : candidates.where((row) {
      final id = row[isSender ? 'sender_id' : 'chat_id'] as int;
      return (isSender ? _senderLabel(id) : _chatLabel(id))
          .toLowerCase().contains(query);
    }).toList();
    if (list.isEmpty) return const Center(child: Text('Нет записей по этим фильтрам.'));
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 26),
      itemCount: list.length, separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final row = list[i];
        final id = row[isSender ? 'sender_id' : 'chat_id'] as int;
        final count = row['message_count'] as int? ?? 0;
        final title = isSender ? _senderLabel(id) : _chatLabel(id);
        return Card(
          color: Theme.of(ctx).colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: CircleAvatar(
              backgroundColor: LibeNetPalette.cyan.withValues(alpha: .13),
              child: Icon(isSender ? Symbols.person : Symbols.forum,
                color: LibeNetPalette.cyan),
            ),
            title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('$count удалённых · '
                '${NebulaDeletedMessageTile.deletedDate(row['last_deleted_at'] as int?)}'),
            trailing: const Icon(Symbols.chevron_right),
            onTap: () => isSender ? _chooseSender(id) : _chooseChat(id),
          ),
        );
      },
    );
  }

  Widget _entryList() {
    if (_rows.isEmpty && !_loadingNext) {
      return const Center(child: Text('Нет сохранённых сообщений по этим фильтрам.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 30),
      itemCount: _rows.length + (_hasMore ? 1 : 0),
      itemBuilder: (ctx, i) {
        if (i == _rows.length) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Center(child: _loadingNext
              ? const CircularProgressIndicator()
              : OutlinedButton.icon(
                  onPressed: _nextPage,
                  icon: const Icon(Symbols.expand_more),
                  label: const Text('Загрузить ещё'),
                )),
          );
        }
        final r = _rows[i];
        final message = CachedMessage.fromDbRow(r);
        return Card(
          color: Theme.of(ctx).colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            leading: const Icon(Symbols.delete_history, color: LibeNetPalette.cyan),
            title: Text(message.text?.isNotEmpty == true
                ? message.text! : 'Сообщение без сохранённого текста',
              maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text('${_senderLabel(message.senderId)} · ${_chatLabel(message.chatId)}\n'
              '${NebulaDeletedMessageTile.deletedDate(message.deletedAt)}',
              maxLines: 2),
            isThreeLine: true,
            trailing: message.archivedMedia.isNotEmpty
                ? Chip(label: Text('${message.archivedMedia.length}'),
                    avatar: const Icon(Symbols.attach_file, size: 15))
                : const Icon(Symbols.chevron_right, size: 18),
            onTap: () => _showDetails(r),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Архив удалённых'),
        actions: [
          if (_senderId != null || _chatId != null)
            IconButton(
              tooltip: 'Очистить выбранные локальные удалёнки',
              onPressed: _clearSelected,
              icon: const Icon(Symbols.delete_sweep),
            ),
          IconButton(
          tooltip: 'Обновить локальный архив',
          onPressed: _refresh,
          icon: const Icon(Symbols.refresh),
        )],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Container(
            padding: const EdgeInsets.all(17),
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(21),
              gradient: const LinearGradient(colors: [
                LibeNetPalette.midnight, LibeNetPalette.surfaceRaised,
              ]),
              border: Border.all(color: LibeNetPalette.cyan.withValues(alpha: .3)),
            ),
            child: const Row(children: [
              Icon(Symbols.inventory_2, color: LibeNetPalette.cyanGlow, size: 30),
              SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('NEBULA / LOCAL VAULT',
                    style: TextStyle(color: LibeNetPalette.cyanGlow, fontSize: 10,
                      fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                  SizedBox(height: 5),
                  Text('Удалённое · только на устройстве',
                    style: TextStyle(color: LibeNetPalette.ice, fontSize: 15,
                      fontWeight: FontWeight.w600)),
                ])),
            ]),
          ),
        ),
        _filters(),
        if (_error != null) Padding(
          padding: const EdgeInsets.all(12),
          child: Text(_error!, style: TextStyle(color: cs.error)),
        ),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _section == _ExplorerSection.senders
            ? _groupList(isSender: true)
            : _section == _ExplorerSection.chats
              ? _groupList(isSender: false)
              : _entryList()),
      ]),
    );
  }
}
