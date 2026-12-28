import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../ble/ultra_ble_service.dart';
import '../integrations/health_storage.dart';
import '../integrations/weather_service.dart';
import '../protocol/watch_models.dart';
import 'app_theme.dart';
import 'health_history_screen.dart';
import 'watchface_renderer.dart';

class DashboardTab extends StatefulWidget {
  final UltraBleService ble;
  final HealthStorageService storage;
  final VoidCallback onGoToConnect;
  final VoidCallback onGoToFaces;

  const DashboardTab({
    super.key,
    required this.ble,
    required this.storage,
    required this.onGoToConnect,
    required this.onGoToFaces,
  });

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  final OpenMeteoWeatherService _weather = OpenMeteoWeatherService();

  void _openHistory(HealthMetricKind metric) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HealthHistoryScreen(
          metric: metric,
          ble: widget.ble,
          storage: widget.storage,
        ),
      ),
    );
  }

  String _formatDuration(int totalMin) {
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  }

  String _todayLabel() {
    final now = DateTime.now();
    const weekdays = [
      'Segunda',
      'Terça',
      'Quarta',
      'Quinta',
      'Sexta',
      'Sábado',
      'Domingo',
    ];
    const months = [
      'jan',
      'fev',
      'mar',
      'abr',
      'mai',
      'jun',
      'jul',
      'ago',
      'set',
      'out',
      'nov',
      'dez',
    ];
    return '${weekdays[now.weekday - 1]}, ${now.day} de ${months[now.month - 1]}';
  }

  Future<void> _showAutoWeatherDialog() async {
    final savedCity = await _weather.loadSavedCity();
    if (!mounted) return;
    final ctrl = TextEditingController(text: savedCity);
    final city = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clima no relógio'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Cidade',
            hintText: 'Ex.: São Paulo, Curitiba, Lisboa...',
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
            child: const Text('Atualizar'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (city == null || city.isEmpty) return;
    try {
      final fetched = await widget.ble.syncAutoWeather(
        cityOverride: city,
        force: true,
      );
      if (mounted && fetched != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${fetched.cityName}: ${fetched.currentTempC}°C + 7 dias enviados.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível atualizar o clima: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final ble = widget.ble;
    final storage = widget.storage;
    final battery = ble.battery;
    final activity = ble.activity;
    final latestSleep =
        ble.sleepRecords.isNotEmpty ? ble.sleepRecords.first : null;
    final steps = activity?.steps ?? 0;
    final goal = storage.stepGoal;
    final mac = ble.connectedDevice?.remoteId.str ?? '';
    final alias = mac.isNotEmpty ? storage.aliasFor(mac) : '';
    final watchName = ble.isConnected
        ? (alias.isNotEmpty
            ? alias
            : (ble.connectedDevice?.platformName.isNotEmpty == true
                ? ble.connectedDevice!.platformName
                : 'Ultra5'))
        : 'Ultra5';

    final lastWx = ble.lastWeather;

    return RefreshIndicator(
      onRefresh: () async {
        if (ble.isConnected) await ble.syncAll();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
        children: [
          // Cabeçalho limpo de data + status
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _todayLabel(),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        ble.isConnected ? watchName : 'Conecte seu relógio',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!ble.isConnected)
                  FilledButton(
                    onPressed: widget.onGoToConnect,
                    child: const Text('Conectar'),
                  )
                else
                  FilledButton.tonalIcon(
                    onPressed: ble.isSyncing ? null : () => ble.syncAll(),
                    icon: ble.isSyncing
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync_rounded, size: 17),
                    label: Text(ble.isSyncing ? 'Lendo...' : 'Sincronizar'),
                  ),
              ],
            ),
          ),

          // Hero Card: Anel de Atividade
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.35),
                radius: 0.95,
                colors: [
                  p.accent.withValues(alpha: p.isDark ? 0.14 : 0.08),
                  p.surface,
                ],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: p.border),
            ),
            child: Column(
              children: [
                InkWell(
                  onTap: () => _openHistory(HealthMetricKind.steps),
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: _ActivityRingHero(
                      steps: steps,
                      goal: goal,
                      hasData: activity != null,
                      calories: activity?.caloriesKcal,
                      distanceKm: activity?.distanceKm,
                    ),
                  ),
                ),
                if (ble.isConnected) ...[
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _CircularQuickAction(
                        icon: Icons.wb_sunny_rounded,
                        color: const Color(0xFFD97706),
                        label: ble.isSyncingWeather
                            ? 'Clima...'
                            : (lastWx != null
                                ? '${lastWx.currentTempC}°C'
                                : 'Clima'),
                        onTap: ble.isSyncingWeather
                            ? null
                            : _showAutoWeatherDialog,
                      ),
                      _CircularQuickAction(
                        icon: ble.isFindingWatch
                            ? Icons.notifications_off_rounded
                            : Icons.vibration_rounded,
                        color: const Color(0xFF0284C7),
                        label: ble.isFindingWatch ? 'Parar' : 'Achar',
                        onTap: () => ble.toggleFindWatch(),
                      ),
                      _CircularQuickAction(
                        icon: Icons.schedule_rounded,
                        color: const Color(0xFF16A34A),
                        label: 'Hora',
                        onTap: () async {
                          await ble.syncTimeNow();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Hora atualizada no relógio.'),
                              ),
                            );
                          }
                        },
                      ),
                      _CircularQuickAction(
                        icon: Icons.watch_rounded,
                        color: p.accent,
                        label: 'Faces',
                        onTap: widget.onGoToFaces,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Sinais vitais: Batimentos + Bateria + SpO2 + Pressão
          Row(
            children: [
              Expanded(
                child: _VitalCard(
                  icon: Icons.favorite_rounded,
                  accent: const Color(0xFFE11D48),
                  label: 'Batimentos',
                  value: ble.latestHeartRate != null
                      ? '${ble.latestHeartRate}'
                      : '—',
                  unit: 'bpm',
                  onTap: () => _openHistory(HealthMetricKind.heartRate),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _VitalCard(
                  icon: battery?.isCharging == true
                      ? Icons.battery_charging_full_rounded
                      : Icons.battery_full_rounded,
                  accent: const Color(0xFF16A34A),
                  label: battery?.isCharging == true ? 'Carregando' : 'Bateria',
                  value: battery != null ? '${battery.levelPercent}' : '—',
                  unit: '%',
                  progress: battery != null
                      ? (battery.levelPercent / 100.0).clamp(0.0, 1.0)
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _VitalCard(
                  icon: Icons.water_drop_rounded,
                  accent: const Color(0xFF0284C7),
                  label: 'Oxigênio (SpO2)',
                  value: ble.latestSpo2 != null ? '${ble.latestSpo2}' : '—',
                  unit: '%',
                  progress: ble.latestSpo2 != null
                      ? (ble.latestSpo2! / 100.0).clamp(0.0, 1.0)
                      : null,
                  onTap: () => _openHistory(HealthMetricKind.spo2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _VitalCard(
                  icon: Icons.monitor_heart_rounded,
                  accent: const Color(0xFF9333EA),
                  label: 'Pressão',
                  value: ble.latestBloodPressure != null
                      ? '${ble.latestBloodPressure!.systolic}/${ble.latestBloodPressure!.diastolic}'
                      : '—',
                  unit: 'mmHg',
                  onTap: () => _openHistory(HealthMetricKind.bloodPressure),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Atalho elegante para Galeria de Smartfaces
          InkWell(
            onTap: widget.onGoToFaces,
            borderRadius: BorderRadius.circular(22),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      size: 20,
                      color: p.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Galeria de Smartfaces',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          '${kWatchFaceCatalog.length} mostradores HD + Catálogo Ultra offline',
                          style: TextStyle(
                            fontSize: 12,
                            color: p.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: p.textMuted),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (ble.stepsBy30Min.isNotEmpty) ...[
            InkWell(
              onTap: () => _openHistory(HealthMetricKind.steps),
              borderRadius: BorderRadius.circular(24),
              child: _Steps30MinChartCard(slots: ble.stepsBy30Min),
            ),
            const SizedBox(height: 14),
          ],

          if (ble.heartRateBy30Min.any((v) => v > 0)) ...[
            InkWell(
              onTap: () => _openHistory(HealthMetricKind.heartRate),
              borderRadius: BorderRadius.circular(24),
              child: _HeartRate24hCard(slots: ble.heartRateBy30Min),
            ),
            const SizedBox(height: 14),
          ],

          InkWell(
            onTap: () => _openHistory(HealthMetricKind.sleep),
            borderRadius: BorderRadius.circular(24),
            child: _SleepCard(
              sleep: latestSleep,
              formatDuration: _formatDuration,
              totalRecords: ble.sleepRecords.length,
            ),
          ),

          if (storage.history.isNotEmpty) ...[
            const SizedBox(height: 14),
            _HistoryCard(records: storage.history, storage: storage),
          ],
        ],
      ),
    );
  }
}

class _ActivityRingHero extends StatelessWidget {
  final int steps;
  final int goal;
  final bool hasData;
  final double? calories;
  final double? distanceKm;

  const _ActivityRingHero({
    required this.steps,
    required this.goal,
    required this.hasData,
    this.calories,
    this.distanceKm,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final progress = goal > 0 ? (steps / goal).clamp(0.0, 1.0) : 0.0;
    final pct = (progress * 100).round();

    return Column(
      children: [
        SizedBox(
          width: 184,
          height: 184,
          child: CustomPaint(
            painter: _RingPainter(
              progress: progress,
              trackColor: p.isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : const Color(0xFFE2E8F0),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    hasData ? '$steps' : '—',
                    style: TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.4,
                      color: p.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'de $goal passos',
                    style: TextStyle(fontSize: 12, color: p.textMuted),
                  ),
                  if (hasData) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: p.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$pct%',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: p.accent,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _MiniStat(
              label: 'Distância',
              value: distanceKm != null
                  ? '${distanceKm!.toStringAsFixed(2)} km'
                  : '—',
            ),
            Container(
              width: 1,
              height: 24,
              margin: const EdgeInsets.symmetric(horizontal: 28),
              color: p.divider,
            ),
            _MiniStat(
              label: 'Calorias',
              value: calories != null
                  ? '${calories!.toStringAsFixed(0)} kcal'
                  : '—',
            ),
          ],
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;

  const _RingPainter({required this.progress, required this.trackColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 12;
    const stroke = 13.0;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    if (progress > 0) {
      final sweep = 2 * math.pi * progress;
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..shader = const SweepGradient(
            startAngle: -math.pi / 2,
            endAngle: 1.5 * math.pi,
            colors: [
              Color(0xFFFF6B00),
              Color(0xFFF59E0B),
              Color(0xFFFF6B00),
            ],
          ).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    } else {
      canvas.drawCircle(
        Offset(center.dx, center.dy - radius),
        stroke / 2,
        Paint()..color = const Color(0xFFFF6B00).withValues(alpha: 0.45),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.trackColor != trackColor;
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;

  const _MiniStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: p.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: p.textMuted),
        ),
      ],
    );
  }
}

class _CircularQuickAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback? onTap;

  const _CircularQuickAction({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: color.withValues(alpha: p.isDark ? 0.16 : 0.12),
                shape: BoxShape.circle,
                border: Border.all(color: color.withValues(alpha: 0.28)),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VitalCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String label;
  final String value;
  final String unit;
  final double? progress;
  final VoidCallback? onTap;

  const _VitalCard({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
    required this.unit,
    this.progress,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 16, color: accent),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: p.textSecondary,
                    ),
                  ),
                ),
                if (onTap != null)
                  Icon(Icons.chevron_right_rounded,
                      size: 16, color: p.textMuted),
              ],
            ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: p.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 4),
              Text(
                unit,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: p.textMuted,
                ),
              ),
            ],
          ),
          if (progress != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                color: accent,
                backgroundColor: p.divider,
              ),
            ),
          ],
        ],
      ),
    ),
    );
  }
}

