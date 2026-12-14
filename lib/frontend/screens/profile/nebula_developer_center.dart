import 'dart:convert';
import 'dart:io' show Platform, exit;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'package:open_filex/open_filex.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/config/libenet_palette.dart';
import '../../../core/config/libenet_settings.dart';
import '../../../core/diagnostics/nebula_diagnostics.dart';
import '../../../core/privacy/nebula_deleted_archive.dart';
import '../../../core/privacy/nebula_deleted_media_vault.dart';
import '../../../core/storage/app_database.dart';
import '../../../core/storage/token_storage.dart';
import '../../../main.dart' show api, libenetFirebasePushEnabled;
import '../../../core/push/fkm_controller.dart';
import 'debug_menu_screen.dart';
import 'nebula_deleted_archive_explorer.dart';

/// Accessible after seven deliberate taps on "Powered by LibeNet" in Settings.
/// This UI grants no special permissions and does not capture server-side logs.
class NebulaDeveloperCenter extends StatefulWidget {
  const NebulaDeveloperCenter({super.key});

  @override
  State<NebulaDeveloperCenter> createState() => _NebulaDeveloperCenterState();
}

class _NebulaDeveloperCenterState extends State<NebulaDeveloperCenter>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  final _search = TextEditingController();
  NebulaSeverity? _level;
  NebulaLogSource? _source;
  Future<List<Map<String, dynamic>>>? _archive;
  int? _accountId;
  bool _stopping = false;
  bool _nativeCapture = false;
  List<String> _nativeEvents = const [];
  static const _native = MethodChannel('app.libenet.nebula/developer');

  @override
  void initState() {
    super.initState();
    // Diagnostics stay off unless the operator explicitly opts in.
    _refreshArchive();
    _readNativeEvents();
  }

  Future<void> _readNativeEvents() async {
    if (!Platform.isAndroid) return;
    try {
      final enabled = await _native.invokeMethod<bool>('nativeCaptureStatus') ?? false;
      final logs = await _native.invokeListMethod<String>('readNativeTrace') ?? <String>[];
      if (mounted) setState(() {
        _nativeCapture = enabled;
        _nativeEvents = logs;
      });
    } on MissingPluginException {
      // Android-specific bridge not present on desktop or older installs.
    } on PlatformException {
      NebulaDiagnostics.instance.record(NebulaLogSource.background,
          NebulaSeverity.warning, 'Нативный фоновой журнал недоступен');
    }
  }

  Future<void> _setNativeCapture(bool enabled) async {
    try {
      await _native.invokeMethod<void>('setNativeCapture', enabled);
      if (mounted) setState(() => _nativeCapture = enabled);
      await _readNativeEvents();
    } on PlatformException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось изменить нативную диагностику')));
    }
  }

  void _refreshArchive() {
    _archive = () async {
      _accountId = await TokenStorage.getActiveAccountId();
      if (_accountId == null) return <Map<String, dynamic>>[];
      await NebulaDeletedArchive.prune(_accountId!);
      return AppDatabase.loadDeletedArchive(_accountId!, limit: 5);
    }();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _search.dispose();
    super.dispose();
  }

  List<String> get _filteredNativeEvents {
    // Android breadcrumbs are informational background events, not errors.
    if (_source != null && _source != NebulaLogSource.background) {
      return const [];
    }
    if (_level != null && _level!.index > NebulaSeverity.info.index) {
      return const [];
    }
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return _nativeEvents;
    return _nativeEvents.where((e) => e.toLowerCase().contains(query)).toList();
  }

  Future<void> _copy() async {
    final entries = NebulaDiagnostics.instance.select(
      search: _search.text,
      minimum: _level,
      source: _source,
    );
    final native = _filteredNativeEvents.join('\n');
    final exported = NebulaDiagnostics.instance.exportText(entries);
    await Clipboard.setData(ClipboardData(
      text: '$exported\nANDROID BACKGROUND EVENTS (no payloads):\n$native',
    ));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Отфильтрованный журнал скопирован. Проверьте его перед отправкой.'),
      ));
    }
  }

  Future<void> _kill() async {
    if (_stopping) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Завершить Nebula?'),
        content: const Text(
          'Закрыть активное соединение и процесс приложения? '
          'Незавершённые отправки могут прерваться. '
          'Это не системный Force stop: Android может позже запустить '
          'компоненты приложения из-за новых событий.'
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Завершить')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _stopping = true);
    try {
      if (FkmController.instance.isSupported) {
        await FkmController.instance.setEnabled(false)
            .timeout(const Duration(seconds: 2));
      }
    } catch (e) {
      NebulaDiagnostics.instance.failure(
          NebulaLogSource.background, 'Stop background service', e);
    }
    try {
      await api.disconnect().timeout(const Duration(seconds: 3));
    } catch (e) {
      NebulaDiagnostics.instance.failure(
        NebulaLogSource.application, 'Disconnect before exit', e);
    }
    NebulaDiagnostics.instance.record(
      NebulaLogSource.application, NebulaSeverity.info, 'Process termination requested');
    if (Platform.isAndroid) {
      try {
        await const MethodChannel('app.libenet.nebula/developer')
            .invokeMethod<void>('terminate');
      } on PlatformException {
        if (mounted) setState(() => _stopping = false);
      }
    } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      exit(0);
    } else if (mounted) {
      setState(() => _stopping = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        title: const Text('Nebula Lab'),
        bottom: TabBar(
          controller: _tabs,
          indicatorSize: TabBarIndicatorSize.tab,
          tabs: const [
            Tab(icon: Icon(Symbols.terminal), text: 'Журнал'),
            Tab(icon: Icon(Symbols.history), text: 'Удалёнки'),
            Tab(icon: Icon(Symbols.memory), text: 'Система'),
          ],
        ),
      ),
      body: Column(children: [
        _hero(),
        Expanded(child: TabBarView(
          controller: _tabs,
          children: [_logsTab(cs), _archiveTab(cs), _systemTab(cs)],
        )),
      ]),
    );
  }

  Widget _hero() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: LibeNetPalette.cyan.withValues(alpha: 0.35)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [LibeNetPalette.midnight, LibeNetPalette.surfaceRaised],
        ),
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: LibeNetPalette.cyan.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Symbols.orbit, color: LibeNetPalette.cyanGlow, size: 26),
        ),
        const SizedBox(width: 14),
        const Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('LIBENET / DEVELOPER',
              style: TextStyle(color: LibeNetPalette.cyanGlow,
                fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2)),
            SizedBox(height: 5),
            Text('Инструменты под твоим контролем',
              style: TextStyle(color: LibeNetPalette.ice,
                fontSize: 14, fontWeight: FontWeight.w600)),
          ],
        )),
      ]),
    ),
  );

  Widget _logsTab(ColorScheme cs) => AnimatedBuilder(
    animation: NebulaDiagnostics.instance,
    builder: (context, _) {
      final diagnostics = NebulaDiagnostics.instance;
      final entries = diagnostics.select(
        search: _search.text,
        minimum: _level,
        source: _source,
      ).reversed.toList();
      return Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Сбор локальных событий'),
              subtitle: const Text('В оперативной памяти. Без содержимого сообщений и пакетов.'),
              value: diagnostics.captureEnabled,
              onChanged: diagnostics.setCapture,
            ),
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: const Icon(Symbols.search),
                hintText: 'Поиск по журналу',
                isDense: true,
                suffixIcon: IconButton(
                  onPressed: () { _search.clear(); setState(() {}); },
                  icon: const Icon(Symbols.close),
                  tooltip: 'Очистить поиск',
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 9),
            Row(children: [
              Expanded(child: DropdownButtonFormField<NebulaSeverity?>(
                initialValue: _level,
                decoration: const InputDecoration(labelText: 'Уровень', isDense: true),
                items: [
                  const DropdownMenuItem<NebulaSeverity?>(value: null, child: Text('Все')),
                  for (final severity in NebulaSeverity.values)
                    DropdownMenuItem(value: severity, child: Text(severity.name)),
                ],
                onChanged: (v) => setState(() => _level = v),
              )),
              const SizedBox(width: 8),
              Expanded(child: DropdownButtonFormField<NebulaLogSource?>(
                initialValue: _source,
                decoration: const InputDecoration(labelText: 'Источник', isDense: true),
                items: [
                  const DropdownMenuItem<NebulaLogSource?>(value: null, child: Text('Все')),
                  for (final source in NebulaLogSource.values)
                    DropdownMenuItem(value: source, child: Text(source.name)),
                ],
                onChanged: (v) => setState(() => _source = v),
              )),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 4, children: [
              OutlinedButton.icon(onPressed: _copy,
                icon: const Icon(Symbols.content_copy, size: 18),
                label: Text('Скопировать (${entries.length})')),
              TextButton.icon(onPressed: diagnostics.clear,
                icon: const Icon(Symbols.delete_outline, size: 18),
                label: const Text('Очистить')),
            ]),
          ]),
        ),
        if (_filteredNativeEvents.isNotEmpty) Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: ExpansionTile(
            title: Text('Нативный фоновой журнал (${_filteredNativeEvents.length})'),
            leading: const Icon(Symbols.history),
            children: [
              for (final native in _filteredNativeEvents.reversed.take(20))
                ListTile(dense: true, title: SelectableText(native,
                    style: const TextStyle(fontSize: 11))),
            ],
          ),
        ),
        Expanded(child: entries.isEmpty
          ? Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(diagnostics.captureEnabled
                ? 'Событий пока нет. Приложение покажет здесь ошибки, состояние подключения и активность.'
                : 'Включи локальную диагностику. История до включения не собирается.',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant)),
            ))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              itemCount: entries.length,
              itemBuilder: (context, i) => _logTile(entries[i], cs),
            )),
      ]);
    },
  );

  Widget _logTile(NebulaLogEvent event, ColorScheme cs) {
    final tone = switch (event.severity) {
      NebulaSeverity.error => cs.error,
      NebulaSeverity.warning => Colors.orangeAccent,
      NebulaSeverity.info => LibeNetPalette.cyan,
      NebulaSeverity.debug => cs.onSurfaceVariant,
    };
    final t = event.time;
    final clock = '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}:'
        '${t.second.toString().padLeft(2, '0')}';
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(width: 3, color: tone)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(event.severity.name.toUpperCase(), style: TextStyle(
            color: tone, fontSize: 10, fontWeight: FontWeight.bold)),
          const SizedBox(width: 8),
          Expanded(child: Text(event.source.name,
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11))),
          Text(clock, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)),
        ]),
        const SizedBox(height: 5),
        SelectableText(event.message, style: const TextStyle(fontSize: 12, height: 1.4)),
      ]),
    );
  }

  Widget _archiveTab(ColorScheme cs) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
    children: [
      const _Notice(
        'Архив работает только с полученными ранее сообщениями. '
        'Не восстанавливает исчезнувшие файлы или удалённое до подключения. '
        'Основная база пока не зашифрована в стандартной сборке.'),
      const SizedBox(height: 12),
      ValueListenableBuilder<bool>(
        valueListenable: LibeNetSettings.viewDeleted,
        builder: (ctx, enabled, _) => SwitchListTile.adaptive(
          title: const Text('Сохранять удалённые сообщения'),
          subtitle: const Text('Локально отмечать удаление и показывать сохранённую копию'),
          value: enabled,
          onChanged: (v) async {
            await LibeNetSettings.setViewDeleted(v);
            if (mounted) setState(_refreshArchive);
          },
        ),
      ),
      const SizedBox(height: 10),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Symbols.auto_awesome, color: LibeNetPalette.cyan),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Оформление удалёнок в чатах',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            const Text('Сохранение и отображение управляются отдельно. '
              'Настройки действуют для личных чатов, групп и комментариев.'),
            ValueListenableBuilder<bool>(
              valueListenable: NebulaDeletedArchive.showInline,
              builder: (ctx, enabled, _) => SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Показывать в переписке'),
                subtitle: const Text('Если выключено — копии видны только в архиве'),
                value: enabled,
                onChanged: NebulaDeletedArchive.setShowInline,
              ),
            ),
            ValueListenableBuilder<NebulaDeletedInlineStyle>(
              valueListenable: NebulaDeletedArchive.inlineStyle,
              builder: (ctx, style, _) => DropdownButtonFormField<NebulaDeletedInlineStyle>(
                initialValue: style,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Стиль сообщения',
                  prefixIcon: Icon(Symbols.palette), border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: NebulaDeletedInlineStyle.glass,
                    child: Text('Nebula Glass · полупрозрачное')),
                  DropdownMenuItem(value: NebulaDeletedInlineStyle.muted,
                    child: Text('Приглушённое · зачёркнутый текст')),
                  DropdownMenuItem(value: NebulaDeletedInlineStyle.compact,
                    child: Text('Компактное · только отметка')),
                ],
                onChanged: (v) { if (v != null) NebulaDeletedArchive.setInlineStyle(v); },
              ),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<int>(
              valueListenable: NebulaDeletedArchive.inlineOpacity,
              builder: (ctx, opacity, _) => Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('Непрозрачность'),
                  Text('$opacity%', style: const TextStyle(fontWeight: FontWeight.bold)),
                ]),
                Slider(
                  min: 45, max: 100, divisions: 11,
                  value: opacity.toDouble(),
                  label: '$opacity%',
                  onChanged: (v) => NebulaDeletedArchive.inlineOpacity.value = v.round(),
                  onChangeEnd: (v) => NebulaDeletedArchive.setInlineOpacity(v.round()),
                ),
              ]),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: NebulaDeletedArchive.showBadge,
              builder: (ctx, enabled, _) => SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Метка «Удалено»'),
                value: enabled,
                onChanged: NebulaDeletedArchive.setShowBadge,
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: NebulaDeletedArchive.showDeletedTime,
              builder: (ctx, enabled, _) => SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Дата и время удаления'),
                value: enabled,
                onChanged: NebulaDeletedArchive.setShowDeletedTime,
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      ValueListenableBuilder<bool>(
        valueListenable: NebulaDeletedArchive.retainText,
        builder: (ctx, enabled, _) => SwitchListTile.adaptive(
          title: const Text('Сохранять текст'),
          value: enabled,
          onChanged: NebulaDeletedArchive.setRetainText,
        ),
      ),
      ValueListenableBuilder<bool>(
        valueListenable: NebulaDeletedArchive.retainMediaMetadata,
        builder: (ctx, enabled, _) => SwitchListTile.adaptive(
          title: const Text('Сохранять сведения о медиа'),
          subtitle: const Text('Метаданные и доступный кеш; загрузка медиа после удаления не гарантируется'),
          value: enabled,
          onChanged: NebulaDeletedArchive.setRetainMedia,
        ),
      ),
      ValueListenableBuilder<int>(
        valueListenable: NebulaDeletedArchive.mediaLimitMB,
        builder: (ctx, limit, _) => ListTile(
          title: const Text('Максимальный размер одного вложения'),
          subtitle: Text('$limit МБ · только уже скачанные файлы'),
          trailing: const Icon(Symbols.tune),
          onTap: () => _pickNumber(context, 'Лимит размера вложения',
            [10, 40, 100, 250], NebulaDeletedArchive.setMediaLimitMB),
        ),
      ),
      ValueListenableBuilder<int>(
        valueListenable: NebulaDeletedArchive.retentionDays,
        builder: (ctx, value, _) => ListTile(
          title: const Text('Срок хранения'),
          subtitle: Text('$value дней'),
          trailing: const Icon(Symbols.tune),
          onTap: () => _pickNumber(context, 'Срок хранения',
            [7, 30, 90, 180, 365], NebulaDeletedArchive.setRetentionDays),
        ),
      ),
      ValueListenableBuilder<int>(
        valueListenable: NebulaDeletedArchive.maxEntries,
        builder: (ctx, value, _) => ListTile(
          title: const Text('Максимум записей'),
          subtitle: Text('$value сообщений на аккаунт'),
          trailing: const Icon(Symbols.tune),
          onTap: () => _pickNumber(context, 'Максимум записей',
            [100, 500, 2000, 5000, 10000], NebulaDeletedArchive.setMaxEntries),
        ),
      ),
      const Divider(),
      Card(child: ListTile(
        leading: const Icon(Symbols.people_alt, color: LibeNetPalette.cyan),
        title: const Text('Архив по отправителям и беседам',
          style: TextStyle(fontWeight: FontWeight.bold)),
        subtitle: const Text('Выбор пользователя, группы, поиск и локальные медиа'),
        trailing: const Icon(Symbols.chevron_right),
        onTap: () async {
          final current = await TokenStorage.getActiveAccountId();
          if (!mounted || current == null) return;
          await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => NebulaDeletedArchiveExplorer(accountId: current)));
          if (mounted) setState(_refreshArchive);
        },
      )),
      const SizedBox(height: 8),
      Row(children: [
        const Expanded(child: Text('Последние удалёнки',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
        IconButton(onPressed: () => setState(_refreshArchive),
            icon: const Icon(Symbols.refresh)),
        TextButton(onPressed: _clearArchived, child: const Text('Удалить всё')),
      ]),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _archive,
        builder: (ctx, snapshot) {
          if (snapshot.hasError) {
            return const _Notice('Не удалось прочитать локальный архив.');
          }
          if (!snapshot.hasData) return const Center(child: LinearProgressIndicator());
          final rows = snapshot.data!;
          if (rows.isEmpty) return const _Notice('Архив пуст.');
          return Column(children: [
            for (final r in rows)
              Card(child: ListTile(
                leading: Icon(Symbols.delete_history, color: cs.primary),
                onTap: () async {
                  final current = await TokenStorage.getActiveAccountId();
                  if (!mounted || current == null) return;
                  await Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => NebulaDeletedArchiveExplorer(
                      accountId: current,
                      initialSenderId: r['sender_id'] as int?,
                      initialChatId: r['chat_id'] as int?,
                    ),
                  ));
                  if (mounted) setState(_refreshArchive);
                },
                title: Text((r['text'] as String?)?.isNotEmpty == true
                  ? (r['text'] as String).replaceAll('\n', ' ').trim()
                  : 'Удалённое сообщение / вложение',
                  maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text('Отправитель ${r['sender_id']} · чат ${r['chat_id']} · '
                  '${DateTime.fromMillisecondsSinceEpoch((r['deleted_at'] as int?) ?? 0).toLocal()}'),
                trailing: _archivedMediaCount(r) == 0
                  ? null
                  : TextButton.icon(
                      icon: const Icon(Symbols.attach_file),
                      label: Text('${_archivedMediaCount(r)}'),
                      onPressed: () => _showSavedMedia(r),
                    ),
              )),
          ]);
        },
      ),
    ],
  );

  int _archivedMediaCount(Map<String, dynamic> row) {
    final raw = row['archived_media'];
    if (raw is! String || raw.isEmpty) return 0;
    try { return (jsonDecode(raw) as List).length; } catch (_) { return 0; }
  }

  Future<void> _showSavedMedia(Map<String, dynamic> row) async {
    final id = _accountId;
    if (id == null || await TokenStorage.getActiveAccountId() != id) return;
    final raw = row['archived_media'];
    if (raw is! String) return;
    List<String> filenames;
    try { filenames = (jsonDecode(raw) as List).whereType<String>().toList(); }
    catch (_) { return; }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(child: ListView(
        shrinkWrap: true,
        children: [
          const ListTile(title: Text('Локальные вложения'),
            subtitle: Text('Открытие происходит на устройстве. Не все медиа успевают попасть в кеш.')),
          for (final name in filenames)
            ListTile(
              leading: const Icon(Symbols.attach_file),
              title: const Text('Сохранённое вложение'),
              subtitle: const Text('Локальная копия'),
              onTap: () async {
                final file = await NebulaDeletedMediaVault.resolve(id, name);
                if (file != null) await OpenFilex.open(file.path);
              },
            ),
        ],
      )),
    );
  }

  Future<void> _pickNumber(BuildContext context, String title,
      List<int> values, Future<void> Function(int) update) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold))),
          for (final n in values)
            ListTile(title: Text('$n'), onTap: () async {
              await update(n);
              if (ctx.mounted) Navigator.pop(ctx);
            }),
        ],
      )),
    );
  }

  Future<void> _clearArchived() async {
    final id = _accountId;
    if (id == null || await TokenStorage.getActiveAccountId() != id) return;
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить архив?'),
        content: const Text('Все сохранённые удалёнки текущего аккаунта будут удалены локально.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Удалить')),
        ],
      ),
    );
    if (ok == true && await TokenStorage.getActiveAccountId() == id) {
      await AppDatabase.clearDeletedArchive(id);
      await NebulaDeletedMediaVault.purgeAccount(id);
      if (mounted) setState(_refreshArchive);
    }
  }

  Future<void> _logPermissions() async {
    final notification = await Permission.notification.status;
    NebulaDiagnostics.instance.record(NebulaLogSource.permissions,
      NebulaSeverity.info, 'Notifications permission: ${notification.name}');
    if (Platform.isAndroid) {
      final battery = await Permission.ignoreBatteryOptimizations.status;
      NebulaDiagnostics.instance.record(NebulaLogSource.permissions,
        NebulaSeverity.info, 'Battery optimization exception: ${battery.name}');
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Статусы записаны, если локальная диагностика включена')));
  }

  Widget _systemTab(ColorScheme cs) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
    children: [
      const _Notice('Android/iOS не предоставляют обычному приложению полные '
          'системные журналы и историю действий серверов MAX. '
          'Здесь отображаются локальные статусы без скрытой слежки.'),
      const SizedBox(height: 12),
      Card(child: Column(children: [
        const ListTile(
          leading: Icon(Symbols.notifications_active),
          title: Text('Работа в фоне'),
          subtitle: Text('Уведомления зависят от разрешений, доступного push и ограничений ОС.'),
        ),
        ListTile(
          leading: const Icon(Symbols.cloud),
          title: const Text('Firebase Push'),
          trailing: Text(libenetFirebasePushEnabled ? 'В сборке включён' : 'В сборке выключен'),
        ),
        FutureBuilder<PermissionStatus>(
          future: Permission.notification.status,
          builder: (ctx, snap) => ListTile(
            leading: const Icon(Symbols.notifications),
            title: const Text('Разрешение уведомлений'),
            trailing: Text(snap.hasData ? snap.data!.name : '…'),
          ),
        ),
        if (Platform.isAndroid) FutureBuilder<PermissionStatus>(
          future: Permission.ignoreBatteryOptimizations.status,
          builder: (ctx, snap) => ListTile(
            leading: const Icon(Symbols.battery_saver),
            title: const Text('Оптимизация батареи'),
            subtitle: const Text('Системные правила фоновых задач'),
            trailing: Text(snap.hasData ? snap.data!.name : '…'),
          ),
        ),
        ListTile(
          leading: const Icon(Symbols.fact_check),
          title: const Text('Записать снимок разрешений'),
          subtitle: const Text('Только статусы, без персональных данных'),
          onTap: _logPermissions,
        ),
        ListTile(
          title: const Text('Открыть системные настройки'),
          leading: const Icon(Symbols.settings),
          trailing: const Icon(Symbols.open_in_new),
          onTap: openAppSettings,
        ),
      ])),
      if (Platform.isAndroid) ...[
        Card(child: Column(children: [
          SwitchListTile.adaptive(
            title: const Text('Журнал нативных событий'),
            subtitle: const Text('Только тип события и время, без сообщений. Не более 120 записей / 24 часов.'),
            value: _nativeCapture,
            onChanged: _setNativeCapture,
          ),
          ListTile(
            leading: const Icon(Symbols.refresh),
            title: const Text('Обновить фоновые события'),
            trailing: Text('${_nativeEvents.length}'),
            onTap: _readNativeEvents,
          ),
          ListTile(
            leading: const Icon(Symbols.delete_sweep),
            title: const Text('Очистить нативный журнал'),
            onTap: () async {
              await _native.invokeMethod<void>('clearNativeTrace');
              await _readNativeEvents();
            },
          ),
          ValueListenableBuilder<bool>(
            valueListenable: FkmController.instance.enabled,
            builder: (ctx, enabled, _) => SwitchListTile.adaptive(
              title: const Text('FKM: соединение в фоне'),
              subtitle: const Text('Постоянное системное уведомление. ОС вправе остановить процесс; серверную доставку это не гарантирует.'),
              value: enabled,
              onChanged: FkmController.instance.isSupported ? (v) async {
                final ok = await FkmController.instance.setEnabled(v);
                NebulaDiagnostics.instance.record(NebulaLogSource.background,
                  ok ? NebulaSeverity.info : NebulaSeverity.warning,
                  ok ? 'FKM изменён: $v' : 'FKM не разрешён системой');
                if (!ok && ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                    content: Text('Для фонового режима разрешите уведомления')));
                }
              } : null,
            ),
          ),
        ])),
        const SizedBox(height: 14),
      ],
      OutlinedButton.icon(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const DebugMenuScreen())),
        icon: const Icon(Symbols.developer_mode),
        label: const Text('Инструменты протокола и отладки'),
      ),
      const SizedBox(height: 24),
      if (Platform.isAndroid || Platform.isWindows || Platform.isLinux || Platform.isMacOS)
        FilledButton.icon(
          onPressed: _stopping ? null : _kill,
          icon: const Icon(Symbols.power_settings_new),
          label: Text(_stopping ? 'Завершаем…' : 'Завершить приложение'),
          style: FilledButton.styleFrom(
            backgroundColor: cs.errorContainer,
            foregroundColor: cs.onErrorContainer,
            minimumSize: const Size.fromHeight(48),
          ),
        ),
    ],
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Symbols.info, size: 19),
      const SizedBox(width: 12),
      Expanded(child: Text(message, style: const TextStyle(fontSize: 12, height: 1.45))),
    ]),
  );
}
