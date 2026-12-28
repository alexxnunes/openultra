import 'dart:convert';
import 'dart:typed_data';

import 'bc_frame.dart';
import 'watch_models.dart';

/// Parsers e builders do protocolo BC validados contra capturas reais do Ultra5.
abstract final class BcParser {
  static int _u16le(Uint8List b, int off) => b[off] | (b[off + 1] << 8);

  static int _u32le(Uint8List b, int off) =>
      b[off] | (b[off + 1] << 8) | (b[off + 2] << 16) | (b[off + 3] << 24);

  /// `0x3E`: Versão de firmware (ASCII, ex.: "NJ-FAP-2.0.4").
  static String? parseFirmwareVersion(BcFrame frame) {
    if (frame.cmd != BcOpcode.firmwareVersion || frame.payload.isEmpty) {
      return null;
    }
    return utf8.decode(frame.payload, allowMalformed: true).trim();
  }

  /// `0x3C`: Modelo/Hardware ID (ASCII, ex.: "FAP").
  static String? parseDeviceModel(BcFrame frame) {
    if (frame.cmd != BcOpcode.deviceModel || frame.payload.isEmpty) {
      return null;
    }
    return utf8.decode(frame.payload, allowMalformed: true).trim();
  }

  /// `0x48`: Bateria. Ex.: `BC480305 2A 24 0E 00 00 5C` -> 42%, charge=0.
  static BatteryInfo? parseBattery(BcFrame frame, {DateTime? now}) {
    if (frame.cmd != BcOpcode.battery || frame.payload.length < 5) {
      return null;
    }
    final level = frame.payload[0].clamp(0, 100);
    final charging = frame.payload[4] != 0;
    return BatteryInfo(
      levelPercent: level,
      isCharging: charging,
      updatedAt: now ?? DateTime.now(),
    );
  }

  /// `0x79`: Capacidades do relógio (`BleDeviceFun`).
  /// Primeiros 8 bytes: 4 × uint16 LE (lcdHeight, lcdWidth, previewHeight, previewWidth).
  static DeviceCapabilities? parseCapabilities(BcFrame frame) {
    if (frame.cmd != BcOpcode.deviceCapabilities || frame.payload.length < 8) {
      return null;
    }
    return DeviceCapabilities(
      lcdHeight: _u16le(frame.payload, 0),
      lcdWidth: _u16le(frame.payload, 2),
      previewHeight: _u16le(frame.payload, 4),
      previewWidth: _u16le(frame.payload, 6),
    );
  }

  /// `0x69`: Totais de atividade do dia (20 bytes).
  /// Validado contra `cmdID: 2203`:
  /// - [0..3]: steps (uint32 LE)
  /// - [4..7]: calories × 10 (uint32 LE) -> kcal = val / 10.0
  /// - [8..11]: distance × 10000 km? (ex.: 2744 -> 0.27 km => val / 10000.0 km)
  /// - [12..15]: heart rate bpm (uint32 LE)
  static DailyActivityTotals? parseDailyTotals(BcFrame frame, {DateTime? now}) {
    if (frame.cmd != BcOpcode.dailyTotals || frame.payload.length < 16) {
      return null;
    }
    final steps = _u32le(frame.payload, 0);
    final calRaw = _u32le(frame.payload, 4);
    final distRaw = _u32le(frame.payload, 8);
    final hr = _u32le(frame.payload, 12);
    return DailyActivityTotals(
      steps: steps,
      caloriesKcal: (calRaw / 10.0),
      distanceKm: (distRaw / 10000.0),
      heartRateBpm: hr,
      updatedAt: now ?? DateTime.now(),
    );
  }

  /// `0x51`: Notificação em tempo real de atividade (16 bytes: 4 × uint32 LE).
  static DailyActivityTotals? parseRealtimeActivity(
    BcFrame frame, {
    DateTime? now,
    int previousHeartRate = 0,
  }) {
    if (frame.cmd != BcOpcode.realtimeActivity || frame.payload.length < 16) {
      return null;
    }
    final steps = _u32le(frame.payload, 0);
    final distRaw = _u32le(frame.payload, 4);
    final calRaw = _u32le(frame.payload, 8);
    return DailyActivityTotals(
      steps: steps,
      caloriesKcal: (calRaw / 10.0),
      distanceKm: (distRaw / 10000.0),
      heartRateBpm: previousHeartRate,
      updatedAt: now ?? DateTime.now(),
    );
  }

