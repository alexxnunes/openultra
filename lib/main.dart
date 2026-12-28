import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'ble/ultra_ble_service.dart';
import 'integrations/health_storage.dart';
import 'integrations/webhook_sync.dart';
import 'integrations/wellness_storage.dart';
import 'ui/app_theme.dart';
import 'ui/connect_tab.dart';
import 'ui/dashboard_tab.dart';
import 'ui/settings_tab.dart';
import 'ui/smartface_tab.dart';
import 'ui/wellness_tab.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OpenUltraApp());
}

class OpenUltraApp extends StatefulWidget {
  const OpenUltraApp({super.key});

  @override
  State<OpenUltraApp> createState() => _OpenUltraAppState();
}

class _OpenUltraAppState extends State<OpenUltraApp>
    with WidgetsBindingObserver {
  final HealthStorageService _storage = HealthStorageService();
  final WellnessStorageService _wellness = WellnessStorageService();
  late final UltraBleService _ble = UltraBleService(storage: _storage);
  final WebhookSyncService _webhookSync = WebhookSyncService();
  Timer? _syncPeriodicTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ble.onHealthDataUpdated = (snapshot) {
      _webhookSync.scheduleAutoSync(snapshot, profile: _storage.physicalProfile);
    };
    _initServices();
  }

  Future<void> _initServices() async {
    await _storage.load();
    await _wellness.load();
    await _webhookSync.loadConfig();
    if (_webhookSync.isConfigured &&
        _webhookSync.autoSyncEnabled &&
        _webhookSync.pendingCount > 0) {
      unawaited(_webhookSync.flushQueue());
    }
    _syncPeriodicTimer?.cancel();
    _syncPeriodicTimer = Timer.periodic(const Duration(minutes: 15), (_) {
      if (!_webhookSync.isConfigured || !_webhookSync.autoSyncEnabled) return;
      if (_ble.isConnected) {
        _webhookSync.scheduleAutoSync(
          _ble.buildSnapshot(),
          profile: _storage.physicalProfile,
          debounce: const Duration(seconds: 2),
        );
      } else if (_webhookSync.pendingCount > 0) {
        unawaited(_webhookSync.flushQueue());
      }
    });
    await _ble.tryAutoReconnect();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _webhookSync.isConfigured &&
        _webhookSync.autoSyncEnabled) {
      if (_webhookSync.pendingCount > 0) {
        unawaited(_webhookSync.flushQueue());
      } else if (_ble.isConnected) {
        _webhookSync.scheduleAutoSync(
          _ble.buildSnapshot(),
          profile: _storage.physicalProfile,
          debounce: const Duration(seconds: 3),
        );
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _syncPeriodicTimer?.cancel();
    _ble.dispose();
    _webhookSync.dispose();
    _storage.dispose();
    _wellness.dispose();
    super.dispose();
  }

  ThemeMode _resolveThemeMode(String pref) {
    switch (pref) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _storage,
      builder: (context, _) {
        return MaterialApp(
          title: 'Open Ultra',
          debugShowCheckedModeBanner: false,
          theme: AppPalette.buildLightTheme(),
          darkTheme: AppPalette.buildDarkTheme(),
          themeMode: _resolveThemeMode(_storage.themeModePref),
          home: _HomeShell(
            ble: _ble,
            webhookSync: _webhookSync,
            storage: _storage,
            wellness: _wellness,
          ),
        );
      },
    );
  }
}

class _HomeShell extends StatefulWidget {
  final UltraBleService ble;
  final WebhookSyncService webhookSync;
  final HealthStorageService storage;
  final WellnessStorageService wellness;

  const _HomeShell({
    required this.ble,
    required this.webhookSync,
    required this.storage,
    required this.wellness,
  });

  @override
  State<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<_HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.ble,
        widget.webhookSync,
        widget.storage,
        widget.wellness,
      ]),
      builder: (context, _) {
        final pages = [
          DashboardTab(
            ble: widget.ble,
            storage: widget.storage,
            onGoToConnect: () => setState(() => _index = 3),
            onGoToFaces: () => setState(() => _index = 1),
          ),
          SmartfaceTab(
            ble: widget.ble,
            stepGoal: widget.storage.stepGoal,
          ),
          WellnessTab(
            ble: widget.ble,
            healthStorage: widget.storage,
            wellness: widget.wellness,
          ),
          ConnectTab(ble: widget.ble, storage: widget.storage),
          SettingsTab(
            ble: widget.ble,
            webhookSync: widget.webhookSync,
            storage: widget.storage,
          ),
        ];

        const titles = [
          'Open Ultra',
          'Smartfaces',
          'Bem-Estar',
          'Relógio',
          'Ajustes',
        ];

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Text(
                  titles[_index],
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 21,
                    letterSpacing: -0.4,
                  ),
                ),
                const Spacer(),
                _StatusPill(
                  connected: widget.ble.isConnected,
                  battery: widget.ble.battery?.levelPercent,
                  onTap: () => setState(() => _index = 3),
                ),
              ],
            ),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: IndexedStack(index: _index, children: pages),
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.bolt_outlined),
                selectedIcon: Icon(Icons.bolt_rounded),
                label: 'Hoje',
              ),
              NavigationDestination(
                icon: Icon(Icons.watch_outlined),
                selectedIcon: Icon(Icons.watch_rounded),
                label: 'Faces',
              ),
              NavigationDestination(
                icon: Icon(Icons.spa_outlined),
                selectedIcon: Icon(Icons.spa_rounded),
                label: 'Bem-Estar',
              ),
              NavigationDestination(
                icon: Icon(Icons.bluetooth_outlined),
                selectedIcon: Icon(Icons.bluetooth_connected_rounded),
                label: 'Relógio',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_outlined),
                selectedIcon: Icon(Icons.tune_rounded),
                label: 'Ajustes',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatusPill extends StatelessWidget {
  final bool connected;
  final int? battery;
  final VoidCallback onTap;

  const _StatusPill({
    required this.connected,
    required this.battery,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final dotColor =
        connected ? const Color(0xFF22C55E) : const Color(0xFF64748B);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              connected
                  ? (battery != null ? '$battery%' : 'Conectado')
                  : 'Desconectado',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
