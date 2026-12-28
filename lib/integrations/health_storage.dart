import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../protocol/watch_models.dart';

class DailyHealthRecord {
  final String dateKey; // YYYY-MM-DD
  final String deviceMac;
  final int steps;
  final double caloriesKcal;
  final double distanceKm;
  final int heartRateBpm;
  final int sleepTotalMinutes;
  final int sleepDeepMinutes;
  final int sleepLightMinutes;
  final int? batteryPercent;
  final int? spo2Percent;
  final int? bpSystolic;
  final int? bpDiastolic;
  final List<int> stepsBy30Min;
  final List<int> heartRateBy30Min;
  final List<int> spo2By30Min;
  final List<int> bpSystolicBy30Min;
  final List<int> bpDiastolicBy30Min;
  final DateTime updatedAt;

  const DailyHealthRecord({
    required this.dateKey,
    required this.deviceMac,
    required this.steps,
    required this.caloriesKcal,
    required this.distanceKm,
    required this.heartRateBpm,
    required this.sleepTotalMinutes,
    required this.sleepDeepMinutes,
    required this.sleepLightMinutes,
    this.batteryPercent,
    this.spo2Percent,
    this.bpSystolic,
    this.bpDiastolic,
    this.stepsBy30Min = const [],
    this.heartRateBy30Min = const [],
    this.spo2By30Min = const [],
    this.bpSystolicBy30Min = const [],
    this.bpDiastolicBy30Min = const [],
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'date': dateKey,
        'device_mac': deviceMac,
        'steps': steps,
        'calories_kcal': caloriesKcal,
        'distance_km': distanceKm,
        'heart_rate_bpm': heartRateBpm,
        'sleep_total_minutes': sleepTotalMinutes,
        'sleep_deep_minutes': sleepDeepMinutes,
        'sleep_light_minutes': sleepLightMinutes,
        'battery_percent': batteryPercent,
        'spo2_percent': spo2Percent,
        'bp_systolic': bpSystolic,
        'bp_diastolic': bpDiastolic,
        if (stepsBy30Min.isNotEmpty) 'steps_30m': stepsBy30Min,
        if (heartRateBy30Min.isNotEmpty) 'hr_30m': heartRateBy30Min,
        if (spo2By30Min.isNotEmpty) 'spo2_30m': spo2By30Min,
        if (bpSystolicBy30Min.isNotEmpty) 'bp_sys_30m': bpSystolicBy30Min,
        if (bpDiastolicBy30Min.isNotEmpty) 'bp_dia_30m': bpDiastolicBy30Min,
        'updated_at': updatedAt.toIso8601String(),
      };

  static List<int> _parseIntList(dynamic raw) {
    if (raw is! List) return const [];
    return raw.map((e) => (e as num).toInt()).toList();
  }

  factory DailyHealthRecord.fromJson(Map<String, dynamic> m) => DailyHealthRecord(
        dateKey: m['date'] as String,
        deviceMac: (m['device_mac'] as String?) ?? '',
        steps: (m['steps'] as num?)?.toInt() ?? 0,
        caloriesKcal: (m['calories_kcal'] as num?)?.toDouble() ?? 0,
        distanceKm: (m['distance_km'] as num?)?.toDouble() ?? 0,
        heartRateBpm: (m['heart_rate_bpm'] as num?)?.toInt() ?? 0,
        sleepTotalMinutes: (m['sleep_total_minutes'] as num?)?.toInt() ?? 0,
        sleepDeepMinutes: (m['sleep_deep_minutes'] as num?)?.toInt() ?? 0,
        sleepLightMinutes: (m['sleep_light_minutes'] as num?)?.toInt() ?? 0,
        batteryPercent: (m['battery_percent'] as num?)?.toInt(),
        spo2Percent: (m['spo2_percent'] as num?)?.toInt(),
        bpSystolic: (m['bp_systolic'] as num?)?.toInt(),
        bpDiastolic: (m['bp_diastolic'] as num?)?.toInt(),
        stepsBy30Min: _parseIntList(m['steps_30m']),
        heartRateBy30Min: _parseIntList(m['hr_30m']),
        spo2By30Min: _parseIntList(m['spo2_30m']),
        bpSystolicBy30Min: _parseIntList(m['bp_sys_30m']),
        bpDiastolicBy30Min: _parseIntList(m['bp_dia_30m']),
        updatedAt: DateTime.tryParse((m['updated_at'] as String?) ?? '') ??
            DateTime.now(),
      );
}

/// Armazenamento local persistente de histórico real de saúde e perfis multi-relógio.
class HealthStorageService extends ChangeNotifier {
  static const _kHistoryKey = 'open_ultra_health_history_v1';
  static const _kAliasesKey = 'open_ultra_device_aliases_v1';
  static const _kLastMacKey = 'open_ultra_last_mac_v1';
  static const _kStepGoalKey = 'open_ultra_step_goal_v1';
  static const _kUserNameKey = 'open_ultra_user_name_v1';
  static const _kThemeModeKey = 'open_ultra_theme_mode_v1';
  static const _kAutoWeatherKey = 'open_ultra_auto_weather_v1';
  static const _kUseGpsWeatherKey = 'open_ultra_use_gps_weather_v1';
  static const _kKeepAliveKey = 'open_ultra_keep_alive_v1';
  static const _kPhysicalProfileKey = 'open_ultra_physical_profile_v1';
  static const _kWatchPrefsKey = 'open_ultra_watch_prefs_v1';
  static const _kNotifPrefsKey = 'open_ultra_notif_prefs_v1';

