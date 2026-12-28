import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../ble/ultra_ble_service.dart';
import '../integrations/health_storage.dart';
import 'app_theme.dart';

enum HealthMetricKind {
  steps,
  heartRate,
  sleep,
  spo2,
  bloodPressure,
}

class HealthHistoryScreen extends StatefulWidget {
  final HealthMetricKind metric;
  final UltraBleService ble;
  final HealthStorageService storage;

  const HealthHistoryScreen({
    super.key,
    required this.metric,
    required this.ble,
    required this.storage,
  });

  @override
  State<HealthHistoryScreen> createState() => _HealthHistoryScreenState();
}

class _HealthHistoryScreenState extends State<HealthHistoryScreen> {
  int _granularity = 0; // 0 = Hora, 1 = Dia, 2 = Mês
  int _selectedDayIndex = 0;

  String get _title => switch (widget.metric) {
        HealthMetricKind.steps => 'Histórico de Passos',
        HealthMetricKind.heartRate => 'Batimentos Cardíacos',
        HealthMetricKind.sleep => 'Histórico de Sono',
        HealthMetricKind.spo2 => 'Oxigênio (SpO2)',
        HealthMetricKind.bloodPressure => 'Pressão Arterial',
      };

  String get _unit => switch (widget.metric) {
        HealthMetricKind.steps => 'passos',
        HealthMetricKind.heartRate => 'bpm',
        HealthMetricKind.sleep => 'min',
        HealthMetricKind.spo2 => '%',
        HealthMetricKind.bloodPressure => 'mmHg',
      };

  Color get _accent => switch (widget.metric) {
        HealthMetricKind.steps => const Color(0xFFFF6B00),
        HealthMetricKind.heartRate => const Color(0xFFE11D48),
        HealthMetricKind.sleep => const Color(0xFF6366F1),
        HealthMetricKind.spo2 => const Color(0xFF0284C7),
        HealthMetricKind.bloodPressure => const Color(0xFF9333EA),
      };

  IconData get _icon => switch (widget.metric) {
        HealthMetricKind.steps => Icons.directions_walk_rounded,
        HealthMetricKind.heartRate => Icons.favorite_rounded,
        HealthMetricKind.sleep => Icons.bedtime_rounded,
        HealthMetricKind.spo2 => Icons.water_drop_rounded,
        HealthMetricKind.bloodPressure => Icons.monitor_heart_rounded,
      };

  String _formatDuration(int totalMin) {
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  }

  String _formatDateBr(String dateKey) {
    final parts = dateKey.split('-');
    if (parts.length != 3) return dateKey;
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }

  String _formatMonthBr(String ym) {
    const months = [
      'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
      'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez',
    ];
    final parts = ym.split('-');
    if (parts.length != 2) return ym;
    final m = int.tryParse(parts[1]) ?? 1;
    return '${months[(m - 1).clamp(0, 11)]}/${parts[0]}';
  }