  /// `0x4A`: Passos por slot de 30 minutos (48 × uint16 LE = 96 bytes).
  static List<int>? parseSteps30Min(BcFrame frame) {
    if (frame.cmd != BcOpcode.steps30Min || frame.payload.length < 96) {
      return null;
    }
    return List<int>.generate(48, (i) => _u16le(frame.payload, i * 2));
  }

  /// `0x5F` / `0x60`: Série diária de 48 slots de 30 minutos (1 byte/slot).
  static List<int>? parseSeries48Bytes(BcFrame frame) {
    if (frame.payload.length < 48) return null;
    return List<int>.generate(48, (i) => frame.payload[i]);
  }

  /// `0x6B`: Série diária de Pressão Arterial (48 pares × 2B = 96 bytes: sistólica, diastólica).
  static List<BloodPressureReading>? parseBloodPressureSeries(BcFrame frame) {
    if (frame.cmd != BcOpcode.bloodPressureSeries || frame.payload.length < 96) {
      return null;
    }
    return List<BloodPressureReading>.generate(
      48,
      (i) => BloodPressureReading(
        systolic: frame.payload[i * 2],
        diastolic: frame.payload[i * 2 + 1],
      ),
    );
  }

  /// `0x4F`: Histórico de sono.
  /// Validado contra `cmdID: 2403`:
  /// - [0..3]: uint32 LE (aux)
  /// - [4..7]: uint32 LE lightMinutes
  /// - [8..11]: uint32 LE deepMinutes
  /// - [12..15]: uint32 LE startTime (Unix em horário local do relógio)
  /// - [16..19]: uint32 LE endTime (Unix em horário local do relógio)
  /// - [20..]: pares (type, durationMinutes)
  static SleepRecord? parseSleepRecord(BcFrame frame) {
    if (frame.cmd != BcOpcode.sleepHistory || frame.payload.length < 20) {
      return null;
    }
    final lightMin = _u32le(frame.payload, 4);
    final deepMin = _u32le(frame.payload, 8);
    final startSec = _u32le(frame.payload, 12);
    final endSec = _u32le(frame.payload, 16);

    final segments = <SleepStageSegment>[];
    for (var i = 20; i + 1 < frame.payload.length; i += 2) {
      final type = frame.payload[i];
      final dur = frame.payload[i + 1];
      if (dur > 0) {
        segments.add(SleepStageSegment(type: type, durationMinutes: dur));
      }
    }

    // O relógio armazena o epoch somado ao fuso local; convertemos via UTC para preservar hora local.
    final start = DateTime.fromMillisecondsSinceEpoch(
      startSec * 1000,
      isUtc: true,
    );
    final end = DateTime.fromMillisecondsSinceEpoch(
      endSec * 1000,
      isUtc: true,
    );

    return SleepRecord(
      lightMinutes: lightMin,
      deepMinutes: deepMin,
      startTime: start,
      endTime: end,
      segments: segments,
    );
  }

  // --- Builders de comandos App -> Relógio ---

  /// `0x41`: Perfil físico do usuário (`9` bytes).
  /// Exemplo validado (`170 cm`, `70 kg`, `15/05/1990`): `BC410209 01 AA 46 24 0F 05 C607 00 F6`:
  /// `[sex, heightCm, weightKg, age, birthDay, birthMonth, birthYearLo, birthYearHi, 0x00]`.
  static BcFrame buildUserProfile(
    UserPhysicalProfile profile, {
    DateTime? now,
  }) {
    final age = profile.ageAt(now ?? DateTime.now());
    final year = profile.birthYear.clamp(1920, 2025);
    return BcFrame.build(
      cmd: BcOpcode.userProfile,
      direction: BcDirection.write,
      payload: [
        profile.isMale ? 0x01 : 0x00,
        profile.heightCm.clamp(100, 240),
        profile.weightKg.clamp(30, 220),
        age & 0xFF,
        profile.birthDay.clamp(1, 31),
        profile.birthMonth.clamp(1, 12),
        year & 0xFF,
        (year >> 8) & 0xFF,
        0x00,
      ],
    );
  }

  /// `0x42`: Unidade de distância (`0x00` = km, `0x01` = milhas).
  static BcFrame buildDistanceUnit({required bool metricKm}) {
    return BcFrame.build(
      cmd: BcOpcode.distanceUnit,
      direction: BcDirection.write,
      payload: [metricKm ? 0x00 : 0x01],
    );
  }