  final List<DailyHealthRecord> _history = [];
  final Map<String, String> _deviceAliases = {};
  String? _lastConnectedMac;
  int _stepGoal = 10000;
  String _userName = '';
  String _themeModePref = 'system'; // 'system' | 'light' | 'dark'
  bool _autoWeatherEnabled = true;
  bool _useGpsWeather = true;
  bool _keepAliveEnabled = true;
  UserPhysicalProfile _physicalProfile = const UserPhysicalProfile();
  WatchPreferences _watchPreferences = const WatchPreferences();
  NotificationPreferences _notificationPreferences =
      const NotificationPreferences();

  List<DailyHealthRecord> get history => List.unmodifiable(_history);
  Map<String, String> get deviceAliases => Map.unmodifiable(_deviceAliases);
  String? get lastConnectedMac => _lastConnectedMac;
  int get stepGoal => _stepGoal;
  String get userName => _userName;
  String get themeModePref => _themeModePref;
  bool get autoWeatherEnabled => _autoWeatherEnabled;
  bool get useGpsWeather => _useGpsWeather;
  bool get keepAliveEnabled => _keepAliveEnabled;
  UserPhysicalProfile get physicalProfile => _physicalProfile;
  WatchPreferences get watchPreferences => _watchPreferences;
  NotificationPreferences get notificationPreferences =>
      _notificationPreferences;

  String aliasFor(String mac, {String fallback = ''}) =>
      _deviceAliases[mac.toUpperCase()] ?? fallback;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _lastConnectedMac = prefs.getString(_kLastMacKey);
    _stepGoal = prefs.getInt(_kStepGoalKey) ?? 10000;
    _userName = prefs.getString(_kUserNameKey) ?? '';
    _themeModePref = prefs.getString(_kThemeModeKey) ?? 'system';
    _autoWeatherEnabled = prefs.getBool(_kAutoWeatherKey) ?? true;
    _useGpsWeather = prefs.getBool(_kUseGpsWeatherKey) ?? true;
    _keepAliveEnabled = prefs.getBool(_kKeepAliveKey) ?? true;

