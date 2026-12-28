import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MoodEntry {
  final String id;
  final DateTime timestamp;
  final int level; // 1=Estressado, 2=Cansado, 3=Neutro, 4=Bem, 5=Ótimo
  final int? bpm;
  final String note;

  const MoodEntry({
    required this.id,
    required this.timestamp,
    required this.level,
    this.bpm,
    this.note = '',
  });

  String get label => switch (level) {
        1 => 'Estressado',
        2 => 'Cansado',
        3 => 'Neutro',
        4 => 'Bem',
        _ => 'Ótimo',
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'ts': timestamp.toIso8601String(),
        'level': level,
        'bpm': bpm,
        'note': note,
      };

  factory MoodEntry.fromJson(Map<String, dynamic> m) => MoodEntry(
        id: m['id'] as String? ?? '',
        timestamp: DateTime.tryParse(m['ts'] as String? ?? '') ?? DateTime.now(),
        level: (m['level'] as num?)?.toInt() ?? 3,
        bpm: (m['bpm'] as num?)?.toInt(),
        note: m['note'] as String? ?? '',
      );
}

class CycleConfig {
  final bool enabled;
  final DateTime lastPeriodStart;
  final int cycleLengthDays;
  final int periodLengthDays;

  const CycleConfig({
    this.enabled = false,
    required this.lastPeriodStart,
    this.cycleLengthDays = 28,
    this.periodLengthDays = 5,
  });

  int get currentDay {
    final diff = DateTime.now().difference(lastPeriodStart).inDays;
    if (diff < 0) return 1;
    return (diff % cycleLengthDays) + 1;
  }

  int get daysUntilNextPeriod => (cycleLengthDays - currentDay) + 1;

  String get currentPhase {
    final d = currentDay;
    if (d <= periodLengthDays) return 'Menstruação';
    final ovDay = (cycleLengthDays - 14).clamp(periodLengthDays + 2, cycleLengthDays - 4);
    if (d >= ovDay - 4 && d <= ovDay + 1) return 'Período Fértil';
    if (d < ovDay - 4) return 'Fase Folicular';
    return 'Fase Lútea';
  }

  CycleConfig copyWith({
    bool? enabled,
    DateTime? lastPeriodStart,
    int? cycleLengthDays,
    int? periodLengthDays,
  }) =>
      CycleConfig(
        enabled: enabled ?? this.enabled,
        lastPeriodStart: lastPeriodStart ?? this.lastPeriodStart,
        cycleLengthDays: cycleLengthDays ?? this.cycleLengthDays,
        periodLengthDays: periodLengthDays ?? this.periodLengthDays,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'last_start': lastPeriodStart.toIso8601String(),
        'cycle_len': cycleLengthDays,
        'period_len': periodLengthDays,
      };

  factory CycleConfig.fromJson(Map<String, dynamic> m) => CycleConfig(
        enabled: m['enabled'] as bool? ?? false,
        lastPeriodStart:
            DateTime.tryParse(m['last_start'] as String? ?? '') ?? DateTime.now(),
        cycleLengthDays: (m['cycle_len'] as num?)?.toInt() ?? 28,
        periodLengthDays: (m['period_len'] as num?)?.toInt() ?? 5,
      );
}

class PrayerTimeItem {
  final String name;
  final int hour;
  final int minute;
  final bool enabled;

  const PrayerTimeItem({
    required this.name,
    required this.hour,
    required this.minute,
    this.enabled = true,
  });

  String get formatted =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  PrayerTimeItem copyWith({int? hour, int? minute, bool? enabled}) =>
      PrayerTimeItem(
        name: name,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'hour': hour,
        'minute': minute,
        'enabled': enabled,
      };

  factory PrayerTimeItem.fromJson(Map<String, dynamic> m) => PrayerTimeItem(
        name: m['name'] as String? ?? 'Oração',
        hour: (m['hour'] as num?)?.toInt() ?? 6,
        minute: (m['minute'] as num?)?.toInt() ?? 0,
        enabled: m['enabled'] as bool? ?? true,
      );
}

class NfcCardItem {
  final String id;
  final String label;
  final String type; // 'Portaria / UID' | 'Fechadura' | 'Tag NDEF / Link'
  final String value;