  /// `0x44`: Formato de hora (`0x00` = 24h, `0x01` = 12h).
  static BcFrame buildTimeFormat({required bool is24Hour}) {
    return BcFrame.build(
      cmd: BcOpcode.timeFormat,
      direction: BcDirection.write,
      payload: [is24Hour ? 0x00 : 0x01],
    );
  }

  /// `0x45`: Unidade de temperatura (`0x00` = °C, `0x01` = °F).
  static BcFrame buildTempUnit({required bool celsius}) {
    return BcFrame.build(
      cmd: BcOpcode.tempUnit,
      direction: BcDirection.write,
      payload: [celsius ? 0x00 : 0x01],
    );
  }

  /// `0x46`: Idioma do relógio (`0x03` = Português, `0x00` = Inglês).
  static BcFrame buildLanguage(int languageCode) {
    return BcFrame.build(
      cmd: BcOpcode.language,
      direction: BcDirection.write,
      payload: [languageCode & 0xFF],
    );
  }

  /// `0x7D`: Máscara de canais de notificação habilitados (`uint32 LE`).
  /// Validado contra captura real `BC7D0204 DE 01 00 00 DF`.
  static BcFrame buildNotificationMask(int bitmask) {
    final payload = Uint8List(4);
    payload[0] = bitmask & 0xFF;
    payload[1] = (bitmask >> 8) & 0xFF;
    payload[2] = (bitmask >> 16) & 0xFF;
    payload[3] = (bitmask >> 24) & 0xFF;
    return BcFrame.build(
      cmd: BcOpcode.notificationMask,
      direction: BcDirection.write,
      payload: payload,
    );
  }

  /// `0x4C`: Envia notificação de aplicativo ao relógio (tipo + título + mensagem UTF-8).
  static BcFrame buildPushNotification({
    required int appType,
    required String title,
    required String message,
  }) {
    final cleanTitle = title.trim();
    final cleanMsg = message.trim();
    final combined = cleanTitle.isNotEmpty && cleanMsg.isNotEmpty
        ? '$cleanTitle: $cleanMsg'
        : (cleanMsg.isNotEmpty ? cleanMsg : cleanTitle);
    final textBytes = utf8.encode(combined).take(120).toList();
    return BcFrame.build(
      cmd: BcOpcode.pushNotification,
      direction: BcDirection.write,
      payload: [appType & 0xFF, ...textBytes],
    );
  }

  /// `0x43`: Sincroniza data/hora local no relógio (`uint32 LE`).
  static BcFrame buildSyncTime(DateTime localTime) {
    // No protocolo observado (`BC430204 9C57266B 84`), o relógio recebe Unix epoch ajustado pelo offset local.
    final adjustedSec =
        (localTime.millisecondsSinceEpoch ~/ 1000) +
        localTime.timeZoneOffset.inSeconds;
    final payload = Uint8List(4);
    payload[0] = adjustedSec & 0xFF;
    payload[1] = (adjustedSec >> 8) & 0xFF;
    payload[2] = (adjustedSec >> 16) & 0xFF;
    payload[3] = (adjustedSec >> 24) & 0xFF;
    return BcFrame.build(
      cmd: BcOpcode.syncTime,
      direction: BcDirection.write,
      payload: payload,
    );
  }

  /// `0x49`: Define meta diária de passos (`uint32 LE`).
  static BcFrame buildStepGoal(int steps) {
    final v = steps.clamp(1000, 100000);
    final payload = Uint8List(4);
    payload[0] = v & 0xFF;
    payload[1] = (v >> 8) & 0xFF;
    payload[2] = (v >> 16) & 0xFF;
    payload[3] = (v >> 24) & 0xFF;
    return BcFrame.build(
      cmd: BcOpcode.stepGoal,
      direction: BcDirection.write,
      payload: payload,
    );
  }

  /// `0x53`: Envia clima atual (código da condição + temperatura °C).
  /// Ex. capturado: `BC530202 02 19 1B` (condição=2, temp=25°C).
  static BcFrame buildCurrentWeather({
    required int conditionCode,
    required int temperatureCelsius,
  }) {
    final tempByte = temperatureCelsius & 0xFF;
    return BcFrame.build(
      cmd: BcOpcode.weatherCurrent,
      direction: BcDirection.write,
      payload: [conditionCode & 0xFF, tempByte],
    );
  }

