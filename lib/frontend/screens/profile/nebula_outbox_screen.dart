import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../backend/modules/outbox.dart';
import '../../../core/storage/app_database.dart';
import '../../../core/storage/token_storage.dart';

/// Inspection only: no content or tokens are uploaded to a diagnostics server.
/// Retry is explicit because a timed-out message may already have been accepted.
class NebulaOutboxScreen extends StatefulWidget {
  const NebulaOutboxScreen({super.key});

  @override
  State<NebulaOutboxScreen> createState() => _NebulaOutboxScreenState();
}

class _NebulaOutboxScreenState extends State<NebulaOutboxScreen> {
  late Future<List<Map<String, dynamic>>> _pending;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    _pending = _readPending();
  }

  Future<List<Map<String, dynamic>>> _readPending() async {
    final accountId = await TokenStorage.getActiveAccountId();
    if (accountId == null) return [];
    return AppDatabase.loadPendingMessages(accountId);
  }

  Future<void> _retry() async {
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Повторить отправку?'),
        content: const Text(
          'Если сервер получил сообщение, но подтверждение потерялось, '
          'повторная отправка может создать дубликат. '
          'Фоновая очередь при восстановлении связи продолжает работать автоматически.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(context, true),
            child: const Text('Повторить')),
        ],
      ),
    );
    if (agreed != true || !mounted) return;
    setState(() => _sending = true);
    try {
      await OutboxService.instance.flush();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось повторить отправку')),
        );
      }
    } finally {
      if (mounted) setState(() { _sending = false; _refresh(); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Очередь отправки')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _pending,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Не удалось прочитать очередь'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final messages = snapshot.data!;
          return RefreshIndicator(
            onRefresh: () async { setState(_refresh); await _pending; },
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Icon(Symbols.outbox, size: 44, color: cs.primary),
                const SizedBox(height: 8),
                Text('${messages.length} сообщений ожидают отправки',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                const Text('Тексты сообщений здесь скрыты. Очередь принадлежит текущему аккаунту. '
                  'При смене аккаунта список нужно обновить.'),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: messages.isEmpty || _sending ? null : _retry,
                  icon: const Icon(Symbols.refresh),
                  label: Text(_sending ? 'Отправка…' : 'Повторить вручную'),
                ),
                const SizedBox(height: 12),
                for (final (index, message) in messages.indexed)
                  ListTile(
                    leading: const Icon(Symbols.schedule_send),
                    title: Text('Сообщение ${index + 1}'),
                    subtitle: Text('Чат ${message['chat_id'] ?? '?'} · ожидает подтверждения'),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
