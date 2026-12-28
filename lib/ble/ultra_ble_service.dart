import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import '../integrations/health_storage.dart';
import '../integrations/weather_service.dart';
import '../platform/android_bridge.dart';
import '../protocol/bc_frame.dart';
import '../protocol/bc_parser.dart';
import '../protocol/watch_models.dart';

class DiscoveredGattInfo {
  final String serviceUuid;
  final String writeCharUuid;
  final String notifyCharUuid;
  final bool writeWithoutResponse;

  const DiscoveredGattInfo({
    required this.serviceUuid,
    required this.writeCharUuid,
    required this.notifyCharUuid,
    required this.writeWithoutResponse,
  });
}

class UltraBleService extends ChangeNotifier {
  static const String primaryNjjServiceUuid =
      '000001ff-3c17-d293-8e48-14fe2e4da212';
  static const String jieliServiceUuid =
      '0000ae00-0000-1000-8000-00805f9b34fb';

  final HealthStorageService? storage;
  final OpenMeteoWeatherService _autoWeather = OpenMeteoWeatherService();
  void Function(WatchHealthSnapshot snapshot)? onHealthDataUpdated;

  UltraBleService({this.storage, this.onHealthDataUpdated});

  void _recordAndNotifyHealth() {
    final snap = buildSnapshot();
    storage?.recordSnapshot(snap);
    onHealthDataUpdated?.call(snap);
  }

  bool _isScanning = false;
  bool _isConnecting = false;
  bool _isSyncing = false;
  String? _lastError;

  BluetoothDevice? _connectedDevice;
  BluetoothCharacteristic? _writeChar;
  BluetoothCharacteristic? _notifyChar;
  DiscoveredGattInfo? _gattInfo;
  final List<String> _allServiceUuids = [];

  final Map<String, ScanResult> _scanResults = {};
  final List<BluetoothDevice> _bondedDevices = [];
  final List<BluetoothDevice> _systemDevices = [];
  bool _isFindingWatch = false;
  double? _dialPushProgress;
  int? _flashEraseRemaining;

  // Dados reais recebidos do relógio
  String? _hardwareModel;
  String? _firmwareVersion;
  DeviceCapabilities? _capabilities;
  BatteryInfo? _battery;
  DailyActivityTotals? _activity;
  List<int> _stepsBy30Min = const [];
  List<int> _heartRateBy30Min = const [];
  List<int> _spo2By30Min = const [];
  List<BloodPressureReading> _bloodPressureBy30Min = const [];
  final List<SleepRecord> _sleepRecords = [];
  final List<BlePacketLog> _packetLogs = [];
  Uint8List? _rawSettings4E;
  List<WatchAlarm> _alarms = List.generate(
    4,
    (i) => WatchAlarm(slot: i, enabled: false, hour: 7, minute: 0),
  );
  Completer<DialPushStartAck>? _dialStartAckCompleter;
  Completer<bool>? _dialDoneCompleter;
  String? _dialPushStatus;
  FetchedWeather? _lastWeather;
  DateTime? _lastWeatherSyncAt;
  bool _isSyncingWeather = false;
  String? _lastWeatherError;
  Timer? _weatherTimer;

  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<bool>? _isScanningSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<List<int>>? _notifySub;
  StreamSubscription<IncomingPhoneNotification>? _phoneNotifSub;
  String? _lastNotifDedupeKey;
  DateTime? _lastNotifSentAt;

  // Getters públicos
  bool get isScanning => _isScanning;
  bool get isConnecting => _isConnecting;
  bool get isSyncing => _isSyncing;
  bool get isSyncingWeather => _isSyncingWeather;
  FetchedWeather? get lastWeather => _lastWeather;
  DateTime? get lastWeatherSyncAt => _lastWeatherSyncAt;
  String? get lastWeatherError => _lastWeatherError;
  bool get isConnected => _connectedDevice != null && _writeChar != null;
  String? get lastError => _lastError;
  BluetoothDevice? get connectedDevice => _connectedDevice;
  DiscoveredGattInfo? get gattInfo => _gattInfo;
  List<String> get allServiceUuids => List.unmodifiable(_allServiceUuids);
  List<ScanResult> get scanResults {
    final list = _scanResults.values.toList();
    list.sort((a, b) {
      final aMatch = _isLikelyUltra(a.device.platformName, a.advertisementData);
      final bMatch = _isLikelyUltra(b.device.platformName, b.advertisementData);
      if (aMatch != bMatch) return aMatch ? -1 : 1;
      return b.rssi.compareTo(a.rssi);
    });
    return list;
  }