  /// `0x83`: Envia nome do usuário (ASCII).
  static BcFrame buildUserName(String name) {
    final bytes = utf8.encode(name.trim());
    return BcFrame.build(
      cmd: BcOpcode.userName,
      direction: BcDirection.write,
      payload: bytes.take(20).toList(),
    );
  }

  /// `0xDA`: Sinalização de estado de conexão (`0x01` ativo / `0x00` ocioso).
  static BcFrame buildConnectionState({required bool active}) {
    return BcFrame.build(
      cmd: BcOpcode.connectionState,
      direction: BcDirection.write,
      payload: [active ? 0x01 : 0x00],
    );
  }

  /// `0x00`: Encontrar relógio (`BC0002010000` iniciar / `BC0002010101` parar).
  static BcFrame buildFindWatch({required bool start}) {
    return BcFrame.build(
      cmd: BcOpcode.findWatch,
      direction: BcDirection.write,
      payload: [start ? 0x00 : 0x01],
    );
  }

  /// `0x52`: Previsão do tempo de 7 dias (`7 × 16 = 112` bytes).
  /// Validado contra `logs_2026-11-11.txt` linha 773.
  static BcFrame buildWeatherForecast7Days(List<WeatherForecastDay> days) {
    final payload = Uint8List(7 * 16);
    for (var i = 0; i < 7; i++) {
      final d = i < days.length
          ? days[i]
          : WeatherForecastDay(
              dayOfWeek: i % 7,
              conditionCode: 2,
              tempMaxC: 28,
              tempMinC: 18,
            );
      final off = i * 16;
      payload[off + 0] = d.dayOfWeek & 0xFF;
      payload[off + 1] = d.conditionCode & 0xFF;
      payload[off + 2] = d.tempMaxC & 0xFF;
      payload[off + 3] = d.tempMinC & 0xFF;
      payload[off + 4] = d.pressureHpa & 0xFF;
      payload[off + 5] = (d.pressureHpa >> 8) & 0xFF;
      payload[off + 6] = d.uvIndex & 0xFF;
      payload[off + 7] = d.humidityPercent & 0xFF;
      payload[off + 8] = 0x00;
      payload[off + 9] = 0x01;
      payload[off + 10] = 0xC0;
      payload[off + 11] = 0x5D;
      payload[off + 12] = 0x02;
      payload[off + 13] = 0x00;
      payload[off + 14] = 0x00;
      payload[off + 15] = 0x00;
    }
    return BcFrame.build(
      cmd: BcOpcode.weatherForecast,
      direction: BcDirection.write,
      payload: payload,
    );
  }

  /// `0xC8`: Solicita início de transferência de Smartface (`BCSDIAL`).
  /// `totalPackets = ceil(fileSize / 230)`.
  static BcFrame buildDialPushStart({
    required int fileSize,
    int dialType = 0x01,
    int chunkSize = 230,
  }) {
    final totalPkts = (fileSize + chunkSize - 1) ~/ chunkSize;
    final payload = Uint8List(7);
    payload[0] = dialType & 0xFF;
    payload[1] = fileSize & 0xFF;
    payload[2] = (fileSize >> 8) & 0xFF;
    payload[3] = (fileSize >> 16) & 0xFF;
    payload[4] = (fileSize >> 24) & 0xFF;
    payload[5] = totalPkts & 0xFF;
    payload[6] = (totalPkts >> 8) & 0xFF;
    return BcFrame.build(
      cmd: BcOpcode.dialPushStart,
      direction: BcDirection.write,
      payload: payload,
    );
  }

  /// `0xC9`: Pacote de dados da Smartface (índice u16 LE + até 230 bytes).
  static BcFrame buildDialPushChunk({
    required int packetIndex,
    required Uint8List data,
  }) {
    final payload = Uint8List(2 + data.length);
    payload[0] = packetIndex & 0xFF;
    payload[1] = (packetIndex >> 8) & 0xFF;
    payload.setRange(2, 2 + data.length, data);
    return BcFrame.build(
      cmd: BcOpcode.dialPushChunk,
      direction: BcDirection.write,
      payload: payload,
    );
  }

  /// `0x72`: Blocos de 16 KB restantes para apagar na Flash durante envio de mostrador.
  static int? parseFlashEraseRemaining(BcFrame frame) {
    if (frame.cmd != BcOpcode.flashEraseStatus || frame.payload.length < 2) {
      return null;
    }
    return _u16le(frame.payload, 0);
  }

