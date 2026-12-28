import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:material_ui/material_ui.dart';

import '../ble/ultra_ble_service.dart';
import '../integrations/health_storage.dart';
import '../platform/android_bridge.dart';
import '../protocol/watch_models.dart';
import 'app_theme.dart';
import 'watchface_renderer.dart';

class ConnectTab extends StatefulWidget {
  final UltraBleService ble;
  final HealthStorageService storage;

  const ConnectTab({
    super.key,
    required this.ble,
    required this.storage,
  });

  @override
  State<ConnectTab> createState() => _ConnectTabState();
}

class _ConnectTabState extends State<ConnectTab> {
  bool _notifAccessGranted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.ble.refreshBondedDevices();
      _refreshNotifPermission();
    });
  }

  Future<void> _refreshNotifPermission() async {
    final granted = await AndroidNativeBridge.isNotificationAccessGranted();
    if (mounted) setState(() => _notifAccessGranted = granted);
  }

  bool _isWatchCandidate(String name) {
    final lower = name.toLowerCase();
    return lower.contains('ultra') ||
        lower.contains('watch') ||
        lower.contains('fap') ||
        lower.contains('nj') ||
        lower.contains('band');
  }

  String _displayNameFor(BluetoothDevice d) {
    final alias = widget.storage.aliasFor(d.remoteId.str);
    if (alias.isNotEmpty) return alias;
    if (d.platformName.isNotEmpty) return d.platformName;
    return 'Relógio BLE';
  }

  Future<void> _renameCurrentWatch() async {
    final device = widget.ble.connectedDevice;
    if (device == null) return;
    final mac = device.remoteId.str;
    final ctrl = TextEditingController(
      text: widget.storage.aliasFor(mac).isNotEmpty
          ? widget.storage.aliasFor(mac)
          : device.platformName,
    );
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apelido do relógio'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Ex.: Meu Ultra5, Ultra5 Esposa',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (newName != null) {
      await widget.storage.setDeviceAlias(mac, newName);
    }
  }

  Future<void> _editAlarm(WatchAlarm alarm) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: alarm.hour, minute: alarm.minute),
    );
    if (picked == null) return;
    final updated = widget.ble.alarms
        .map(
          (a) => a.slot == alarm.slot
              ? a.copyWith(
                  enabled: true,
                  hour: picked.hour,
                  minute: picked.minute,
                )
              : a,
        )
        .toList();
    await widget.ble.saveAlarms(updated);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final ble = widget.ble;
    final connectedDevice = ble.connectedDevice;
    final battery = ble.battery;
    final now = DateTime.now();

    final seenIds = <String>{};
    final watchDevices = <BluetoothDevice>[];
    final otherBonded = <BluetoothDevice>[];

    for (final d in ble.systemDevices) {
      if (seenIds.add(d.remoteId.str)) {
        watchDevices.add(d);
      }
    }
    for (final d in ble.bondedDevices) {
      if (!seenIds.add(d.remoteId.str)) continue;
      final hasAlias = widget.storage.aliasFor(d.remoteId.str).isNotEmpty;
      if (hasAlias || _isWatchCandidate(d.platformName)) {
        watchDevices.add(d);
      } else {
        otherBonded.add(d);
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        // Card principal do relógio ativo
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: ble.isConnected
                  ? [
                      p.accent.withValues(alpha: p.isDark ? 0.14 : 0.08),
                      p.surface,
                    ]
                  : [p.surface, p.surfaceSubtle],
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: ble.isConnected
                  ? p.accent.withValues(alpha: 0.35)
                  : p.border,
            ),
          ),
          child: Row(
            children: [
              Opacity(
                opacity: ble.isConnected ? 1.0 : 0.55,
                child: UltraWatchBezel(
                  width: 82,
                  height: 100,
                  spec: kWatchFaceCatalog[0],
                  now: now,
                  liveSteps: ble.activity?.steps,
                  liveHr: ble.activity?.heartRateBpm,
                  liveCal: ble.activity?.caloriesKcal.round(),
                  liveBattery: battery?.levelPercent,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            connectedDevice != null
                                ? _displayNameFor(connectedDevice)
                                : 'Nenhum relógio ativo',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        if (connectedDevice != null) ...[
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'Renomear relógio',
                            visualDensity: VisualDensity.compact,
                            onPressed: _renameCurrentWatch,
                            icon: Icon(
                              Icons.edit_outlined,
                              size: 16,
                              color: p.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: ble.isConnected
                                ? const Color(0xFF16A34A)
                                : const Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          ble.isConnected
                              ? (battery != null
                                  ? 'Conectado • ${battery.levelPercent}% bateria'
                                  : 'Conectado')
                              : 'Desconectado',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (ble.isConnected)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _MiniActionPill(
                            icon: ble.isFindingWatch
                                ? Icons.notifications_off_outlined
                                : Icons.vibration_rounded,
                            label: ble.isFindingWatch ? 'Parar' : 'Achar',
                            onTap: () => ble.toggleFindWatch(),
                          ),
                          _MiniActionPill(
                            icon: Icons.schedule_rounded,
                            label: 'Hora',
                            onTap: () async {
                              await ble.syncTimeNow();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Hora sincronizada.'),
                                  ),
                                );
                              }
                            },
                          ),
                          _MiniActionPill(
                            icon: Icons.link_off_rounded,
                            label: 'Sair',
                            destructive: true,
                            onTap: () => ble.disconnect(),
                          ),
                        ],
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: ble.isScanning
                              ? () => ble.stopScan()
                              : () => ble.startScan(),
                          icon: ble.isScanning
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.radar_rounded, size: 18),
                          label: Text(
                            ble.isScanning
                                ? 'Procurando...'
                                : 'Buscar relógios',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),

        if (ble.lastError != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.errorBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.errorBorder),
            ),
            child: Text(
              ble.lastError!,
              style: TextStyle(color: p.errorText, fontSize: 12.5),
            ),
          ),
        ],

        if (ble.isConnected && ble.alarms.isNotEmpty) ...[
          const SizedBox(height: 22),
          const _GroupTitle('Alarmes no relógio'),
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: p.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < ble.alarms.length; i++) ...[
                  _AlarmTile(
                    alarm: ble.alarms[i],
                    onTap: () => _editAlarm(ble.alarms[i]),
                    onToggle: (enabled) async {
                      final updated = ble.alarms
                          .map(
                            (a) => a.slot == ble.alarms[i].slot
                                ? a.copyWith(enabled: enabled)
                                : a,
                          )
                          .toList();
                      await ble.saveAlarms(updated);
                    },
                  ),
                  if (i < ble.alarms.length - 1)
                    Divider(height: 1, indent: 16, endIndent: 16, color: p.divider),
                ],
              ],
            ),
          ),
        ],

        // Preferências no relógio (24h/12h, km/mi, °C/°F)
        const SizedBox(height: 22),
        const _GroupTitle('Preferências no relógio'),
        _WatchPrefsCard(
          prefs: widget.storage.watchPreferences,
          onChanged: (next) async {
            await ble.applyWatchPreferences(next);
            if (context.mounted && ble.isConnected) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Preferências enviadas ao relógio.'),
                ),
              );
            }
          },
        ),

        // Notificações de apps (WhatsApp, Ligações, SMS, Telegram...)
        const SizedBox(height: 22),
        const _GroupTitle('Notificações no relógio'),
        _NotificationsCard(
          prefs: widget.storage.notificationPreferences,
          isConnected: ble.isConnected,
          isAndroid: AndroidNativeBridge.isAndroid,
          accessGranted: _notifAccessGranted,
          onRequestAccess: () async {
            await AndroidNativeBridge.openNotificationAccessSettings();
            await Future<void>.delayed(const Duration(seconds: 1));
            await _refreshNotifPermission();
          },
          onChanged: (next) => ble.applyNotificationPreferences(next),
          onSendTest: () async {
            await ble.sendTestNotification();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Alerta de teste enviado ao Ultra5.'),
                ),
              );
            }
          },
        ),

        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const _GroupTitle('Seus relógios'),
            TextButton.icon(
              onPressed: ble.isScanning
                  ? () => ble.stopScan()
                  : () => ble.startScan(),
              icon: Icon(
                ble.isScanning ? Icons.stop_rounded : Icons.refresh_rounded,
                size: 16,
              ),
              label: Text(ble.isScanning ? 'Parar' : 'Buscar novos'),
            ),
          ],
        ),

        if (watchDevices.isEmpty && ble.scanResults.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: p.border),
            ),
            child: Text(
              ble.isScanning
                  ? 'Procurando relógios Ultra5 próximos...'
                  : 'Toque em "Buscar novos" para localizar seu Ultra5 ou Ultra5 Pro por perto.',
              style: TextStyle(fontSize: 13, color: p.textMuted),
            ),
          )
        else ...[
          if (watchDevices.isNotEmpty)
            Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < watchDevices.length; i++) ...[
                    _WatchDeviceRow(
                      name: _displayNameFor(watchDevices[i]),
                      subtitle: ble.connectedDevice?.remoteId ==
                              watchDevices[i].remoteId
                          ? 'Conectado agora'
                          : 'Pareado neste celular',
                      isActive: ble.connectedDevice?.remoteId ==
                          watchDevices[i].remoteId,
                      isConnecting: ble.isConnecting,
                      onConnect: () => ble.connect(watchDevices[i]),
                    ),
                    if (i < watchDevices.length - 1)
                      Divider(
                        height: 1,
                        indent: 62,
                        endIndent: 16,
                        color: p.divider,
                      ),
                  ],
                ],
              ),
            ),
          if (ble.scanResults.isNotEmpty) ...[
            const SizedBox(height: 18),
            const _GroupTitle('Encontrados por perto'),
            Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < ble.scanResults.length; i++) ...[
                    _WatchDeviceRow(
                      name: ble.scanResults[i].device.platformName.isNotEmpty
                          ? ble.scanResults[i].device.platformName
                          : (ble.scanResults[i].advertisementData.advName
                                  .isNotEmpty
                              ? ble.scanResults[i].advertisementData.advName
                              : 'Relógio BLE'),
                      subtitle: 'Sinal próximo',
                      isActive: ble.connectedDevice?.remoteId ==
                          ble.scanResults[i].device.remoteId,
                      isConnecting: ble.isConnecting,
                      onConnect: () => ble.connect(ble.scanResults[i].device),
                    ),
                    if (i < ble.scanResults.length - 1)
                      Divider(
                        height: 1,
                        indent: 62,
                        endIndent: 16,
                        color: p.divider,
                      ),
                  ],
                ],
              ),
            ),
          ],
        ],

        if (otherBonded.isNotEmpty) ...[
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.border),
            ),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                title: Text(
                  'Outros dispositivos Bluetooth (${otherBonded.length})',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: p.textSecondary,
                  ),
                ),
                children: [
                  for (final d in otherBonded)
                    _WatchDeviceRow(
                      name: d.platformName.isNotEmpty ? d.platformName : 'Sem nome',
                      subtitle: 'Pareado no Android',
                      isActive: ble.connectedDevice?.remoteId == d.remoteId,
                      isConnecting: ble.isConnecting,
                      onConnect: () => ble.connect(d),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _GroupTitle extends StatelessWidget {
  final String text;
  const _GroupTitle(this.text);

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
          color: p.textMuted,
        ),
      ),
    );
  }
}

