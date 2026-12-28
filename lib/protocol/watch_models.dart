// Modelos de dados reais lidos do relógio Ultra5 / Ultra5 Pro
// e serializáveis em JSON para exportação aberta (Webhook HTTP / Health Sync).

class BatteryInfo {
  final int levelPercent;
  final bool isCharging;
  final DateTime updatedAt;

  const BatteryInfo({
    required this.levelPercent,
    required this.isCharging,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'level_percent': levelPercent,
        'is_charging': isCharging,
        'updated_at': updatedAt.toIso8601String(),
      };
}

class DeviceCapabilities {
  final int lcdHeight;
  final int lcdWidth;
  final int previewHeight;
  final int previewWidth;

  const DeviceCapabilities({
    required this.lcdHeight,
    required this.lcdWidth,
    required this.previewHeight,
    required this.previewWidth,
  });

  Map<String, dynamic> toJson() => {
        'lcd_width': lcdWidth,
        'lcd_height': lcdHeight,
        'preview_width': previewWidth,
        'preview_height': previewHeight,
      };
}

class DailyActivityTotals {
  final int steps;
  final double caloriesKcal;
  final double distanceKm;
  final int heartRateBpm;
  final DateTime updatedAt;

  const DailyActivityTotals({
    required this.steps,
    required this.caloriesKcal,
    required this.distanceKm,
    required this.heartRateBpm,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'steps': steps,
        'calories_kcal': caloriesKcal,
        'distance_km': distanceKm,
        'heart_rate_bpm': heartRateBpm,
        'updated_at': updatedAt.toIso8601String(),
      };
}

class SleepStageSegment {
  /// 0 = acordado/pré-sono, 1 = sono leve, 2 = sono profundo
  final int type;
  final int durationMinutes;

  const SleepStageSegment({
    required this.type,
    required this.durationMinutes,
  });

  String get label {
    switch (type) {
      case 1:
        return 'light';
      case 2:
        return 'deep';
      default:
        return 'awake';
    }
  }

  Map<String, dynamic> toJson() => {
        'stage': label,
        'type_code': type,
        'duration_minutes': durationMinutes,
      };
}

class SleepRecord {
  final int lightMinutes;
  final int deepMinutes;
  final DateTime startTime;
  final DateTime endTime;
  final List<SleepStageSegment> segments;

  const SleepRecord({
    required this.lightMinutes,
    required this.deepMinutes,
    required this.startTime,
    required this.endTime,
    required this.segments,
  });

  int get totalMinutes => lightMinutes + deepMinutes;

  Map<String, dynamic> toJson() => {
        'start_time': startTime.toIso8601String(),
        'end_time': endTime.toIso8601String(),
        'total_minutes': totalMinutes,
        'light_minutes': lightMinutes,
        'deep_minutes': deepMinutes,
        'segments': segments.map((s) => s.toJson()).toList(),
      };
}

class BlePacketLog {
  final DateTime timestamp;
  final bool isTx;
  final String hex;
  final String summary;

  const BlePacketLog({
    required this.timestamp,
    required this.isTx,
    required this.hex,
    required this.summary,
  });
}

class WeatherForecastDay {
  /// 0 = domingo, 1 = segunda, ..., 6 = sábado
  final int dayOfWeek;
  final int conditionCode;
  final int tempMaxC;
  final int tempMinC;
  final int pressureHpa;
  final int uvIndex;
  final int humidityPercent;

  const WeatherForecastDay({
    required this.dayOfWeek,
    required this.conditionCode,
    required this.tempMaxC,
    required this.tempMinC,
    this.pressureHpa = 1013,
    this.uvIndex = 5,
    this.humidityPercent = 65,
  });
}

class DialPushStartAck {
  final int dialType;
  final int fileSize;
  final int totalPackets;

  const DialPushStartAck({
    required this.dialType,
    required this.fileSize,
    required this.totalPackets,
  });
}

class WatchAlarm {
  final int slot; // 0..3
  final bool enabled;
  final int repeatMask; // ex.: 0x03 ou dias da semana
  final int flags; // ex.: 0x10
  final int hour; // 0..23
  final int minute; // 0..59

  const WatchAlarm({
    required this.slot,
    required this.enabled,
    this.repeatMask = 0x03,
    this.flags = 0x10,
    required this.hour,
    required this.minute,
  });