  /// `0xC8`: Confirmação do relógio de início do envio de Smartface.
  static DialPushStartAck? parseDialPushStartAck(BcFrame frame) {
    if (frame.cmd != BcOpcode.dialPushStart || frame.payload.length < 7) {
      return null;
    }
    return DialPushStartAck(
      dialType: frame.payload[0],
      fileSize: _u32le(frame.payload, 1),
      totalPackets: _u16le(frame.payload, 5),
    );
  }

  /// `0xCA`: Confirmação final de transferência de Smartface (`00 00 00` = sucesso).
  static bool? parseDialPushDoneSuccess(BcFrame frame) {
    if (frame.cmd != BcOpcode.dialPushDone || frame.payload.isEmpty) {
      return null;
    }
    return frame.payload[0] == 0x00;
  }

  /// `0xCA` TX: Comando final para aplicar a Smartface após `BC CA 03 03 000000 00`.
  /// Validado no `btsnoop_hci.log`: `BCCA02010505`.
  static BcFrame buildDialPushApply() {
    return BcFrame.build(
      cmd: BcOpcode.dialPushDone,
      direction: BcDirection.write,
      payload: const [0x05],
    );
  }

  /// `0x5A` query: lê os 4 slots de alarme (`BC5A0101FFFF`).
  static BcFrame buildReadAlarms() {
    return BcFrame.query(BcOpcode.alarms, payload: const [0xFF]);
  }

  /// `0x5A` parse: 21 bytes = `0xFF` + 4 slots de 5 bytes (`enabled, repeat, flags, hour, min`).
  static List<WatchAlarm>? parseAlarms(BcFrame frame) {
    if (frame.cmd != BcOpcode.alarms || frame.payload.length < 21) {
      return null;
    }
    final list = <WatchAlarm>[];
    for (var slot = 0; slot < 4; slot++) {
      final off = 1 + slot * 5;
      final enabled = frame.payload[off] != 0;
      final repeat = frame.payload[off + 1];
      final flags = frame.payload[off + 2];
      final hour = frame.payload[off + 3].clamp(0, 23);
      final minute = frame.payload[off + 4].clamp(0, 59);
      list.add(
        WatchAlarm(
          slot: slot,
          enabled: enabled,
          repeatMask: repeat == 0 ? 0x03 : repeat,
          flags: flags == 0 ? 0x10 : flags,
          hour: hour,
          minute: minute,
        ),
      );
    }
    return list;
  }

  /// `0x5A` write: grava os 4 slots de alarme (`BC5A0215FF` + `4 × 5B`).
  static BcFrame buildWriteAlarms(List<WatchAlarm> alarms) {
    final payload = Uint8List(21);
    payload[0] = 0xFF;
    for (var slot = 0; slot < 4; slot++) {
      final match = alarms.where((a) => a.slot == slot);
      if (match.isEmpty) continue;
      final a = match.first;
      final off = 1 + slot * 5;
      payload[off] = a.enabled ? 0x01 : 0x00;
      payload[off + 1] = a.enabled ? (a.repeatMask & 0xFF) : 0x00;
      payload[off + 2] = a.enabled ? (a.flags & 0xFF) : 0x00;
      payload[off + 3] = a.enabled ? (a.hour & 0xFF) : 0x00;
      payload[off + 4] = a.enabled ? (a.minute & 0xFF) : 0x00;
    }
    return BcFrame.build(
      cmd: BcOpcode.alarms,
      direction: BcDirection.write,
      payload: payload,
    );
  }