class _SleepCard extends StatelessWidget {
  final SleepRecord? sleep;
  final String Function(int) formatDuration;
  final int totalRecords;

  const _SleepCard({
    required this.sleep,
    required this.formatDuration,
    required this.totalRecords,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = sleep;
    final total = s?.totalMinutes ?? 0;
    final deepFrac = total > 0 ? (s!.deepMinutes / total) : 0.0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.bedtime_rounded,
                  color: Color(0xFF6366F1),
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Sono',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const Spacer(),
              if (totalRecords > 0)
                Text(
                  '$totalRecords noite(s)',
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (s == null)
            Text(
              'Durma com o relógio no pulso e sincronize pela manhã para acompanhar sono profundo e leve.',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: p.textMuted,
              ),
            )
          else ...[
            Text(
              formatDuration(s.totalMinutes),
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                color: p.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 10,
                child: Row(
                  children: [
                    Expanded(
                      flex: (deepFrac * 100).round().clamp(1, 99),
                      child: Container(color: const Color(0xFF6366F1)),
                    ),
                    Expanded(
                      flex: ((1 - deepFrac) * 100).round().clamp(1, 99),
                      child: Container(color: const Color(0xFFA5B4FC)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Profundo: ${formatDuration(s.deepMinutes)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF6366F1),
                  ),
                ),
                Text(
                  'Leve: ${formatDuration(s.lightMinutes)}',
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Steps30MinChartCard extends StatelessWidget {
  final List<int> slots;

  const _Steps30MinChartCard({required this.slots});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final maxVal = slots.fold<int>(1, (m, v) => v > m ? v : m);
    final total = slots.fold<int>(0, (s, v) => s + v);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Atividade ao longo do dia',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              Text(
                '$total passos',
                style: TextStyle(
                  fontSize: 12,
                  color: p.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 68,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final v in slots)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 0.8),
                      child: Container(
                        height: v == 0 ? 3 : (v / maxVal * 64).clamp(5, 64),
                        decoration: BoxDecoration(
                          color: v == 0 ? p.divider : p.accent,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final t in ['00h', '06h', '12h', '18h', '24h'])
                Text(t, style: TextStyle(fontSize: 10.5, color: p.textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeartRate24hCard extends StatelessWidget {
  final List<int> slots;

  const _HeartRate24hCard({required this.slots});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final valid = slots.where((v) => v > 0).toList();
    final minHr = valid.reduce((a, b) => a < b ? a : b);
    final maxHr = valid.reduce((a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Frequência cardíaca 24h',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              Text(
                '$minHr–$maxHr bpm',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFE11D48),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final v in slots)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 0.8),
                      child: Container(
                        height: v == 0
                            ? 3
                            : ((v / (maxHr < 100 ? 100 : maxHr)) * 60)
                                .clamp(6, 60),
                        decoration: BoxDecoration(
                          color: v == 0 ? p.divider : const Color(0xFFE11D48),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final t in ['00h', '06h', '12h', '18h', '24h'])
                Text(t, style: TextStyle(fontSize: 10.5, color: p.textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final List<DailyHealthRecord> records;
  final HealthStorageService storage;

  const _HistoryCard({required this.records, required this.storage});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final recent = records.take(7).toList();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Histórico recente',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < recent.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${recent[i].dateKey}${storage.aliasFor(recent[i].deviceMac).isNotEmpty ? ' • ${storage.aliasFor(recent[i].deviceMac)}' : ''}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: p.textPrimary,
                    ),
                  ),
                  Text(
                    '${recent[i].steps} passos • ${recent[i].sleepTotalMinutes}m sono',
                    style: TextStyle(
                      fontSize: 12,
                      color: p.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            if (i < recent.length - 1) Divider(height: 1, color: p.divider),
          ],
        ],
      ),
    );
  }
}