  WatchAlarm copyWith({
    bool? enabled,
    int? repeatMask,
    int? flags,
    int? hour,
    int? minute,
  }) =>
      WatchAlarm(
        slot: slot,
        enabled: enabled ?? this.enabled,
        repeatMask: repeatMask ?? this.repeatMask,
        flags: flags ?? this.flags,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
      );

  String get formattedTime =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

class BloodPressureReading {
  final int systolic;
  final int diastolic;

  const BloodPressureReading({
    required this.systolic,
    required this.diastolic,
  });

  bool get isValid => systolic > 0 && diastolic > 0;

  Map<String, dynamic> toJson() => {
        'systolic': systolic,
        'diastolic': diastolic,
      };
}

class UserPhysicalProfile {
  final bool isMale;
  final int heightCm;
  final int weightKg;
  final int birthYear;
  final int birthMonth;
  final int birthDay;

  const UserPhysicalProfile({
    this.isMale = true,
    this.heightCm = 175,
    this.weightKg = 75,
    this.birthYear = 1995,
    this.birthMonth = 1,
    this.birthDay = 1,
  });

  int ageAt(DateTime now) {
    var age = now.year - birthYear;
    if (now.month < birthMonth ||
        (now.month == birthMonth && now.day < birthDay)) {
      age--;
    }
    return age.clamp(10, 120);
  }

  UserPhysicalProfile copyWith({
    bool? isMale,
    int? heightCm,
    int? weightKg,
    int? birthYear,
    int? birthMonth,
    int? birthDay,
  }) =>
      UserPhysicalProfile(
        isMale: isMale ?? this.isMale,
        heightCm: heightCm ?? this.heightCm,
        weightKg: weightKg ?? this.weightKg,
        birthYear: birthYear ?? this.birthYear,
        birthMonth: birthMonth ?? this.birthMonth,
        birthDay: birthDay ?? this.birthDay,
      );

  Map<String, dynamic> toJson() => {
        'is_male': isMale,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'birth_year': birthYear,
        'birth_month': birthMonth,
        'birth_day': birthDay,
      };

  factory UserPhysicalProfile.fromJson(Map<String, dynamic> m) =>
      UserPhysicalProfile(
        isMale: (m['is_male'] as bool?) ?? true,
        heightCm: (m['height_cm'] as num?)?.toInt() ?? 175,
        weightKg: (m['weight_kg'] as num?)?.toInt() ?? 75,
        birthYear: (m['birth_year'] as num?)?.toInt() ?? 1995,
        birthMonth: (m['birth_month'] as num?)?.toInt() ?? 1,
        birthDay: (m['birth_day'] as num?)?.toInt() ?? 1,
      );
}

class WatchPreferences {
  final bool is24Hour;
  final bool useMetricKm;
  final bool useCelsius;
  final int languageCode; // 0x03 = Português (confirmado no Ultra5)

  const WatchPreferences({
    this.is24Hour = true,
    this.useMetricKm = true,
    this.useCelsius = true,
    this.languageCode = 0x03,
  });

  WatchPreferences copyWith({
    bool? is24Hour,
    bool? useMetricKm,
    bool? useCelsius,
    int? languageCode,
  }) =>
      WatchPreferences(
        is24Hour: is24Hour ?? this.is24Hour,
        useMetricKm: useMetricKm ?? this.useMetricKm,
        useCelsius: useCelsius ?? this.useCelsius,
        languageCode: languageCode ?? this.languageCode,
      );

  Map<String, dynamic> toJson() => {
        'is_24_hour': is24Hour,
        'use_metric_km': useMetricKm,
        'use_celsius': useCelsius,
        'language_code': languageCode,
      };

  factory WatchPreferences.fromJson(Map<String, dynamic> m) => WatchPreferences(
        is24Hour: (m['is_24_hour'] as bool?) ?? true,
        useMetricKm: (m['use_metric_km'] as bool?) ?? true,
        useCelsius: (m['use_celsius'] as bool?) ?? true,
        languageCode: (m['language_code'] as num?)?.toInt() ?? 0x03,
      );
}

class NotificationPreferences {
  final bool enabled;
  final bool calls;
  final bool sms;
  final bool whatsapp;
  final bool telegram;
  final bool instagram;
  final bool email;
  final bool otherApps;