  String _slotTimeLabel(int slotIdx) {
    final totalMin = slotIdx * 30;
    final h = (totalMin ~/ 60).toString().padLeft(2, '0');
    final m = (totalMin % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Combina histórico salvo com dados ao vivo de hoje no BLE (mesmo antes de persistir).
  List<DailyHealthRecord> _buildCombinedRecords() {
    final list = List<DailyHealthRecord>.from(widget.storage.history);
    final now = DateTime.now();
    final todayKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final ble = widget.ble;
    final hasLive = ble.activity != null ||
        ble.stepsBy30Min.any((v) => v > 0) ||
        ble.heartRateBy30Min.any((v) => v > 0) ||
        ble.spo2By30Min.any((v) => v > 0) ||
        ble.bloodPressureBy30Min.any((e) => e.isValid) ||
        ble.sleepRecords.isNotEmpty;

    if (hasLive) {
      final idx = list.indexWhere((r) => r.dateKey == todayKey);
      final prev = idx >= 0 ? list[idx] : null;
      final sleep = ble.sleepRecords.isNotEmpty ? ble.sleepRecords.first : null;
      final liveRecord = DailyHealthRecord(
        dateKey: todayKey,
        deviceMac: ble.connectedDevice?.remoteId.str ?? prev?.deviceMac ?? '',
        steps: ble.activity?.steps ?? prev?.steps ?? 0,
        caloriesKcal: ble.activity?.caloriesKcal ?? prev?.caloriesKcal ?? 0,
        distanceKm: ble.activity?.distanceKm ?? prev?.distanceKm ?? 0,
        heartRateBpm: ble.latestHeartRate ?? prev?.heartRateBpm ?? 0,
        sleepTotalMinutes: sleep?.totalMinutes ?? prev?.sleepTotalMinutes ?? 0,
        sleepDeepMinutes: sleep?.deepMinutes ?? prev?.sleepDeepMinutes ?? 0,
        sleepLightMinutes: sleep?.lightMinutes ?? prev?.sleepLightMinutes ?? 0,
        batteryPercent: ble.battery?.levelPercent ?? prev?.batteryPercent,
        spo2Percent: ble.latestSpo2 ?? prev?.spo2Percent,
        bpSystolic: ble.latestBloodPressure?.systolic ?? prev?.bpSystolic,
        bpDiastolic: ble.latestBloodPressure?.diastolic ?? prev?.bpDiastolic,
        stepsBy30Min: ble.stepsBy30Min.isNotEmpty
            ? ble.stepsBy30Min
            : (prev?.stepsBy30Min ?? const []),
        heartRateBy30Min: ble.heartRateBy30Min.any((v) => v > 0)
            ? ble.heartRateBy30Min
            : (prev?.heartRateBy30Min ?? const []),
        spo2By30Min: ble.spo2By30Min.any((v) => v > 0)
            ? ble.spo2By30Min
            : (prev?.spo2By30Min ?? const []),
        bpSystolicBy30Min: ble.bloodPressureBy30Min.any((e) => e.isValid)
            ? ble.bloodPressureBy30Min.map((e) => e.isValid ? e.systolic : 0).toList()
            : (prev?.bpSystolicBy30Min ?? const []),
        bpDiastolicBy30Min: ble.bloodPressureBy30Min.any((e) => e.isValid)
            ? ble.bloodPressureBy30Min.map((e) => e.isValid ? e.diastolic : 0).toList()
            : (prev?.bpDiastolicBy30Min ?? const []),
        updatedAt: now,
      );
      if (idx >= 0) {
        list[idx] = liveRecord;
      } else {
        list.insert(0, liveRecord);
      }
    }
    list.sort((a, b) => b.dateKey.compareTo(a.dateKey));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final records = _buildCombinedRecords();
    final safeIdx = records.isEmpty
        ? 0
        : _selectedDayIndex.clamp(0, records.length - 1);

    return Scaffold(
      backgroundColor: p.scaffold,
      appBar: AppBar(
        backgroundColor: p.scaffold,
        elevation: 0,
        title: Row(
          children: [
            Icon(_icon, size: 20, color: _accent),
            const SizedBox(width: 8),
            Text(
              _title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Seletor Hora | Dia | Mês
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  _TabBtn(
                    label: 'Hora (24h)',
                    selected: _granularity == 0,
                    accent: _accent,
                    onTap: () => setState(() => _granularity = 0),
                  ),
                  _TabBtn(
                    label: 'Dia',
                    selected: _granularity == 1,
                    accent: _accent,
                    onTap: () => setState(() => _granularity = 1),
                  ),
                  _TabBtn(
                    label: 'Mês',
                    selected: _granularity == 2,
                    accent: _accent,
                    onTap: () => setState(() => _granularity = 2),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: records.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Text(
                        'Ainda não há registros salvos para $_title.\nConecte o Ultra5 e toque em Sincronizar para começar a gravar o histórico.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.textSecondary, fontSize: 14),
                      ),
                    ),
                  )
                : switch (_granularity) {
                    0 => _buildHourlyView(records, safeIdx),
                    1 => _buildDailyView(records),
                    _ => _buildMonthlyView(records),
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildHourlyView(List<DailyHealthRecord> records, int idx) {
    final p = AppPalette.of(context);
    final rec = records[idx];

    if (widget.metric == HealthMetricKind.sleep) {
      final deep = rec.sleepDeepMinutes;
      final light = rec.sleepLightMinutes;
      final total = rec.sleepTotalMinutes;
      final deepPct = total > 0 ? (deep * 100 / total).round() : 0;
      final lightPct = total > 0 ? (light * 100 / total).round() : 0;
      final liveSleep = idx == 0 && widget.ble.sleepRecords.isNotEmpty
          ? widget.ble.sleepRecords.first
          : null;

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _DayNavigator(
            label: _formatDateBr(rec.dateKey),
            canPrev: idx + 1 < records.length,
            canNext: idx > 0,
            onPrev: () => setState(() => _selectedDayIndex = idx + 1),
            onNext: () => setState(() => _selectedDayIndex = idx - 1),
          ),
          const SizedBox(height: 12),
          _StatsRow(
            accent: _accent,
            items: [
              ('Total', total > 0 ? _formatDuration(total) : '—'),
              ('Profundo', deep > 0 ? '${_formatDuration(deep)} ($deepPct%)' : '—'),
              ('Leve', light > 0 ? '${_formatDuration(light)} ($lightPct%)' : '—'),
            ],
          ),
          const SizedBox(height: 14),
          if (liveSleep != null && liveSleep.segments.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fases registradas na noite',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...liveSleep.segments.map((seg) {
                    final label = switch (seg.type) {
                      2 => 'Sono Profundo',
                      1 => 'Sono Leve',
                      _ => 'Acordado',
                    };
                    final color = switch (seg.type) {
                      2 => const Color(0xFF4F46E5),
                      1 => const Color(0xFF818CF8),
                      _ => const Color(0xFFF59E0B),
                    };
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 13,
                                color: p.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '${seg.durationMinutes} min',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: color,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ] else
            _EmptyNote(
              text: total > 0
                  ? 'Total registrado: ${_formatDuration(total)} (Profundo ${_formatDuration(deep)} • Leve ${_formatDuration(light)}).'
                  : 'Nenhum registro de sono nesta data.',
            ),
        ],
      );
    }

    // Séries 24h (48 slots de 30 minutos)
    final slots = switch (widget.metric) {
      HealthMetricKind.steps => rec.stepsBy30Min,
      HealthMetricKind.heartRate => rec.heartRateBy30Min,
      HealthMetricKind.spo2 => rec.spo2By30Min,
      HealthMetricKind.bloodPressure => rec.bpSystolicBy30Min,
      HealthMetricKind.sleep => const <int>[],
    };
    final diaSlots = widget.metric == HealthMetricKind.bloodPressure
        ? rec.bpDiastolicBy30Min
        : const <int>[];

    final active = <int>[];
    for (final v in slots) {
      if (v > 0) active.add(v);
    }

    final sumVal = active.fold<int>(0, (a, b) => a + b);
    final avgVal = active.isEmpty ? 0 : (sumVal / active.length).round();
    final maxVal = active.isEmpty ? 0 : active.reduce(math.max);
    final minVal = active.isEmpty ? 0 : active.reduce(math.min);

    final stats = widget.metric == HealthMetricKind.steps
        ? [
            ('Total do dia', '${rec.steps}'),
            ('Distância', '${rec.distanceKm.toStringAsFixed(2)} km'),
            ('Calorias', '${rec.caloriesKcal.round()} kcal'),
          ]
        : [
            ('Média', avgVal > 0 ? '$avgVal $_unit' : '—'),
            ('Máximo', maxVal > 0 ? '$maxVal $_unit' : '—'),
            ('Mínimo', minVal > 0 ? '$minVal $_unit' : '—'),
          ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        _DayNavigator(
          label: _formatDateBr(rec.dateKey),
          canPrev: idx + 1 < records.length,
          canNext: idx > 0,
          onPrev: () => setState(() => _selectedDayIndex = idx + 1),
          onNext: () => setState(() => _selectedDayIndex = idx - 1),
        ),
        const SizedBox(height: 12),
        _StatsRow(accent: _accent, items: stats),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Distribuição por horário (00h – 23h30)',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              if (active.isEmpty)
                const _EmptyNote(
                  text:
                      'Sem medições por horário salvas neste dia. Sincronize com o Ultra5 para preencher os 48 intervalos de 30 min.',
                )
              else ...[
                _BarChart(
                  values: slots.map((e) => e.toDouble()).toList(),
                  accent: _accent,
                  axisLabels: const ['00h', '06h', '12h', '18h', '23h'],
                ),
                const SizedBox(height: 16),
                Text(
                  'Leituras registradas',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                ...List.generate(slots.length, (i) {
                  final v = slots[i];
                  if (v <= 0) return const SizedBox.shrink();
                  final dia = i < diaSlots.length ? diaSlots[i] : 0;
                  final display = widget.metric == HealthMetricKind.bloodPressure && dia > 0
                      ? '$v/$dia mmHg'
                      : '$v $_unit';
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Text(
                          _slotTimeLabel(i),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const Spacer(),
                        Text(
                          display,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: _accent,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  double _dailyValue(DailyHealthRecord r) => switch (widget.metric) {
        HealthMetricKind.steps => r.steps.toDouble(),
        HealthMetricKind.heartRate => r.heartRateBpm.toDouble(),
        HealthMetricKind.sleep => r.sleepTotalMinutes.toDouble(),
        HealthMetricKind.spo2 => (r.spo2Percent ?? 0).toDouble(),
        HealthMetricKind.bloodPressure => (r.bpSystolic ?? 0).toDouble(),
      };

  String _dailyDisplay(DailyHealthRecord r) => switch (widget.metric) {
        HealthMetricKind.steps => '${r.steps} passos',
        HealthMetricKind.heartRate =>
          r.heartRateBpm > 0 ? '${r.heartRateBpm} bpm' : '—',
        HealthMetricKind.sleep =>
          r.sleepTotalMinutes > 0 ? _formatDuration(r.sleepTotalMinutes) : '—',
        HealthMetricKind.spo2 =>
          r.spo2Percent != null ? '${r.spo2Percent}%' : '—',
        HealthMetricKind.bloodPressure =>
          (r.bpSystolic != null && r.bpDiastolic != null)
              ? '${r.bpSystolic}/${r.bpDiastolic} mmHg'
              : '—',
      };

  String _dailySubtitle(DailyHealthRecord r) => switch (widget.metric) {
        HealthMetricKind.steps =>
          '${r.distanceKm.toStringAsFixed(2)} km • ${r.caloriesKcal.round()} kcal',
        HealthMetricKind.sleep =>
          'Profundo ${_formatDuration(r.sleepDeepMinutes)} • Leve ${_formatDuration(r.sleepLightMinutes)}',
        _ => '${r.steps} passos no dia',
      };

  Widget _buildDailyView(List<DailyHealthRecord> records) {
    final p = AppPalette.of(context);
    final recent = records.take(30).toList();
    final chartData = recent.reversed.map(_dailyValue).toList();
    final nonZero = chartData.where((v) => v > 0).toList();
    final avg = nonZero.isEmpty
        ? 0
        : (nonZero.reduce((a, b) => a + b) / nonZero.length).round();
    final maxV = nonZero.isEmpty ? 0 : nonZero.reduce(math.max).round();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        _StatsRow(
          accent: _accent,
          items: [
            ('Dias salvos', '${recent.length}'),
            (
              'Média/dia',
              widget.metric == HealthMetricKind.sleep
                  ? (avg > 0 ? _formatDuration(avg) : '—')
                  : (avg > 0 ? '$avg $_unit' : '—')
            ),
            (
              'Pico',
              widget.metric == HealthMetricKind.sleep
                  ? (maxV > 0 ? _formatDuration(maxV) : '—')
                  : (maxV > 0 ? '$maxV $_unit' : '—')
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Evolução diária (últimos ${recent.length} dias)',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              _BarChart(
                values: chartData,
                accent: _accent,
                axisLabels: [
                  _formatDateBr(recent.last.dateKey).substring(0, 5),
                  _formatDateBr(recent.first.dateKey).substring(0, 5),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...recent.asMap().entries.map((entry) {
          final i = entry.key;
          final r = entry.value;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border),
            ),
            child: ListTile(
              onTap: () => setState(() {
                _selectedDayIndex = i;
                _granularity = 0;
              }),
              title: Text(
                _formatDateBr(r.dateKey),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              subtitle: Text(
                _dailySubtitle(r),
                style: TextStyle(fontSize: 12, color: p.textMuted),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _dailyDisplay(r),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _accent,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded, size: 18, color: p.textMuted),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildMonthlyView(List<DailyHealthRecord> records) {
    final p = AppPalette.of(context);
    final grouped = <String, List<DailyHealthRecord>>{};
    for (final r in records) {
      final ym = r.dateKey.length >= 7 ? r.dateKey.substring(0, 7) : r.dateKey;
      grouped.putIfAbsent(ym, () => []).add(r);
    }
    final months = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    final monthlyChart = months.reversed.map((ym) {
      final list = grouped[ym]!;
      final vals = list.map(_dailyValue).where((v) => v > 0).toList();
      if (vals.isEmpty) return 0.0;
      return widget.metric == HealthMetricKind.steps
          ? vals.reduce((a, b) => a + b)
          : vals.reduce((a, b) => a + b) / vals.length;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.metric == HealthMetricKind.steps
                    ? 'Total acumulado por mês'
                    : 'Média mensal registrada',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              _BarChart(
                values: monthlyChart,
                accent: _accent,
                axisLabels: months.length == 1
                    ? [_formatMonthBr(months.first)]
                    : [_formatMonthBr(months.last), _formatMonthBr(months.first)],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...months.map((ym) {
          final list = grouped[ym]!;
          final vals = list.map(_dailyValue).where((v) => v > 0).toList();
          final total = vals.fold<double>(0, (a, b) => a + b);
          final avg = vals.isEmpty ? 0 : (total / vals.length).round();
          final primaryText = switch (widget.metric) {
            HealthMetricKind.steps => '${total.round()} passos',
            HealthMetricKind.sleep =>
              avg > 0 ? '${_formatDuration(avg)}/noite' : '—',
            _ => avg > 0 ? '$avg $_unit' : '—',
          };
          final secondaryText = widget.metric == HealthMetricKind.steps
              ? '${list.length} dia(s) • média $avg passos/dia'
              : '${list.length} dia(s) com registro no mês';

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border),
            ),
            child: ListTile(
              title: Text(
                _formatMonthBr(ym),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              subtitle: Text(
                secondaryText,
                style: TextStyle(fontSize: 12, color: p.textMuted),
              ),
              trailing: Text(
                primaryText,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: _accent,
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _TabBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _TabBtn({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? accent : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? Colors.white : p.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _DayNavigator extends StatelessWidget {
  final String label;
  final bool canPrev;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _DayNavigator({
    required this.label,
    required this.canPrev,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: canPrev ? onPrev : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
          ),
          IconButton(
            onPressed: canNext ? onNext : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final Color accent;
  final List<(String, String)> items;

  const _StatsRow({required this.accent, required this.items});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  Text(
                    items[i].$1,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: p.textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    items[i].$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: i == 0 ? accent : p.textPrimary,
                    ),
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

class _BarChart extends StatelessWidget {
  final List<double> values;
  final Color accent;
  final List<String> axisLabels;

  const _BarChart({
    required this.values,
    required this.accent,
    required this.axisLabels,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final maxVal = values.isEmpty ? 1.0 : math.max(1.0, values.reduce(math.max));

    return Column(
      children: [
        SizedBox(
          height: 136,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: values.map((v) {
              final frac = (v / maxVal).clamp(0.0, 1.0);
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      height: v > 0 ? math.max(4.0, frac * 128) : 2.0,
                      decoration: BoxDecoration(
                        color: v > 0 ? accent : p.divider,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: axisLabels
              .map(
                (l) => Text(
                  l,
                  style: TextStyle(fontSize: 10.5, color: p.textMuted),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _EmptyNote extends StatelessWidget {
  final String text;
  const _EmptyNote({required this.text});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: p.textSecondary),
      ),
    );
  }
}
