import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../backend/api.dart';
import '../../../core/config/config.dart';
import '../../../core/config/proxy_config.dart';
import '../../../core/storage/token_storage.dart';
import '../../../main.dart' show api;

/// User-visible connectivity information using existing session state only.
/// No extra reachability probes, geo-IP services, DNS lookups or VPN scans.
class NebulaConnectionScreen extends StatefulWidget {
  const NebulaConnectionScreen({super.key});

  @override
  State<NebulaConnectionScreen> createState() => _NebulaConnectionScreenState();
}

class _NebulaConnectionScreenState extends State<NebulaConnectionScreen> {
  late Future<({String endpoint, String proxy, bool signedIn})> _configuration;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() => _configuration = _readConfiguration();

  Future<({String endpoint, String proxy, bool signedIn})> _readConfiguration() async {
    final endpoint = await ServerConfig.loadEndpoint();
    final proxy = await ProxyConfig.load();
    final account = await TokenStorage.getActiveAccountId();
    return (
      endpoint: '${endpoint.host}:${endpoint.port}',
      proxy: proxy.isEnabled ? proxy.type.name : 'системная сеть',
      signedIn: account != null,
    );
  }

  String _stateLabel(SessionState state) => switch (state) {
    SessionState.disconnected => 'Нет соединения',
    SessionState.connecting => 'Подключение',
    SessionState.connected => 'TLS-соединение',
    SessionState.online => 'Онлайн',
  };

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Состояние соединения')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          StreamBuilder<SessionState>(
            stream: api.stateStream,
            initialData: api.state,
            builder: (context, snapshot) {
              final state = snapshot.data ?? SessionState.disconnected;
              return Card(
                child: ListTile(
                  leading: Icon(state == SessionState.online
                      ? Symbols.check_circle : Symbols.wifi_off,
                    color: state == SessionState.online ? color.primary : color.error),
                  title: Text(_stateLabel(state)),
                  subtitle: const Text('Статус берётся из действующей сессии libenet_pulse'),
                ),
              );
            },
          ),
          FutureBuilder<({String endpoint, String proxy, bool signedIn})>(
            future: _configuration,
            builder: (context, snapshot) {
              final c = snapshot.data;
              if (snapshot.hasError) {
                return const ListTile(title: Text('Не удалось прочитать конфигурацию'));
              }
              if (c == null) return const LinearProgressIndicator();
              return Card(
                child: Column(children: [
                  ListTile(leading: const Icon(Symbols.dns),
                    title: const Text('Сервер MAX'), subtitle: Text(c.endpoint)),
                  ListTile(leading: const Icon(Symbols.vpn_lock),
                    title: const Text('Маршрутизация'), subtitle: Text(c.proxy)),
                  ListTile(leading: const Icon(Symbols.person),
                    title: const Text('Локальная сессия'),
                    subtitle: Text(c.signedIn ? 'Аккаунт выбран' : 'Нет выбранного аккаунта')),
                ]),
              );
            },
          ),
          const SizedBox(height: 10),
          const Text('Здесь нет проверки VPN, настоящего IP или доступности '
            'Telegram и сторонних сайтов. Ошибка VPN-маршрута и отказ MAX '
            'по выходному IP — разные причины недоступности.'),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () { api.wakeUp(); setState(_refresh); },
            icon: const Icon(Symbols.refresh),
            label: const Text('Проверить текущую сессию'),
          ),
        ],
      ),
    );
  }
}