  const NotificationPreferences({
    this.enabled = false,
    this.calls = true,
    this.sms = true,
    this.whatsapp = true,
    this.telegram = true,
    this.instagram = false,
    this.email = false,
    this.otherApps = false,
  });

  /// Bitmask compatível com `BC 7D 02 04 <u32 LE>` observado nas capturas reais (`0x01DE`).
  int toWatchBitmask() {
    if (!enabled) return 0;
    var mask = 0;
    if (calls) mask |= 0x0002;
    if (sms) mask |= 0x0004;
    if (whatsapp) mask |= 0x0008;
    if (instagram) mask |= 0x0010;
    if (telegram) mask |= 0x0040;
    if (email) mask |= 0x0080;
    if (otherApps) mask |= 0x0100;
    return mask;
  }

  NotificationPreferences copyWith({
    bool? enabled,
    bool? calls,
    bool? sms,
    bool? whatsapp,
    bool? telegram,
    bool? instagram,
    bool? email,
    bool? otherApps,
  }) =>
      NotificationPreferences(
        enabled: enabled ?? this.enabled,
        calls: calls ?? this.calls,
        sms: sms ?? this.sms,
        whatsapp: whatsapp ?? this.whatsapp,
        telegram: telegram ?? this.telegram,
        instagram: instagram ?? this.instagram,
        email: email ?? this.email,
        otherApps: otherApps ?? this.otherApps,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'calls': calls,
        'sms': sms,
        'whatsapp': whatsapp,
        'telegram': telegram,
        'instagram': instagram,
        'email': email,
        'other_apps': otherApps,
      };

  factory NotificationPreferences.fromJson(Map<String, dynamic> m) =>
      NotificationPreferences(
        enabled: (m['enabled'] as bool?) ?? false,
        calls: (m['calls'] as bool?) ?? true,
        sms: (m['sms'] as bool?) ?? true,
        whatsapp: (m['whatsapp'] as bool?) ?? true,
        telegram: (m['telegram'] as bool?) ?? true,
        instagram: (m['instagram'] as bool?) ?? false,
        email: (m['email'] as bool?) ?? false,
        otherApps: (m['other_apps'] as bool?) ?? false,
      );
}

/// Snapshot consolidado pronto para envio via Webhook HTTP ou exportação local.
class WatchHealthSnapshot {
  final String? deviceName;
  final String? deviceMac;
  final String? hardwareModel;
  final String? firmwareVersion;
  final DeviceCapabilities? capabilities;
  final BatteryInfo? battery;
  final DailyActivityTotals? activity;
  final List<int> stepsBy30Min;
  final List<int> heartRateBy30Min;
  final List<int> spo2By30Min;
  final List<BloodPressureReading> bloodPressureBy30Min;
  final List<SleepRecord> sleepRecords;
  final DateTime capturedAt;

  const WatchHealthSnapshot({
    this.deviceName,
    this.deviceMac,
    this.hardwareModel,
    this.firmwareVersion,
    this.capabilities,
    this.battery,
    this.activity,
    this.stepsBy30Min = const [],
    this.heartRateBy30Min = const [],
    this.spo2By30Min = const [],
    this.bloodPressureBy30Min = const [],
    this.sleepRecords = const [],
    required this.capturedAt,
  });

  Map<String, dynamic> toHealthPayload({String? deviceAlias}) => {
        'schema_version': 'open-ultra.health.v1',
        'source': 'open-ultra',
        'captured_at': capturedAt.toIso8601String(),
        'device': {
          'alias': deviceAlias,
          'name': deviceName,
          'mac': deviceMac,
          'model': hardwareModel,
          'firmware': firmwareVersion,
          'capabilities': capabilities?.toJson(),
        },
        'battery': battery?.toJson(),
        'activity': activity?.toJson(),
        'series_30min': {
          'steps': stepsBy30Min,
          'heart_rate_bpm': heartRateBy30Min,
          'spo2_percent': spo2By30Min,
          'blood_pressure': bloodPressureBy30Min
              .where((e) => e.isValid)
              .map((e) => e.toJson())
              .toList(),
        },
        'sleep': sleepRecords.map((s) => s.toJson()).toList(),
      };
}
