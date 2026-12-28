import 'dart:typed_data';

/// Direção / tipo de operação no protocolo BC (Ultra5 / MActivePro / NJJ).
abstract final class BcDirection {
  static const int query = 0x01; // App -> Relógio (leitura)
  static const int write = 0x02; // App -> Relógio (escrita/config)
  static const int notify = 0x03; // Relógio -> App (resposta/telemetria)
}

/// Opcodes validados via capturas reais do Ultra5 (firmware NJ-FAP-2.0.4).
abstract final class BcOpcode {
  static const int findWatch = 0x00;
  static const int deviceModel = 0x3C;
  static const int firmwareVersion = 0x3E;
  static const int userProfile = 0x41;
  static const int distanceUnit = 0x42;
  static const int syncTime = 0x43;
  static const int timeFormat = 0x44;
  static const int tempUnit = 0x45;
  static const int language = 0x46;
  static const int battery = 0x48;
  static const int stepGoal = 0x49;
  static const int steps30Min = 0x4A;
  static const int pushNotification = 0x4C;
  static const int deviceSettings = 0x4E;
  static const int sleepHistory = 0x4F;
  static const int realtimeActivity = 0x51;
  static const int weatherForecast = 0x52;
  static const int weatherCurrent = 0x53;
  static const int alarms = 0x5A;
  static const int heartRateSeries = 0x5F;
  static const int spo2Series = 0x60;
  static const int dailySummary = 0x66;
  static const int dailyTotals = 0x69;
  static const int bloodPressureSeries = 0x6B;
  static const int flashEraseStatus = 0x72;
  static const int deviceCapabilities = 0x79;
  static const int notificationMask = 0x7D;
  static const int userName = 0x83;
  static const int sessionKey = 0x84;
  static const int dialPushStart = 0xC8;
  static const int dialPushChunk = 0xC9;
  static const int dialPushDone = 0xCA;
  static const int dialReady = 0xD1;
  static const int connectionState = 0xDA;
}

/// Frame do protocolo BC:
/// [0xBC, CMD, DIR, LEN, ...PAYLOAD(LEN bytes), CHECKSUM]
/// onde CHECKSUM = sum(PAYLOAD) & 0xFF.
class BcFrame {
  static const int magic = 0xBC;

  final int cmd;
  final int direction;
  final Uint8List payload;
  final int checksum;

  const BcFrame({
    required this.cmd,
    required this.direction,
    required this.payload,
    required this.checksum,
  });

  static int computeChecksum(List<int> payload) {
    var sum = 0;
    for (final b in payload) {
      sum = (sum + b) & 0xFF;
    }
    return sum;
  }

  /// Cria um frame válido com checksum calculado automaticamente.
  factory BcFrame.build({
    required int cmd,
    required int direction,
    List<int> payload = const [0x00],
  }) {
    final bytes = Uint8List.fromList(payload);
    return BcFrame(
      cmd: cmd & 0xFF,
      direction: direction & 0xFF,
      payload: bytes,
      checksum: computeChecksum(bytes),
    );
  }

  /// Constrói um comando padrão de consulta: `BC <cmd> 01 01 00 00`.
  factory BcFrame.query(int cmd, {List<int> payload = const [0x00]}) {
    return BcFrame.build(
      cmd: cmd,
      direction: BcDirection.query,
      payload: payload,
    );
  }

  /// Serializa para bytes prontos para escrita BLE.
  Uint8List toBytes() {
    final out = Uint8List(5 + payload.length);
    out[0] = magic;
    out[1] = cmd;
    out[2] = direction;
    out[3] = payload.length;
    out.setRange(4, 4 + payload.length, payload);
    out[4 + payload.length] = checksum;
    return out;
  }

  /// Decodifica um buffer bruto recebido via notificação BLE.
  /// Retorna `null` se o frame for inválido ou se o checksum não bater.
  static BcFrame? tryParse(List<int> raw) {
    if (raw.length < 5 || raw[0] != magic) return null;
    final length = raw[3];
    if (raw.length != 5 + length) return null;
    final payload = Uint8List.fromList(raw.sublist(4, 4 + length));
    final expected = computeChecksum(payload);
    final actual = raw[4 + length];
    if (expected != actual) return null;
    return BcFrame(
      cmd: raw[1],
      direction: raw[2],
      payload: payload,
      checksum: actual,
    );
  }

  String toHex() => bytesToHex(toBytes());

  static String bytesToHex(List<int> bytes) {
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0').toUpperCase());
    }
    return sb.toString();
  }

  static Uint8List hexToBytes(String hex) {
    final clean = hex.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '');
    if (clean.length.isOdd) {
      throw const FormatException('Hex string must have an even length');
    }
    final out = Uint8List(clean.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  @override
  String toString() =>
      'BcFrame(cmd=0x${cmd.toRadixString(16).padLeft(2, '0').toUpperCase()}, '
      'dir=0x${direction.toRadixString(16).padLeft(2, '0')}, '
      'len=${payload.length}, hex=${toHex()})';
}