    final rawProfile = prefs.getString(_kPhysicalProfileKey);
    if (rawProfile != null && rawProfile.isNotEmpty) {
      _physicalProfile = UserPhysicalProfile.fromJson(
        jsonDecode(rawProfile) as Map<String, dynamic>,
      );
    }
    final rawWatchPrefs = prefs.getString(_kWatchPrefsKey);
    if (rawWatchPrefs != null && rawWatchPrefs.isNotEmpty) {
      _watchPreferences = WatchPreferences.fromJson(
        jsonDecode(rawWatchPrefs) as Map<String, dynamic>,
      );
    }
    final rawNotifPrefs = prefs.getString(_kNotifPrefsKey);
    if (rawNotifPrefs != null && rawNotifPrefs.isNotEmpty) {
      _notificationPreferences = NotificationPreferences.fromJson(
        jsonDecode(rawNotifPrefs) as Map<String, dynamic>,
      );
    }

    final rawAliases = prefs.getString(_kAliasesKey);
    if (rawAliases != null && rawAliases.isNotEmpty) {
      final decoded = jsonDecode(rawAliases) as Map<String, dynamic>;
      _deviceAliases
        ..clear()
        ..addAll(decoded.map((k, v) => MapEntry(k, v.toString())));
    }

    final rawHist = prefs.getString(_kHistoryKey);
    if (rawHist != null && rawHist.isNotEmpty) {
      final list = (jsonDecode(rawHist) as List<dynamic>)
          .map((e) => DailyHealthRecord.fromJson(e as Map<String, dynamic>))
          .toList();
      list.sort((a, b) => b.dateKey.compareTo(a.dateKey));
      _history
        ..clear()
        ..addAll(list);
    }
    notifyListeners();
  }