class _MiniActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool destructive;
  final VoidCallback onTap;

  const _MiniActionPill({
    required this.icon,
    required this.label,
    this.destructive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final fg = destructive ? p.errorText : p.textPrimary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: destructive ? p.errorBg : p.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AlarmTile extends StatelessWidget {
  final WatchAlarm alarm;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  const _AlarmTile({
    required this.alarm,
    required this.onTap,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alarm.formattedTime,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: alarm.enabled ? p.textPrimary : p.textMuted,
                    ),
                  ),
                  Text(
                    'Toque para alterar o horário',
                    style: TextStyle(fontSize: 11.5, color: p.textMuted),
                  ),
                ],
              ),
            ),
            Switch(value: alarm.enabled, onChanged: onToggle),
          ],
        ),
      ),
    );
  }
}

class _WatchPrefsCard extends StatelessWidget {
  final WatchPreferences prefs;
  final ValueChanged<WatchPreferences> onChanged;

  const _WatchPrefsCard({
    required this.prefs,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          _PrefToggleRow(
            icon: Icons.schedule_rounded,
            color: const Color(0xFF0284C7),
            title: 'Relógio em 24 horas',
            subtitle: prefs.is24Hour ? 'Ex.: 21:30' : 'Ex.: 9:30 PM',
            value: prefs.is24Hour,
            onChanged: (v) => onChanged(prefs.copyWith(is24Hour: v)),
          ),
          Divider(height: 1, indent: 62, endIndent: 14, color: p.divider),
          _PrefToggleRow(
            icon: Icons.straighten_rounded,
            color: const Color(0xFF16A34A),
            title: 'Distância em quilômetros',
            subtitle: prefs.useMetricKm ? 'Sistema métrico (km)' : 'Milhas (mi)',
            value: prefs.useMetricKm,
            onChanged: (v) => onChanged(prefs.copyWith(useMetricKm: v)),
          ),
          Divider(height: 1, indent: 62, endIndent: 14, color: p.divider),
          _PrefToggleRow(
            icon: Icons.thermostat_rounded,
            color: const Color(0xFFD97706),
            title: 'Temperatura em Celsius (°C)',
            subtitle: prefs.useCelsius ? 'Graus Celsius (°C)' : 'Fahrenheit (°F)',
            value: prefs.useCelsius,
            onChanged: (v) => onChanged(prefs.copyWith(useCelsius: v)),
          ),
        ],
      ),
    );
  }
}