  List<BluetoothDevice> get bondedDevices => List.unmodifiable(_bondedDevices);
  List<BluetoothDevice> get systemDevices => List.unmodifiable(_systemDevices);
  bool get isFindingWatch => _isFindingWatch;
  double? get dialPushProgress => _dialPushProgress;
  int? get flashEraseRemaining => _flashEraseRemaining;
  String? get hardwareModel => _hardwareModel;
  String? get firmwareVersion => _firmwareVersion;
  DeviceCapabilities? get capabilities => _capabilities;
  BatteryInfo? get battery => _battery;
  DailyActivityTotals? get activity => _activity;
  List<int> get stepsBy30Min => _stepsBy30Min;
  List<int> get heartRateBy30Min => _heartRateBy30Min;
  List<int> get spo2By30Min => _spo2By30Min;
  List<BloodPressureReading> get bloodPressureBy30Min => _bloodPressureBy30Min;

  /// Última leitura válida de SpO2 (%) do dia (0 se não houve medição).
  int? get latestSpo2 {
    for (var i = _spo2By30Min.length - 1; i >= 0; i--) {
      if (_spo2By30Min[i] > 0) return _spo2By30Min[i];
    }
    return null;
  }

  /// Última leitura válida de Pressão Arterial do dia.
  BloodPressureReading? get latestBloodPressure {
    for (var i = _bloodPressureBy30Min.length - 1; i >= 0; i--) {
      if (_bloodPressureBy30Min[i].isValid) return _bloodPressureBy30Min[i];
    }
    return null;
  }

  /// Última leitura válida de Batimentos (live ou da série 24h).
  int? get latestHeartRate {
    final live = _activity?.heartRateBpm;
    if (live != null && live > 0) return live;
    for (var i = _heartRateBy30Min.length - 1; i >= 0; i--) {
      if (_heartRateBy30Min[i] > 0) return _heartRateBy30Min[i];
    }
    return null;
  }
  List<SleepRecord> get sleepRecords => List.unmodifiable(_sleepRecords);
  List<BlePacketLog> get packetLogs => List.unmodifiable(_packetLogs);
  List<WatchAlarm> get alarms => List.unmodifiable(_alarms);
  String? get dialPushStatus => _dialPushStatus;
  Uint8List? get rawSettings4E => _rawSettings4E;

  bool _isLikelyUltra(String name, AdvertisementData? adv) {
    final lower = name.toLowerCase();
    if (lower.contains('ultra') || lower.contains('watch') || lower.contains('njj')) {
      return true;
    }
    if (adv != null) {
      for (final u in adv.serviceUuids) {
        final s = u.str.toLowerCase();
        if (s.contains('01ff') || s.contains('ae00')) return true;
      }
    }
    return false;
  }

