import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/search/nebula_local_search.dart';
import '../../../core/storage/account_data_scope.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/config/libenet_palette.dart';

/// Offline, bounded, per-account search. Never uses MAX's remote search API.
class NebulaLocalSearchScreen extends StatefulWidget {
  const NebulaLocalSearchScreen({super.key,
    this.initialDeletedOnly = false, this.initialEditsOnly = false});
  final bool initialDeletedOnly;
  final bool initialEditsOnly;
  @override
  State<NebulaLocalSearchScreen> createState() => _NebulaLocalSearchState();
}

class _NebulaLocalSearchState extends State<NebulaLocalSearchScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _results = const [];
  int _generation = 0;
  int? _account;
  bool _searching = false;
  bool _deleted = false;
  bool _edits = false;
  bool _previous = false;
  DateTimeRange? _range;
  String? _error;

  @override
  void initState() {
    super.initState();
    _deleted = widget.initialDeletedOnly;
    _edits = widget.initialEditsOnly;
    _previous = widget.initialEditsOnly;
    AccountDataScope.activeAccount.addListener(_accountChanged);
    _initialize();
  }

  Future<void> _initialize() async {
    final active = await TokenStorage.getActiveAccountId();
    if (!mounted) return;
    setState(() => _account = active);
  }

  void _accountChanged() {
    if (!mounted || _account == AccountDataScope.activeId) return;
    ++_generation;
    _debounce?.cancel();
    setState(() {
      _account = AccountDataScope.activeId;
      _results = const [];
      _query.clear();
      _searching = false;
      _error = 'Аккаунт изменился — старые результаты очищены.';
    });
  }

  @override
  void dispose() {
    ++_generation;
    AccountDataScope.activeAccount.removeListener(_accountChanged);
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _scheduleSearch() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), _search);
  }

  Future<void> _search() async {
    final active = _account;
    final token = ++_generation;
    final q = _query.text.trim();
    if (active == null || q.isEmpty) {
      if (mounted) setState(() { _results = const []; _searching = false; });
      return;
    }
    setState(() { _searching = true; _error = null; });
    try {
      final items = await NebulaLocalSearch.find(
        accountId: active,
        text: q,
        deletedOnly: _deleted,
        editsOnly: _edits,
        searchPreviousEdits: _previous,
        from: _range?.start,
        until: _range?.end.add(const Duration(days: 1))
            .subtract(const Duration(milliseconds: 1)),
      );
      if (!mounted || token != _generation ||
          active != AccountDataScope.activeId) {
        return;
      }
      setState(() { _results = items; _searching = false; });
    } catch (_) {
      if (!mounted || token != _generation) return;
      setState(() { _searching = false; _error = 'Локальная база недоступна'; });
    }
  }

  List<Map<String, dynamic>> _history(Object? value) {
    if (value is! String || value.isEmpty) return const [];
    try {
      final decoded = jsonDecode(value);
      if (decoded is List) {
        return decoded.whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m)).toList();
      }
    } catch (_) {}
    return const [];
  }

  void _showResult(Map<String, dynamic> row) {
    if (_account != AccountDataScope.activeId) return;
    final edits = _history(row['edit_history']);
    final openedForAccount = _account;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => ValueListenableBuilder<int?>(
        valueListenable: AccountDataScope.activeAccount,
        builder: (ctx, active, _) => active != openedForAccount
          ? const SafeArea(child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Аккаунт изменился. Содержимое скрыто.'),
            ))
          : SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 25),
        child: ListView(shrinkWrap: true, children: [
          Text(row['deleted'] == 1 ? 'Локальная копия удалённого сообщения'
              : 'Сообщение из кеша',
              style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 12),
          SelectableText(row['text']?.toString() ?? 'Текст не сохранён'),
          const SizedBox(height: 12),
          Text('Беседа ${row['chat_id']} · отправитель ${row['sender_id']}',
              style: Theme.of(ctx).textTheme.bodySmall),
          if (edits.isNotEmpty) ...[
            const Divider(height: 28),
            Text('Сохранённые версии (${edits.length})',
                style: Theme.of(ctx).textTheme.titleMedium),
            for (final edit in edits.reversed.take(30)) ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history),
              title: SelectableText(edit['text']?.toString() ??
                  edit['oldText']?.toString() ?? 'Версия без текста'),
              subtitle: Text(edit['time']?.toString() ?? ''),
            ),
          ],
          const SizedBox(height: 12),
          const Text('Только уже загруженные данные. Поиск не обращается к MAX.'),
        ]),
      )),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Локальный поиск')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        TextField(
          controller: _query,
          onChanged: (_) => _scheduleSearch(),
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: 'Поиск в сохранённых сообщениях',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            suffixIcon: IconButton(icon: const Icon(Icons.clear),
              onPressed: () { _query.clear(); _scheduleSearch(); }),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 4, children: [
          FilterChip(label: const Text('Удалённые'), selected: _deleted,
            onSelected: (v) { setState(() => _deleted = v); _scheduleSearch(); }),
          FilterChip(label: const Text('С правками'), selected: _edits,
            onSelected: (v) { setState(() => _edits = v); _scheduleSearch(); }),
          FilterChip(label: const Text('Искать в предыдущих версиях'),
            selected: _previous,
            onSelected: (v) { setState(() => _previous = v); _scheduleSearch(); }),
          ActionChip(
            avatar: const Icon(Icons.event_outlined, size: 18),
            label: Text(_range == null ? 'Период' :
                '${_range!.start.day}.${_range!.start.month} — '
                '${_range!.end.day}.${_range!.end.month}'),
            onPressed: () async {
              final period = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
                initialDateRange: _range,
              );
              if (!mounted) return;
              setState(() => _range = period);
              _scheduleSearch();
            },
          ),
          if (_range != null) ActionChip(label: const Text('Сбросить период'),
            onPressed: () { setState(() => _range = null); _scheduleSearch(); }),
        ]),
        const SizedBox(height: 10),
        Text('Без дополнительного индекса или передачи запроса в сеть. '
            'Максимум 60 результатов за запрос.',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
        if (_searching) const LinearProgressIndicator(minHeight: 2),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 14),
          child: Text(_error!, style: TextStyle(color: cs.error))),
        const SizedBox(height: 8),
        if (_account == null) const ListTile(
          leading: Icon(Icons.lock_outline), title: Text('Нет активного аккаунта')),
        for (final row in _results) Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            onTap: () => _showResult(row),
            leading: Icon(row['deleted'] == 1 ? Icons.history_toggle_off :
                Icons.chat_bubble_outline,
              color: row['deleted'] == 1 ? LibeNetPalette.cyan : cs.primary),
            title: Text(row['text']?.toString() ?? '(без текста)',
              maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text('Чат ${row['chat_id']} · ${row['sender_id']} · '
                '${row['deleted'] == 1 ? 'удалено' : 'в кеше'}'),
            trailing: const Icon(Icons.chevron_right),
          ),
        ),
        if (!_searching && _query.text.trim().isNotEmpty &&
            _results.isEmpty && _error == null) const Padding(
          padding: EdgeInsets.all(22),
          child: Center(child: Text('В локальной базе совпадений нет')),
        ),
      ]),
    );
  }
}