class _PrefToggleRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _PrefToggleRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _NotificationsCard extends StatelessWidget {
  final NotificationPreferences prefs;
  final bool isConnected;
  final bool isAndroid;
  final bool accessGranted;
  final VoidCallback onRequestAccess;
  final ValueChanged<NotificationPreferences> onChanged;
  final VoidCallback onSendTest;

  const _NotificationsCard({
    required this.prefs,
    required this.isConnected,
    required this.isAndroid,
    required this.accessGranted,
    required this.onRequestAccess,
    required this.onChanged,
    required this.onSendTest,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.notifications_active_rounded,
                  size: 19,
                  color: p.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Alertas de aplicativos',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      prefs.enabled
                          ? 'Encaminhando para o Ultra5'
                          : 'Desativado',
                      style: TextStyle(fontSize: 12, color: p.textMuted),
                    ),
                  ],
                ),
              ),
              Switch(
                value: prefs.enabled,
                onChanged: (v) => onChanged(prefs.copyWith(enabled: v)),
              ),
            ],
          ),
          if (prefs.enabled) ...[
            if (isAndroid && !accessGranted) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Autorize "Open Ultra Alertas" no Android para ler WhatsApp, SMS e chamadas.',
                        style: TextStyle(fontSize: 12, color: p.textPrimary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: onRequestAccess,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      child: const Text('Autorizar',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  label: const Text('WhatsApp'),
                  selected: prefs.whatsapp,
                  onSelected: (v) => onChanged(prefs.copyWith(whatsapp: v)),
                ),
                FilterChip(
                  label: const Text('Ligações'),
                  selected: prefs.calls,
                  onSelected: (v) => onChanged(prefs.copyWith(calls: v)),
                ),
                FilterChip(
                  label: const Text('SMS'),
                  selected: prefs.sms,
                  onSelected: (v) => onChanged(prefs.copyWith(sms: v)),
                ),
                FilterChip(
                  label: const Text('Telegram'),
                  selected: prefs.telegram,
                  onSelected: (v) => onChanged(prefs.copyWith(telegram: v)),
                ),
                FilterChip(
                  label: const Text('Instagram'),
                  selected: prefs.instagram,
                  onSelected: (v) => onChanged(prefs.copyWith(instagram: v)),
                ),
                FilterChip(
                  label: const Text('E-mail'),
                  selected: prefs.email,
                  onSelected: (v) => onChanged(prefs.copyWith(email: v)),
                ),
                FilterChip(
                  label: const Text('Outros'),
                  selected: prefs.otherApps,
                  onSelected: (v) => onChanged(prefs.copyWith(otherApps: v)),
                ),
              ],
            ),
            if (isConnected) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onSendTest,
                  icon: const Icon(Icons.send_rounded, size: 16),
                  label: const Text('Testar alerta no relógio'),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _WatchDeviceRow extends StatelessWidget {
  final String name;
  final String subtitle;
  final bool isActive;
  final bool isConnecting;
  final VoidCallback onConnect;

  const _WatchDeviceRow({
    required this.name,
    required this.subtitle,
    required this.isActive,
    required this.isConnecting,
    required this.onConnect,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isActive
                  ? const Color(0xFF16A34A).withValues(alpha: 0.14)
                  : p.surfaceAlt,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.watch_rounded,
              size: 20,
              color: isActive ? const Color(0xFF16A34A) : p.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (isActive)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF16A34A).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'Ativo',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF16A34A),
                ),
              ),
            )
          else
            FilledButton.tonal(
              onPressed: isConnecting ? null : onConnect,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
              ),
              child: Text(
                isConnecting ? '...' : 'Conectar',
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
        ],
      ),
    );
  }
}