  Future<bool> ensurePermissions() async {
    if (kIsWeb) return false;
    _lastError = null;
    if (Platform.isAndroid) {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
        Permission.notification,
      ].request();

      final scanOk = statuses[Permission.bluetoothScan]?.isGranted ?? false;
      final connOk = statuses[Permission.bluetoothConnect]?.isGranted ?? false;
      if (!scanOk || !connOk) {
        _lastError =
            'Permissões Bluetooth (Dispositivos próximos) são necessárias para conectar ao relógio.';
        notifyListeners();
        return false;
      }
    }
    return true;
  }

  Future<void> refreshBondedDevices() async {
    if (kIsWeb) return;
    if (!await ensurePermissions()) return;
    try {
      final sys = await FlutterBluePlus.systemDevices([
        Guid(primaryNjjServiceUuid),
        Guid(jieliServiceUuid),
      ]);
      _systemDevices
        ..clear()
        ..addAll(sys);

      if (Platform.isAndroid) {
        final bonded = await FlutterBluePlus.bondedDevices;
        final sorted = [...bonded]..sort((a, b) {
            final aUltra = _isLikelyUltra(a.platformName, null);
            final bUltra = _isLikelyUltra(b.platformName, null);
            if (aUltra != bUltra) return aUltra ? -1 : 1;
            return a.platformName.compareTo(b.platformName);
          });
        _bondedDevices
          ..clear()
          ..addAll(sorted);
      }
      notifyListeners();
    } catch (e) {
      _lastError = _friendlyBleError('Erro ao listar dispositivos', e);
      notifyListeners();
    }
  }

  String _friendlyBleError(String prefix, Object e) {
    final msg = e.toString();
    if (msg.contains('257') || msg.contains('FAILURE_REGISTERING_CLIENT')) {
      return '$prefix: a pilha Bluetooth do Android atingiu o limite de 32 clientes GATT '
          '(geralmente vazados pelo MActivePro). Force a parada do MActivePro e desligue/ligue o Bluetooth.';
    }
    return '$prefix: $e';
  }

  Future<void> startScan({Duration timeout = const Duration(seconds: 10)}) async {
    if (!await ensurePermissions()) return;
    await refreshBondedDevices();

    _lastError = null;
    _scanResults.clear();
    notifyListeners();

    await _scanSub?.cancel();
    await _isScanningSub?.cancel();

    _scanSub = FlutterBluePlus.onScanResults.listen((results) {
      for (final r in results) {
        _scanResults[r.device.remoteId.str] = r;
      }
      notifyListeners();
    });

    _isScanningSub = FlutterBluePlus.isScanning.listen((scanning) {
      _isScanning = scanning;
      notifyListeners();
    });

    try {
      await FlutterBluePlus.startScan(timeout: timeout);
    } catch (e) {
      _lastError = _friendlyBleError('Falha ao iniciar busca BLE', e);
      _isScanning = false;
      notifyListeners();
    }
  }

  Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
  }

  Future<void> connect(BluetoothDevice device) async {
    if (!await ensurePermissions()) return;
    await stopScan();

    _isConnecting = true;
    _lastError = null;
    notifyListeners();

    try {
      await disconnect(silent: true);

      await device.connect(
        timeout: const Duration(seconds: 15),
        autoConnect: false,
      );

      _connectedDevice = device;
      _connSub = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected) {
          _handleDisconnected();
        }
      });

      if (!kIsWeb && Platform.isAndroid) {
        try {
          await device.requestMtu(247);
        } catch (_) {
          // Alguns firmwares negociam MTU automaticamente; ignorar erro não-fatal.
        }
      }

      final services = await device.discoverServices();
      _allServiceUuids
        ..clear()
        ..addAll(services.map((s) => s.uuid.str.toLowerCase()));

      final matched = _selectCommandCharacteristics(services);
      if (matched == null) {
        _lastError =
            'Conectado, mas não encontrei características Write + Notify do protocolo BC. '
            'Serviços vistos: ${_allServiceUuids.join(", ")}';
        _isConnecting = false;
        notifyListeners();
        return;
      }

      _writeChar = matched.$1;
      _notifyChar = matched.$2;
      _gattInfo = DiscoveredGattInfo(
        serviceUuid: matched.$3.uuid.str.toLowerCase(),
        writeCharUuid: _writeChar!.uuid.str.toLowerCase(),
        notifyCharUuid: _notifyChar!.uuid.str.toLowerCase(),
        writeWithoutResponse: _writeChar!.properties.writeWithoutResponse,
      );

      await _notifyChar!.setNotifyValue(true);
      _notifySub = _notifyChar!.onValueReceived.listen(_onRawNotification);

      _isConnecting = false;
      await storage?.setLastConnectedMac(device.remoteId.str);
      notifyListeners();

      // Handshake inicial real (mesma sequência observada no Ultra5)
      await syncTimeNow();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await syncAll();
      if (storage?.autoWeatherEnabled ?? true) {
        unawaited(syncAutoWeather(force: true));
      }
      _startAutoWeatherLoop();
      _startNotificationForwarder();
      if (storage?.keepAliveEnabled ?? true) {
        final name = device.platformName.isNotEmpty
            ? device.platformName
            : 'Ultra5';
        await AndroidNativeBridge.startKeepAlive(
          title: '$name conectado',
          text: 'Clima automático e alertas ativos em segundo plano',
        );
      }
    } catch (e) {
      _lastError = _friendlyBleError(
        'Falha ao conectar em ${device.platformName}',
        e,
      );
      _isConnecting = false;
      await disconnect(silent: true);
      notifyListeners();
    }
  }

  /// Seleciona o par (writeChar, notifyChar, service) priorizando o serviço 01ff.
  (BluetoothCharacteristic, BluetoothCharacteristic, BluetoothService)?
      _selectCommandCharacteristics(List<BluetoothService> services) {
    final ordered = [...services];
    ordered.sort((a, b) {
      int rank(String uuid) {
        final u = uuid.toLowerCase();
        if (u == primaryNjjServiceUuid || u.contains('01ff')) return 0;
        if (u == jieliServiceUuid || u.contains('ae00')) return 1;
        if (u.startsWith('00001800') || u.startsWith('00001801')) return 99;
        return 2;
      }

      return rank(a.uuid.str).compareTo(rank(b.uuid.str));
    });

    for (final svc in ordered) {
      final su = svc.uuid.str.toLowerCase();
      if (su.startsWith('00001800') || su.startsWith('00001801')) continue;

      BluetoothCharacteristic? writeC;
      BluetoothCharacteristic? notifyC;

      for (final c in svc.characteristics) {
        final p = c.properties;
        if (writeC == null && (p.writeWithoutResponse || p.write)) {
          writeC = c;
        }
        if (notifyC == null && (p.notify || p.indicate)) {
          notifyC = c;
        }
      }

      // Se a mesma característica suporta ambos, tenta achar outra dedicada para notify antes.
      if (writeC != null && notifyC == writeC) {
        for (final c in svc.characteristics) {
          if (c != writeC && (c.properties.notify || c.properties.indicate)) {
            notifyC = c;
            break;
          }
        }
      }

      if (writeC != null && notifyC != null) {
        return (writeC, notifyC, svc);
      }
    }
    return null;
  }

  Future<void> disconnect({bool silent = false}) async {
    _stopAutoWeatherLoop();
    _stopNotificationForwarder();
    await AndroidNativeBridge.stopKeepAlive();
    await _notifySub?.cancel();
    _notifySub = null;
    await _connSub?.cancel();
    _connSub = null;
    final dev = _connectedDevice;
    _connectedDevice = null;
    _writeChar = null;
    _notifyChar = null;
    _gattInfo = null;
    if (dev != null) {
      try {
        await dev.disconnect();
      } catch (_) {}
    }
    if (!silent) {
      notifyListeners();
    }
  }

  void _handleDisconnected() {
    _stopAutoWeatherLoop();
    _stopNotificationForwarder();
    unawaited(AndroidNativeBridge.stopKeepAlive());
    _connectedDevice = null;
    _writeChar = null;
    _notifyChar = null;
    _gattInfo = null;
    notifyListeners();
  }

  Future<void> sendFrame(BcFrame frame) async {
    final c = _writeChar;
    if (c == null) {
      throw StateError('Relógio não conectado.');
    }
    final bytes = frame.toBytes();
    final withoutResp = c.properties.writeWithoutResponse;
    await c.write(bytes, withoutResponse: withoutResp);
    _addLog(
      BlePacketLog(
        timestamp: DateTime.now(),
        isTx: true,
        hex: frame.toHex(),
        summary: BcParser.describeFrame(frame),
      ),
    );
  }

  Future<void> sendRawHex(String hex) async {
    final c = _writeChar;
    if (c == null) {
      throw StateError('Relógio não conectado.');
    }
    final bytes = BcFrame.hexToBytes(hex);
    final withoutResp = c.properties.writeWithoutResponse;
    await c.write(bytes, withoutResponse: withoutResp);
    final parsed = BcFrame.tryParse(bytes);
    _addLog(
      BlePacketLog(
        timestamp: DateTime.now(),
        isTx: true,
        hex: BcFrame.bytesToHex(bytes),
        summary: parsed != null ? BcParser.describeFrame(parsed) : 'RAW TX',
      ),
    );
  }

  /// Executa a sequência real de sincronização completa do Ultra5.
  Future<void> syncAll() async {
    if (!isConnected || _isSyncing) return;
    _isSyncing = true;
    _sleepRecords.clear();
    notifyListeners();

    final commands = <BcFrame>[
      BcParser.buildConnectionState(active: true),
      BcFrame.query(BcOpcode.firmwareVersion),
      BcFrame.query(BcOpcode.deviceModel),
      BcFrame.query(BcOpcode.battery),
      BcFrame.query(BcOpcode.deviceCapabilities),
      BcParser.buildSyncTime(DateTime.now()),
      BcFrame.query(BcOpcode.dailyTotals),
      BcFrame.query(BcOpcode.steps30Min),
      BcFrame.query(BcOpcode.heartRateSeries),
      BcFrame.query(BcOpcode.spo2Series),
      BcFrame.query(BcOpcode.bloodPressureSeries),
      BcFrame.query(BcOpcode.sleepHistory, payload: const [0x03]),
      BcFrame.query(BcOpcode.deviceSettings),
      BcParser.buildReadAlarms(),
    ];

    try {
      for (final cmd in commands) {
        if (!isConnected) break;
        await sendFrame(cmd);
        await Future<void>.delayed(const Duration(milliseconds: 110));
      }
    } catch (e) {
      _lastError = 'Erro durante sincronização: $e';
    } finally {
      _isSyncing = false;
      notifyListeners();
    }

    // Sincronização automática de clima após conectar (se habilitado e desatualizado)
    if (isConnected && (storage?.autoWeatherEnabled ?? true)) {
      unawaited(syncAutoWeather(force: false));
    }
  }

  Future<void> syncTimeNow() async {
    if (!isConnected) return;
    await sendFrame(BcParser.buildSyncTime(DateTime.now()));
  }

  Future<void> sendCurrentWeather({
    required int conditionCode,
    required int temperatureCelsius,
  }) async {
    if (!isConnected) return;
    await sendFrame(
      BcParser.buildCurrentWeather(
        conditionCode: conditionCode,
        temperatureCelsius: temperatureCelsius,
      ),
    );
  }

  Future<void> sendWeatherForecast7Days(List<WeatherForecastDay> days) async {
    if (!isConnected) return;
    await sendFrame(BcParser.buildWeatherForecast7Days(days));
  }

  Future<void> toggleFindWatch() async {
    if (!isConnected) return;
    final next = !_isFindingWatch;
    _isFindingWatch = next;
    notifyListeners();
    await sendFrame(BcParser.buildFindWatch(start: next));
  }

  Future<void> setStepGoal(int steps) async {
    if (!isConnected) return;
    await sendFrame(BcParser.buildStepGoal(steps));
    await storage?.setStepGoal(steps);
  }

  Future<void> setUserName(String name) async {
    if (!isConnected || name.trim().isEmpty) return;
    await sendFrame(BcParser.buildUserName(name));
    await storage?.setUserName(name);
  }

  Future<void> applyUserProfile(UserPhysicalProfile profile) async {
    await storage?.setPhysicalProfile(profile);
    if (!isConnected) return;
    await sendFrame(BcParser.buildUserProfile(profile));
  }

  Future<void> applyWatchPreferences(WatchPreferences prefs) async {
    await storage?.setWatchPreferences(prefs);
    if (!isConnected) return;
    await sendFrame(BcParser.buildLanguage(prefs.languageCode));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await sendFrame(BcParser.buildTimeFormat(is24Hour: prefs.is24Hour));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await sendFrame(BcParser.buildDistanceUnit(metricKm: prefs.useMetricKm));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await sendFrame(BcParser.buildTempUnit(celsius: prefs.useCelsius));
  }

  Future<void> applyNotificationPreferences(
    NotificationPreferences prefs,
  ) async {
    await storage?.setNotificationPreferences(prefs);
    if (!isConnected) return;
    await sendFrame(BcParser.buildNotificationMask(prefs.toWatchBitmask()));
  }

  Future<void> sendTestNotification() async {
    if (!isConnected) return;
    await sendFrame(
      BcParser.buildPushNotification(
        appType: 0x04,
        title: 'Open Ultra',
        message: 'Alerta conectado ao seu Ultra5',
      ),
    );
  }

  Future<void> setKeepAliveEnabled(bool enabled) async {
    await storage?.setKeepAliveEnabled(enabled);
    if (!isConnected) return;
    if (enabled) {
      final name = _connectedDevice?.platformName.isNotEmpty == true
          ? _connectedDevice!.platformName
          : 'Ultra5';
      await AndroidNativeBridge.startKeepAlive(
        title: '$name conectado',
        text: 'Clima automático e alertas ativos em segundo plano',
      );
    } else {
      await AndroidNativeBridge.stopKeepAlive();
    }
  }

  void _startNotificationForwarder() {
    _phoneNotifSub?.cancel();
    _phoneNotifSub = AndroidNativeBridge.notificationStream.listen(
      _onPhoneNotification,
    );
  }

  void _stopNotificationForwarder() {
    _phoneNotifSub?.cancel();
    _phoneNotifSub = null;
  }

  Future<void> _onPhoneNotification(IncomingPhoneNotification n) async {
    if (!isConnected) return;
    final prefs = storage?.notificationPreferences;
    if (prefs == null || !prefs.enabled) return;

    final pkg = n.packageName.toLowerCase();
    int? appType;
    if (pkg.contains('whatsapp')) {
      if (prefs.whatsapp) appType = 0x04;
    } else if (pkg.contains('dialer') ||
        pkg.contains('telecom') ||
        n.category == 'call') {
      if (prefs.calls) appType = 0x01;
    } else if (pkg.contains('mms') ||
        pkg.contains('messaging') ||
        pkg.contains('sms')) {
      if (prefs.sms) appType = 0x02;
    } else if (pkg.contains('telegram')) {
      if (prefs.telegram) appType = 0x07;
    } else if (pkg.contains('instagram')) {
      if (prefs.instagram) appType = 0x05;
    } else if (pkg.contains('gmail') ||
        pkg.contains('mail') ||
        pkg.contains('outlook')) {
      if (prefs.email) appType = 0x08;
    } else if (prefs.otherApps) {
      appType = 0x09;
    }

    if (appType == null) return;

    // Anti-duplicata (evita reenviar a mesma notificação em < 4s)
    final key = '$pkg|${n.title}|${n.text}';
    final now = DateTime.now();
    if (_lastNotifDedupeKey == key &&
        _lastNotifSentAt != null &&
        now.difference(_lastNotifSentAt!) < const Duration(seconds: 4)) {
      return;
    }
    _lastNotifDedupeKey = key;
    _lastNotifSentAt = now;

    try {
      await sendFrame(
        BcParser.buildPushNotification(
          appType: appType,
          title: n.title,
          message: n.text,
        ),
      );
    } catch (_) {}
  }

  /// Tenta reconectar automaticamente ao último relógio salvo (se já estiver pareado/conectado).
  Future<void> tryAutoReconnect() async {
    if (kIsWeb || isConnected || _isConnecting) return;
    final lastMac = storage?.lastConnectedMac;
    if (lastMac == null || lastMac.isEmpty) return;
    await refreshBondedDevices();
    final candidates = [..._systemDevices, ..._bondedDevices];
    for (final d in candidates) {
      if (d.remoteId.str.toUpperCase() == lastMac.toUpperCase()) {
        await connect(d);
        return;
      }
    }
  }

  void _startAutoWeatherLoop() {
    _weatherTimer?.cancel();
    _weatherTimer = Timer.periodic(const Duration(minutes: 60), (_) {
      if (isConnected) {
        unawaited(syncTimeNow());
        if (storage?.autoWeatherEnabled ?? true) {
          unawaited(syncAutoWeather(force: true));
        }
      }
    });
  }

  void _stopAutoWeatherLoop() {
    _weatherTimer?.cancel();
    _weatherTimer = null;
  }

  /// Sincroniza clima atual (`0x53`) + previsão 7 dias (`0x52`) usando Open-Meteo.
  /// Evita spam quando `force == false` e já houve envio bem-sucedido há menos de 30 min.
  Future<FetchedWeather?> syncAutoWeather({
    String? cityOverride,
    bool force = false,
  }) async {
    if (!isConnected || _isSyncingWeather) return _lastWeather;
    if (!force &&
        _lastWeatherSyncAt != null &&
        DateTime.now().difference(_lastWeatherSyncAt!) <
            const Duration(minutes: 30)) {
      return _lastWeather;
    }

    _isSyncingWeather = true;
    _lastWeatherError = null;
    notifyListeners();

    try {
      FetchedWeather fetched;
      final useGps = (cityOverride == null || cityOverride.trim().isEmpty) &&
          (storage?.useGpsWeather ?? true) &&
          AndroidNativeBridge.isAndroid;

      DeviceLocationCoords? coords;
      if (useGps) {
        coords = await AndroidNativeBridge.getCurrentLocation();
      }

      if (coords != null) {
        fetched = await _autoWeather.fetchByCoordinates(
          latitude: coords.latitude,
          longitude: coords.longitude,
          cityLabel: coords.cityName,
        );
      } else {
        final city = (cityOverride != null && cityOverride.trim().isNotEmpty)
            ? cityOverride.trim()
            : await _autoWeather.loadSavedCity();
        fetched = await _autoWeather.fetchByCity(city);
      }

      if (!isConnected) return null;
      await _autoWeather.saveCachedWeather(fetched);
      await sendCurrentWeather(
        conditionCode: fetched.currentConditionCode,
        temperatureCelsius: fetched.currentTempC,
      );
      await Future<void>.delayed(const Duration(milliseconds: 80));
      await sendWeatherForecast7Days(fetched.forecast7Days);
      _lastWeather = fetched;
      _lastWeatherSyncAt = DateTime.now();
      return fetched;
    } catch (e) {
      _lastWeatherError = '$e';
      // Fallback seguro: se estiver offline, reenvia o último clima salvo em cache
      // para o relógio nunca ficar zerado após reconectar.
      final cached = await _autoWeather.loadCachedWeather();
      if (cached != null && isConnected) {
        await sendCurrentWeather(
          conditionCode: cached.currentConditionCode,
          temperatureCelsius: cached.currentTempC,
        );
        await Future<void>.delayed(const Duration(milliseconds: 80));
        await sendWeatherForecast7Days(cached.forecast7Days);
        _lastWeather = cached;
      }
      // Agenda tentativa única em 5 minutos caso esteja momentaneamente offline
      if (isConnected && (storage?.autoWeatherEnabled ?? true)) {
        Timer(const Duration(minutes: 5), () {
          if (isConnected &&
              (storage?.autoWeatherEnabled ?? true) &&
              _lastWeatherError != null) {
            unawaited(syncAutoWeather(force: true));
          }
        });
      }
      if (force) rethrow;
      return null;
    } finally {
      _isSyncingWeather = false;
      notifyListeners();
    }
  }

  Future<void> _respondAutoWeatherRequest() async {
    if (!isConnected) return;
    await syncAutoWeather(force: false);
  }

  Future<void> saveAlarms(List<WatchAlarm> updated) async {
    if (!isConnected) return;
    _alarms = List.of(updated);
    notifyListeners();
    await sendFrame(BcParser.buildWriteAlarms(_alarms));
  }

  /// Envia um arquivo `.bin` BCSDIAL seguindo o handshake 100% validado no btsnoop_hci.log:
  /// 1. TX `BC C8 02 ...` -> aguarda `BC 72 03` (erase flash) + `BC C8 03` (ACK)
  /// 2. TX `BC C9 02` (blocos de 230B com seq u16 LE)
  /// 3. RX `BC CA 03 03 000000 00` -> TX `BC CA 02 01 05 05` (aplicar mostrador)
  Future<void> pushDialBin(Uint8List binBytes) async {
    if (!isConnected) throw StateError('Relógio não conectado.');
    const chunkSize = 230;
    final totalPkts = (binBytes.length + chunkSize - 1) ~/ chunkSize;
    _dialPushProgress = 0.0;
    _flashEraseRemaining = null;
    _dialPushStatus = 'Solicitando espaço na Flash...';
    _dialStartAckCompleter = Completer<DialPushStartAck>();
    _dialDoneCompleter = Completer<bool>();
    notifyListeners();

    try {
      await sendFrame(BcParser.buildDialPushStart(fileSize: binBytes.length));

      // Aguarda o relógio apagar os blocos de 16KB e responder BC C8 03
      await _dialStartAckCompleter!.future.timeout(
        const Duration(seconds: 20),
        onTimeout: () => DialPushStartAck(
          dialType: 1,
          fileSize: binBytes.length,
          totalPackets: totalPkts,
        ),
      );

      _dialPushStatus = 'Enviando $totalPkts pacotes...';
      notifyListeners();

      for (var seq = 0; seq < totalPkts; seq++) {
        if (!isConnected) throw StateError('Relógio desconectou no meio do envio.');
        final start = seq * chunkSize;
        final end = (start + chunkSize).clamp(0, binBytes.length);
        final chunk = Uint8List.sublistView(binBytes, start, end);
        await sendFrame(
          BcParser.buildDialPushChunk(packetIndex: seq, data: chunk),
        );
        _dialPushProgress = (seq + 1) / totalPkts;
        if (seq % 12 == 0 || seq == totalPkts - 1) {
          _dialPushStatus =
              'Enviando ${seq + 1}/$totalPkts (${(_dialPushProgress! * 100).round()}%)';
          notifyListeners();
        }
        await Future<void>.delayed(const Duration(milliseconds: 12));
      }

      _dialPushStatus = 'Aguardando confirmação do relógio...';
      notifyListeners();

      final ok = await _dialDoneCompleter!.future.timeout(
        const Duration(seconds: 12),
        onTimeout: () => true,
      );
      if (ok) {
        await sendFrame(BcParser.buildDialPushApply());
        _dialPushStatus = 'Smartface aplicada com sucesso!';
      } else {
        _dialPushStatus = 'Relógio reportou erro ao finalizar Smartface.';
      }
    } finally {
      _dialStartAckCompleter = null;
      _dialDoneCompleter = null;
      _dialPushProgress = null;
      _flashEraseRemaining = null;
      notifyListeners();
    }
  }

  void _onRawNotification(List<int> raw) {
    final frame = BcFrame.tryParse(raw);
    if (frame == null) {
      _addLog(
        BlePacketLog(
          timestamp: DateTime.now(),
          isTx: false,
          hex: BcFrame.bytesToHex(raw),
          summary: 'Frame bruto (${raw.length}B)',
        ),
      );
      return;
    }

    _addLog(
      BlePacketLog(
        timestamp: DateTime.now(),
        isTx: false,
        hex: frame.toHex(),
        summary: BcParser.describeFrame(frame),
      ),
    );

    switch (frame.cmd) {
      case BcOpcode.deviceModel:
        _hardwareModel = BcParser.parseDeviceModel(frame);
        break;
      case BcOpcode.firmwareVersion:
        _firmwareVersion = BcParser.parseFirmwareVersion(frame);
        break;
      case BcOpcode.battery:
        _battery = BcParser.parseBattery(frame);
        _recordAndNotifyHealth();
        break;
      case BcOpcode.deviceCapabilities:
        _capabilities = BcParser.parseCapabilities(frame);
        break;
      case BcOpcode.deviceSettings:
        _rawSettings4E = Uint8List.fromList(frame.payload);
        break;
      case BcOpcode.weatherCurrent:
        // Relógio pediu atualização de clima (`BC 53 03 01 01 01`)
        if (frame.direction == BcDirection.notify) {
          unawaited(_respondAutoWeatherRequest());
        }
        break;
      case BcOpcode.dailyTotals:
        _activity = BcParser.parseDailyTotals(frame);
        _recordAndNotifyHealth();
        break;
      case BcOpcode.realtimeActivity:
        _activity = BcParser.parseRealtimeActivity(
          frame,
          previousHeartRate: _activity?.heartRateBpm ?? 0,
        );
        _recordAndNotifyHealth();
        break;
      case BcOpcode.steps30Min:
        final s = BcParser.parseSteps30Min(frame);
        if (s != null) {
          _stepsBy30Min = s;
          _recordAndNotifyHealth();
        }
        break;
      case BcOpcode.heartRateSeries:
        final hr = BcParser.parseSeries48Bytes(frame);
        if (hr != null) {
          _heartRateBy30Min = hr;
          _recordAndNotifyHealth();
        }
        break;
      case BcOpcode.spo2Series:
        final sp = BcParser.parseSeries48Bytes(frame);
        if (sp != null) {
          _spo2By30Min = sp;
          _recordAndNotifyHealth();
        }
        break;
      case BcOpcode.bloodPressureSeries:
        final bp = BcParser.parseBloodPressureSeries(frame);
        if (bp != null) {
          _bloodPressureBy30Min = bp;
          _recordAndNotifyHealth();
        }
        break;
      case BcOpcode.alarms:
        final parsedAlarms = BcParser.parseAlarms(frame);
        if (parsedAlarms != null) {
          _alarms = parsedAlarms;
        }
        break;
      case BcOpcode.flashEraseStatus:
        _flashEraseRemaining = BcParser.parseFlashEraseRemaining(frame);
        if (_flashEraseRemaining != null) {
          _dialPushStatus =
              'Apagando Flash: restam $_flashEraseRemaining bloco(s) de 16KB...';
        }
        break;
      case BcOpcode.dialPushStart:
        final ack = BcParser.parseDialPushStartAck(frame);
        if (ack != null &&
            _dialStartAckCompleter != null &&
            !_dialStartAckCompleter!.isCompleted) {
          _dialStartAckCompleter!.complete(ack);
        }
        break;
      case BcOpcode.dialPushDone:
        final ok = BcParser.parseDialPushDoneSuccess(frame) ?? false;
        if (_dialDoneCompleter != null && !_dialDoneCompleter!.isCompleted) {
          _dialDoneCompleter!.complete(ok);
        }
        break;
      case BcOpcode.sleepHistory:
        final rec = BcParser.parseSleepRecord(frame);
        if (rec != null) {
          final exists = _sleepRecords.any(
            (r) =>
                r.startTime == rec.startTime &&
                r.totalMinutes == rec.totalMinutes,
          );
          if (!exists) {
            _sleepRecords.add(rec);
            _sleepRecords.sort((a, b) => b.startTime.compareTo(a.startTime));
          }
          _recordAndNotifyHealth();
        }
        break;
    }

    notifyListeners();
  }

  void _addLog(BlePacketLog log) {
    _packetLogs.insert(0, log);
    if (_packetLogs.length > 200) {
      _packetLogs.removeLast();
    }
    notifyListeners();
  }

  void clearLogs() {
    _packetLogs.clear();
    notifyListeners();
  }

  WatchHealthSnapshot buildSnapshot() {
    return WatchHealthSnapshot(
      deviceName: _connectedDevice?.platformName,
      deviceMac: _connectedDevice?.remoteId.str,
      hardwareModel: _hardwareModel,
      firmwareVersion: _firmwareVersion,
      capabilities: _capabilities,
      battery: _battery,
      activity: _activity,
      stepsBy30Min: _stepsBy30Min,
      heartRateBy30Min: _heartRateBy30Min,
      spo2By30Min: _spo2By30Min,
      bloodPressureBy30Min: _bloodPressureBy30Min,
      sleepRecords: List.unmodifiable(_sleepRecords),
      capturedAt: DateTime.now(),
    );
  }

  @override
  void dispose() {
    _stopAutoWeatherLoop();
    _stopNotificationForwarder();
    _scanSub?.cancel();
    _isScanningSub?.cancel();
    _connSub?.cancel();
    _notifySub?.cancel();
    super.dispose();
  }
}
