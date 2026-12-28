import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../ble/ultra_ble_service.dart';
import '../integrations/health_storage.dart';
import '../integrations/wellness_storage.dart';
import '../protocol/bc_parser.dart';
import '../protocol/watch_models.dart';
import 'app_theme.dart';
import 'health_history_screen.dart';

class WellnessTab extends StatefulWidget {
  final UltraBleService ble;
  final HealthStorageService healthStorage;
  final WellnessStorageService wellness;

  const WellnessTab({
    super.key,
    required this.ble,
    required this.healthStorage,
    required this.wellness,
  });

  @override
  State<WellnessTab> createState() => _WellnessTabState();
}

class _WellnessTabState extends State<WellnessTab> {
  // Respiração guiada (Box Breathing 4-4-4)
  Timer? _breathTimer;
  bool _breathing = false;
  int _breathStep = 0; // 0=Inspire, 1=Segure, 2=Expire
  int _breathSec = 4;

  @override
  void dispose() {
    _breathTimer?.cancel();
    super.dispose();
  }

  void _toggleBreathing() {
    if (_breathing) {
      _breathTimer?.cancel();
      setState(() => _breathing = false);
      return;
    }
    setState(() {
      _breathing = true;
      _breathStep = 0;
      _breathSec = 4;
    });
    _breathTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_breathSec > 1) {
          _breathSec--;
        } else {
          _breathStep = (_breathStep + 1) % 3;
          _breathSec = 4;
        }
      });
    });
  }

  /// Calcula Índice de Prontidão / Saúde Mental (0..100) usando dados REAIS do Ultra5.
  ({int score, String status, Color color, String detail}) _computeReadiness() {
    final hr = widget.ble.latestHeartRate ?? 0;
    final sleepMin = widget.ble.sleepRecords.isNotEmpty
        ? widget.ble.sleepRecords.first.totalMinutes
        : (widget.healthStorage.history.isNotEmpty
            ? widget.healthStorage.history.first.sleepTotalMinutes
            : 0);
    final spo2 = widget.ble.latestSpo2 ?? 0;
    final steps = widget.ble.activity?.steps ?? 0;

    if (hr == 0 && sleepMin == 0 && spo2 == 0 && steps == 0) {
      return (
        score: 0,
        status: 'Aguardando dados do relógio',
        color: const Color(0xFF64748B),
        detail: 'Conecte o Ultra5 para calcular prontidão com BPM, Sono e SpO2 reais.',
      );
    }

    var score = 70;
    if (sleepMin >= 420) {
      score += 15;
    } else if (sleepMin > 0 && sleepMin < 330) {
      score -= 15;
    }
    if (hr > 0) {
      if (hr >= 55 && hr <= 78) {
        score += 10;
      } else if (hr > 95) {
        score -= 12;
      }
    }
    if (spo2 >= 96) score += 5;
    if (steps >= 4000) score += 5;
    score = score.clamp(25, 100);

    final (status, color) = score >= 82
        ? ('Ótima Prontidão', const Color(0xFF22C55E))
        : (score >= 65
            ? ('Equilibrado', const Color(0xFF2DD4BF))
            : ('Foco em Recuperação', const Color(0xFFF59E0B)));

    final parts = <String>[];
    if (hr > 0) parts.add('BPM $hr');
    if (sleepMin > 0) parts.add('Sono ${sleepMin ~/ 60}h${(sleepMin % 60).toString().padLeft(2, '0')}');
    if (spo2 > 0) parts.add('SpO2 $spo2%');
    return (
      score: score,
      status: status,
      color: color,
      detail: 'Baseado em dados reais: ${parts.join(' • ')}',
    );
  }

  Future<void> _sendPrayerReminder(PrayerTimeItem item) async {
    if (!widget.ble.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Conecte o Ultra5 para enviar o lembrete.')),
      );
      return;
    }
    await widget.ble.sendFrame(
      BcParser.buildPushNotification(
        appType: 0x01,
        title: 'Oração • ${item.formatted}',
        message: item.name,
      ),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lembrete "${item.name}" enviado ao Ultra5.')),
      );
    }
  }

  Future<void> _syncPrayersToWatchAlarms() async {
    if (!widget.ble.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Conecte o Ultra5 para sincronizar alarmes.')),
      );
      return;
    }
    final active = widget.wellness.prayers.where((p) => p.enabled).take(4).toList();
    final alarms = List<WatchAlarm>.generate(
      active.length,
      (i) => WatchAlarm(
        slot: i,
        hour: active[i].hour,
        minute: active[i].minute,
        enabled: true,
        repeatMask: 0x7F, // todos os dias
      ),
    );
    await widget.ble.saveAlarms(alarms);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${alarms.length} horário(s) de oração sincronizados nos alarmes do Ultra5.',
          ),
        ),
      );
    }
  }

  Future<void> _showAddNfcDialog() async {
    final labelCtrl = TextEditingController();
    final valCtrl = TextEditingController();
    var selectedType = 'Portaria / UID';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Adicionar cartão / tag NFC'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: labelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nome (ex.: Portaria Prédio)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: selectedType,
                decoration: const InputDecoration(
                  labelText: 'Tipo compatível',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Portaria / UID', child: Text('Portaria / UID (13.56MHz)')),
                  DropdownMenuItem(value: 'Fechadura', child: Text('Fechadura Eletrônica')),
                  DropdownMenuItem(value: 'Tag NDEF / Link', child: Text('Tag NDEF / Cartão Digital')),
                ],
                onChanged: (v) {
                  if (v != null) setModalState(() => selectedType = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: valCtrl,
                decoration: const InputDecoration(
                  labelText: 'UID Hex ou URL (opcional)',
                  hintText: 'Ex.: A1:B2:C3:D4 ou https://...',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && labelCtrl.text.trim().isNotEmpty) {
      await widget.wellness.addNfcCard(
        label: labelCtrl.text,
        type: selectedType,
        value: valCtrl.text,
      );
    }
    labelCtrl.dispose();
    valCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final readiness = _computeReadiness();
    final cycle = widget.wellness.cycle;
    final bpm = widget.ble.latestHeartRate ?? 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
      children: [
        // 1. SAÚDE MENTAL & PRONTIDÃO (DADOS REAIS DO ULTRA5)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                readiness.color.withValues(alpha: p.isDark ? 0.16 : 0.09),
                p.surface,
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: readiness.color.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.psychology_rounded, color: readiness.color, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Saúde Mental & Prontidão',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: readiness.color.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      readiness.score > 0 ? '${readiness.score}/100' : '—',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: readiness.color,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                readiness.status,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: readiness.color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                readiness.detail,
                style: TextStyle(fontSize: 12, color: p.textSecondary),
              ),
              const SizedBox(height: 14),
              // Respiração guiada 4-4-4
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 600),
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF2DD4BF).withValues(
                          alpha: _breathing ? (_breathStep == 0 ? 0.35 : 0.20) : 0.14,
                        ),
                        border: Border.all(
                          color: const Color(0xFF2DD4BF),
                          width: _breathing && _breathStep == 0 ? 2.5 : 1.4,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          _breathing ? '$_breathSec' : '4-4',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF2DD4BF),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _breathing
                                ? switch (_breathStep) {
                                    0 => 'Inspire devagar...',
                                    1 => 'Segure o ar...',
                                    _ => 'Expire suavemente...',
                                  }
                                : 'Respiração Guiada (Anti-estresse)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            'Ciclo 4s • 4s • 4s para reduzir BPM',
                            style: TextStyle(fontSize: 11.5, color: p.textMuted),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: _toggleBreathing,
                      child: Text(_breathing ? 'Parar' : 'Iniciar'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. DIÁRIO DE HUMOR (FEEL)
        _WellnessCard(
          icon: Icons.mood_rounded,
          color: const Color(0xFFF59E0B),
          title: 'Humor do Dia',
          subtitle: widget.wellness.moods.isEmpty
              ? 'Como você está se sentindo agora?'
              : 'Último registro: ${widget.wellness.moods.first.label}',
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [
                  (1, '😣', 'Estresse'),
                  (2, '😴', 'Cansado'),
                  (3, '😐', 'Neutro'),
                  (4, '🙂', 'Bem'),
                  (5, '😄', 'Ótimo'),
                ].map((m) {
                  return InkWell(
                    onTap: () async {
                      await widget.wellness.addMood(
                        m.$1,
                        bpm: bpm > 0 ? bpm : null,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Humor "${m.$3}" salvo!')),
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                      child: Column(
                        children: [
                          Text(m.$2, style: const TextStyle(fontSize: 24)),
                          const SizedBox(height: 3),
                          Text(
                            m.$3,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (widget.wellness.moods.isNotEmpty) ...[
                const SizedBox(height: 10),
                Divider(height: 1, color: p.divider),
                const SizedBox(height: 8),
                ...widget.wellness.moods.take(3).map((e) {
                  final hh = e.timestamp.hour.toString().padLeft(2, '0');
                  final mm = e.timestamp.minute.toString().padLeft(2, '0');
                  final dd = e.timestamp.day.toString().padLeft(2, '0');
                  final mo = e.timestamp.month.toString().padLeft(2, '0');
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Text(
                          '$dd/$mo $hh:$mm',
                          style: TextStyle(fontSize: 12, color: p.textMuted),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          e.label,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        if (e.bpm != null)
                          Text(
                            '${e.bpm} bpm',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFE11D48),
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
        const SizedBox(height: 14),

        // 3. HISTÓRICO ECG / CARDÍACO REAL DO RELÓGIO (SEM ONDA FALSA)
        _WellnessCard(
          icon: Icons.monitor_heart_rounded,
          color: const Color(0xFFE11D48),
          title: 'Histórico Cardíaco & ECG (Relógio)',
          subtitle: bpm > 0
              ? 'Última leitura real do Ultra5: $bpm bpm'
              : 'Sem leitura ECG sincronizada do relógio',
          trailing: TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => HealthHistoryScreen(
                    metric: HealthMetricKind.heartRate,
                    ble: widget.ble,
                    storage: widget.healthStorage,
                  ),
                ),
              );
            },
            child: const Text('Histórico'),
          ),
          child: Text(
            'Exibe apenas medições reais lidas do Ultra5 (sem simulação). Para puxar o histórico dedicado de sessões de ECG do relógio, rode uma medição de ECG no Ultra5 com o Console BLE aberto para capturarmos o opcode exato do firmware.',
            style: TextStyle(fontSize: 12, color: p.textSecondary),
          ),
        ),
        const SizedBox(height: 14),

        // 4. ORAÇÃO / DEVOÇÃO (WORSHIP)
        _WellnessCard(
          icon: Icons.self_improvement_rounded,
          color: const Color(0xFF8B5CF6),
          title: 'Oração & Lembretes',
          subtitle: 'Envie avisos ou sincronize nos alarmes do Ultra5',
          trailing: TextButton(
            onPressed: _syncPrayersToWatchAlarms,
            child: const Text('Sincronizar'),
          ),
          child: Column(
            children: List.generate(widget.wellness.prayers.length, (i) {
              final item = widget.wellness.prayers[i];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text(
                      item.formatted,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF8B5CF6),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.name,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Enviar lembrete agora no relógio',
                      onPressed: () => _sendPrayerReminder(item),
                      icon: Icon(
                        Icons.notifications_active_outlined,
                        size: 18,
                        color: p.textSecondary,
                      ),
                    ),
                    Switch(
                      value: item.enabled,
                      onChanged: (v) => widget.wellness.updatePrayer(
                        i,
                        item.copyWith(enabled: v),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 14),

        // 5. SAÚDE FEMININA
        _WellnessCard(
          icon: Icons.favorite_border_rounded,
          color: const Color(0xFFEC4899),
          title: 'Saúde Feminina',
          subtitle: cycle.enabled
              ? '${cycle.currentPhase} • Dia ${cycle.currentDay}/${cycle.cycleLengthDays}'
              : 'Acompanhamento local de ciclo e período fértil',
          trailing: Switch(
            value: cycle.enabled,
            onChanged: (v) =>
                widget.wellness.updateCycle(cycle.copyWith(enabled: v)),
          ),
          child: cycle.enabled
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Próximo ciclo em ${cycle.daysUntilNextPeriod} dia(s)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFEC4899),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: cycle.lastPeriodStart,
                              firstDate: DateTime.now()
                                  .subtract(const Duration(days: 90)),
                              lastDate: DateTime.now(),
                            );
                            if (picked != null) {
                              await widget.wellness.updateCycle(
                                cycle.copyWith(lastPeriodStart: picked),
                              );
                            }
                          },
                          child: const Text('Alterar início'),
                        ),
                      ],
                    ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: 14),

        // 6. GERENCIADOR NFC (FASE 4)
        _WellnessCard(
          icon: Icons.nfc_rounded,
          color: const Color(0xFF0EA5E9),
          title: 'NFC & Cartões de Acesso',
          subtitle: 'Portarias 13,56 MHz (UID) e Tags NDEF',
          trailing: IconButton(
            onPressed: _showAddNfcDialog,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.border),
                ),
                child: Text(
                  'Hardware Ultra5: emulador passivo 13,56 MHz sem Secure Element. Suporta cartões de acesso simples (UID não criptografado) e tags NDEF. Não suporta cartões bancários (EMV/Google Pay).',
                  style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                ),
              ),
              if (widget.wellness.nfcCards.isNotEmpty) ...[
                const SizedBox(height: 10),
                ...widget.wellness.nfcCards.map(
                  (c) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: const Icon(Icons.credit_card_rounded,
                        color: Color(0xFF0EA5E9)),
                    title: Text(
                      c.label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      c.value.isNotEmpty ? '${c.type} • ${c.value}' : c.type,
                      style: TextStyle(fontSize: 11.5, color: p.textMuted),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      onPressed: () => widget.wellness.removeNfcCard(c.id),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _WellnessCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final Widget child;

  const _WellnessCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.trailing,
    required this.child,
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
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11.5, color: p.textMuted),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