  const NfcCardItem({
    required this.id,
    required this.label,
    required this.type,
    required this.value,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'type': type,
        'value': value,
      };

  factory NfcCardItem.fromJson(Map<String, dynamic> m) => NfcCardItem(
        id: m['id'] as String? ?? '',
        label: m['label'] as String? ?? 'Cartão NFC',
        type: m['type'] as String? ?? 'Portaria / UID',
        value: m['value'] as String? ?? '',
      );
}

/// Armazenamento local para Bem-Estar (Humor, Saúde Feminina, Oração e Cartões NFC).
class WellnessStorageService extends ChangeNotifier {
  static const _kMoodKey = 'open_ultra_mood_v1';
  static const _kCycleKey = 'open_ultra_cycle_v1';
  static const _kPrayerKey = 'open_ultra_prayer_v1';
  static const _kNfcKey = 'open_ultra_nfc_cards_v1';

  final List<MoodEntry> _moods = [];
  CycleConfig _cycle = CycleConfig(lastPeriodStart: DateTime.now());
  List<PrayerTimeItem> _prayers = const [
    PrayerTimeItem(name: 'Manhã / Despertar', hour: 6, minute: 30, enabled: true),
    PrayerTimeItem(name: 'Meio-dia / Gratidão', hour: 12, minute: 0, enabled: true),
    PrayerTimeItem(name: 'Tarde / Pausa', hour: 15, minute: 0, enabled: false),
    PrayerTimeItem(name: 'Noite / Oração', hour: 21, minute: 0, enabled: true),
  ];
  final List<NfcCardItem> _nfcCards = [];

  List<MoodEntry> get moods => List.unmodifiable(_moods);
  CycleConfig get cycle => _cycle;
  List<PrayerTimeItem> get prayers => List.unmodifiable(_prayers);
  List<NfcCardItem> get nfcCards => List.unmodifiable(_nfcCards);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final rawMoods = prefs.getString(_kMoodKey);
    if (rawMoods != null && rawMoods.isNotEmpty) {
      final list = (jsonDecode(rawMoods) as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(MoodEntry.fromJson)
          .toList();
      _moods
        ..clear()
        ..addAll(list);
    }

    final rawCycle = prefs.getString(_kCycleKey);
    if (rawCycle != null && rawCycle.isNotEmpty) {
      _cycle = CycleConfig.fromJson(
        jsonDecode(rawCycle) as Map<String, dynamic>,
      );
    }

    final rawPrayers = prefs.getString(_kPrayerKey);
    if (rawPrayers != null && rawPrayers.isNotEmpty) {
      _prayers = (jsonDecode(rawPrayers) as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(PrayerTimeItem.fromJson)
          .toList();
    }

    final rawNfc = prefs.getString(_kNfcKey);
    if (rawNfc != null && rawNfc.isNotEmpty) {
      final list = (jsonDecode(rawNfc) as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(NfcCardItem.fromJson)
          .toList();
      _nfcCards
        ..clear()
        ..addAll(list);
    }
    notifyListeners();
  }

  Future<void> addMood(int level, {int? bpm, String note = ''}) async {
    final entry = MoodEntry(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      timestamp: DateTime.now(),
      level: level.clamp(1, 5),
      bpm: bpm,
      note: note.trim(),
    );
    _moods.insert(0, entry);
    if (_moods.length > 180) _moods.removeLast();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kMoodKey,
      jsonEncode(_moods.map((e) => e.toJson()).toList()),
    );
    notifyListeners();
  }

  Future<void> updateCycle(CycleConfig updated) async {
    _cycle = updated;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCycleKey, jsonEncode(_cycle.toJson()));
    notifyListeners();
  }

  Future<void> updatePrayer(int index, PrayerTimeItem item) async {
    if (index < 0 || index >= _prayers.length) return;
    final copy = List<PrayerTimeItem>.from(_prayers);
    copy[index] = item;
    _prayers = copy;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kPrayerKey,
      jsonEncode(_prayers.map((e) => e.toJson()).toList()),
    );
    notifyListeners();
  }

  Future<void> addNfcCard({
    required String label,
    required String type,
    required String value,
  }) async {
    _nfcCards.insert(
      0,
      NfcCardItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        label: label.trim(),
        type: type,
        value: value.trim(),
      ),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kNfcKey,
      jsonEncode(_nfcCards.map((e) => e.toJson()).toList()),
    );
    notifyListeners();
  }

  Future<void> removeNfcCard(String id) async {
    _nfcCards.removeWhere((c) => c.id == id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kNfcKey,
      jsonEncode(_nfcCards.map((e) => e.toJson()).toList()),
    );
    notifyListeners();
  }
}