  /// Descrição legível de um frame para o console de diagnóstico.
  static String describeFrame(BcFrame frame) {
    switch (frame.cmd) {
      case BcOpcode.findWatch:
        final start = frame.payload.isNotEmpty && frame.payload[0] == 0x00;
        return start ? 'Encontrar relógio (tocar)' : 'Encontrar relógio (parar)';
      case BcOpcode.deviceModel:
        return frame.direction == BcDirection.notify
            ? 'Modelo: ${parseDeviceModel(frame)}'
            : 'Consultar modelo';
      case BcOpcode.firmwareVersion:
        return frame.direction == BcDirection.notify
            ? 'Firmware: ${parseFirmwareVersion(frame)}'
            : 'Consultar firmware';
      case BcOpcode.userProfile:
        return 'Atualizar perfil físico';
      case BcOpcode.distanceUnit:
        return 'Unidade de distância (km/mi)';
      case BcOpcode.timeFormat:
        return 'Formato de hora (12h/24h)';
      case BcOpcode.tempUnit:
        return 'Unidade de temperatura (°C/°F)';
      case BcOpcode.language:
        return 'Idioma do relógio';
      case BcOpcode.notificationMask:
        return 'Canais de notificação';
      case BcOpcode.pushNotification:
        return 'Enviar notificação';
      case BcOpcode.bloodPressureSeries:
        return frame.direction == BcDirection.notify
            ? 'Série Pressão Arterial (48 slots)'
            : 'Consultar Pressão Arterial';
      case BcOpcode.syncTime:
        return 'Sincronizar data/hora';
      case BcOpcode.battery:
        if (frame.direction == BcDirection.notify) {
          final b = parseBattery(frame);
          if (b != null) {
            return 'Bateria: ${b.levelPercent}%${b.isCharging ? ' (carregando)' : ''}';
          }
        }
        return 'Consultar bateria';
      case BcOpcode.stepGoal:
        return 'Definir meta de passos';
      case BcOpcode.steps30Min:
        return frame.direction == BcDirection.notify
            ? 'Passos (48 slots × 30min)'
            : 'Consultar passos 30min';
      case BcOpcode.sleepHistory:
        if (frame.direction == BcDirection.notify) {
          final s = parseSleepRecord(frame);
          if (s != null) {
            return 'Sono: ${s.totalMinutes}min (leve ${s.lightMinutes}m / prof ${s.deepMinutes}m)';
          }
        }
        return 'Consultar histórico de sono';
      case BcOpcode.realtimeActivity:
        final a = parseRealtimeActivity(frame);
        return a != null
            ? 'Tempo real: ${a.steps} passos'
            : 'Atividade tempo real';
      case BcOpcode.weatherForecast:
        return 'Enviar previsão de 7 dias';
      case BcOpcode.weatherCurrent:
        return frame.direction == BcDirection.notify
            ? 'Relógio pediu atualização de clima'
            : 'Enviar clima atual';
      case BcOpcode.alarms:
        return frame.direction == BcDirection.notify
            ? 'Alarmes recebidos (4 slots)'
            : (frame.direction == BcDirection.write
                ? 'Salvar alarmes'
                : 'Consultar alarmes');
      case BcOpcode.heartRateSeries:
        return frame.direction == BcDirection.notify
            ? 'Série FC (48 slots)'
            : 'Consultar série FC';
      case BcOpcode.spo2Series:
        return frame.direction == BcDirection.notify
            ? 'Série SpO2 (48 slots)'
            : 'Consultar série SpO2';
      case BcOpcode.dailyTotals:
        if (frame.direction == BcDirection.notify) {
          final a = parseDailyTotals(frame);
          if (a != null) {
            return 'Totais: ${a.steps} passos, ${a.caloriesKcal.toStringAsFixed(1)} kcal, ${a.distanceKm.toStringAsFixed(2)} km, ${a.heartRateBpm} bpm';
          }
        }
        return 'Consultar totais do dia';
      case BcOpcode.flashEraseStatus:
        final rem = parseFlashEraseRemaining(frame);
        return rem != null
            ? 'Flash: apagando blocos (restam $rem × 16KB)'
            : 'Status Flash';
      case BcOpcode.deviceCapabilities:
        if (frame.direction == BcDirection.notify) {
          final c = parseCapabilities(frame);
          if (c != null) {
            return 'Tela ${c.lcdWidth}x${c.lcdHeight} (preview ${c.previewWidth}x${c.previewHeight})';
          }
        }
        return 'Consultar capacidades';
      case BcOpcode.dialPushStart:
        final ack = parseDialPushStartAck(frame);
        if (ack != null) {
          return 'Smartface início: ${ack.fileSize}B (${ack.totalPackets} pkts)';
        }
        return 'Smartface iniciar envio';
      case BcOpcode.dialPushChunk:
        return 'Smartface bloco (${frame.payload.length}B)';
      case BcOpcode.dialPushDone:
        final ok = parseDialPushDoneSuccess(frame);
        return ok == true ? 'Smartface concluída com sucesso' : 'Smartface fim';
      case BcOpcode.dialReady:
        return 'Relógio pronto para Smartface';
      case BcOpcode.connectionState:
        return 'Estado de conexão';
      default:
        return 'CMD 0x${frame.cmd.toRadixString(16).padLeft(2, '0').toUpperCase()} (${frame.payload.length}B)';
    }
  }
}