  Future<void> setLastConnectedMac(String mac) async {
    _lastConnectedMac = mac.toUpperCase();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLastMacKey, _lastConnectedMac!);
    notifyListeners();
  }

  Future<void> setDeviceAlias(String mac, String alias) async {
    final key = mac.toUpperCase();
    if (alias.trim().isEmpty) {
      _deviceAliases.remove(key);
    } else {
      _deviceAliases[key] = alias.trim();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAliasesKey, jsonEncode(_deviceAliases));
    notifyListeners();
  }

  Future<void> setStepGoal(int goal) async {
    _stepGoal = goal.clamp(1000, 100000);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kStepGoalKey, _stepGoal);
    notifyListeners();
  }

  Future<void> setUserName(String name) async {
    _userName = name.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kUserNameKey, _userName);
    notifyListeners();
  }

  Future<void> setThemeModePref(String mode) async {
    if (mode != 'system' && mode != 'light' && mode != 'dark') return;
    _themeModePref = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kThemeModeKey, mode);
    notifyListeners();
  }

  Future<void> setAutoWeatherEnabled(bool enabled) async {
    _autoWeatherEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAutoWeatherKey, enabled);
    notifyListeners();
  }

  Future<void> setUseGpsWeather(bool enabled) async {
    _useGpsWeather = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kUseGpsWeatherKey, enabled);
    notifyListeners();
  }

  Future<void> setKeepAliveEnabled(bool enabled) async {
    _keepAliveEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kKeepAliveKey, enabled);
    notifyListeners();
  }

  Future<void> setPhysicalProfile(UserPhysicalProfile profile) async {
    _physicalProfile = profile;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPhysicalProfileKey, jsonEncode(profile.toJson()));
    notifyListeners();
  }

  Future<void> setWatchPreferences(WatchPreferences wp) async {
    _watchPreferences = wp;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kWatchPrefsKey, jsonEncode(wp.toJson()));
    notifyListeners();
  }

  Future<void> setNotificationPreferences(NotificationPreferences np) async {
    _notificationPreferences = np;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kNotifPrefsKey, jsonEncode(np.toJson()));
    notifyListeners();
  }

  /// Grava ou atualiza o registro real de hoje para o relógio conectado.
  Future<void> recordSnapshot(WatchHealthSnapshot snap) async {
    final mac = snap.deviceMac?.toUpperCase();
    if (mac == null || mac.isEmpty) return;
    if (snap.activity == null && snap.sleepRecords.isEmpty && snap.battery == null) {
      return;
    }

    final now = snap.capturedAt;
    final dateKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final existingIdx = _history.indexWhere(
      (r) => r.dateKey == dateKey && r.deviceMac == mac,
    );
    final prev = existingIdx >= 0 ? _history[existingIdx] : null;
    final latestSleep = snap.sleepRecords.isNotEmpty ? snap.sleepRecords.first : null;

    List<int> mergeSeries(List<int> incoming, List<int> existing) {
      if (incoming.isEmpty) return existing;
      if (existing.isEmpty) return List<int>.from(incoming);
      final len = incoming.length > existing.length ? incoming.length : existing.length;
      return List<int>.generate(len, (i) {
        final inc = i < incoming.length ? incoming[i] : 0;
        final old = i < existing.length ? existing[i] : 0;
        return inc > 0 ? inc : old;
      });
    }

    final mergedSteps = mergeSeries(snap.stepsBy30Min, prev?.stepsBy30Min ?? const []);
    final mergedHr = mergeSeries(snap.heartRateBy30Min, prev?.heartRateBy30Min ?? const []);
    final mergedSpo2 = mergeSeries(snap.spo2By30Min, prev?.spo2By30Min ?? const []);
    final mergedBpSys = mergeSeries(
      snap.bloodPressureBy30Min.map((e) => e.isValid ? e.systolic : 0).toList(),
      prev?.bpSystolicBy30Min ?? const [],
    );
    final mergedBpDia = mergeSeries(
      snap.bloodPressureBy30Min.map((e) => e.isValid ? e.diastolic : 0).toList(),
      prev?.bpDiastolicBy30Min ?? const [],
    );

    int? lastNonZero(List<int> list) {
      for (var i = list.length - 1; i >= 0; i--) {
        if (list[i] > 0) return list[i];
      }
      return null;
    }

    final latestHrVal = (snap.activity?.heartRateBpm ?? 0) > 0
        ? snap.activity!.heartRateBpm
        : (lastNonZero(mergedHr) ?? prev?.heartRateBpm ?? 0);
    final latestSpo2Val = lastNonZero(mergedSpo2) ?? prev?.spo2Percent;
    final latestSysVal = lastNonZero(mergedBpSys) ?? prev?.bpSystolic;
    final latestDiaVal = lastNonZero(mergedBpDia) ?? prev?.bpDiastolic;

    final updated = DailyHealthRecord(
      dateKey: dateKey,
      deviceMac: mac,
      steps: snap.activity?.steps ?? prev?.steps ?? 0,
      caloriesKcal: snap.activity?.caloriesKcal ?? prev?.caloriesKcal ?? 0,
      distanceKm: snap.activity?.distanceKm ?? prev?.distanceKm ?? 0,
      heartRateBpm: latestHrVal,
      sleepTotalMinutes: latestSleep?.totalMinutes ?? prev?.sleepTotalMinutes ?? 0,
      sleepDeepMinutes: latestSleep?.deepMinutes ?? prev?.sleepDeepMinutes ?? 0,
      sleepLightMinutes: latestSleep?.lightMinutes ?? prev?.sleepLightMinutes ?? 0,
      batteryPercent: snap.battery?.levelPercent ?? prev?.batteryPercent,
      spo2Percent: latestSpo2Val,
      bpSystolic: latestSysVal,
      bpDiastolic: latestDiaVal,
      stepsBy30Min: mergedSteps,
      heartRateBy30Min: mergedHr,
      spo2By30Min: mergedSpo2,
      bpSystolicBy30Min: mergedBpSys,
      bpDiastolicBy30Min: mergedBpDia,
      updatedAt: now,
    );

    if (existingIdx >= 0) {
      _history[existingIdx] = updated;
    } else {
      _history.insert(0, updated);
      if (_history.length > 365) {
        _history.removeLast();
      }
    }
    _history.sort((a, b) => b.dateKey.compareTo(a.dateKey));

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kHistoryKey,
      jsonEncode(_history.map((e) => e.toJson()).toList()),
    );
    notifyListeners();
  }
}
