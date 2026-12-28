import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../protocol/watch_models.dart';
import 'health_storage.dart';

/// Serviço aberto de sincronização via Webhook HTTP/JSON (`open-ultra.health.v1`).
/// Compatível com qualquer backend que aceite `POST application/json` (Home Assistant,
/// n8n, Node-RED, servidores self-hosted em LAN/Tailscale ou APIs HTTPS).
/// Suporta envio automático com debounce, deduplicação diária e fila local offline.
class WebhookSyncService extends ChangeNotifier {
  static const _kBaseUrl = 'webhook_base_url';
  static const _kApiToken = 'webhook_api_token';
  static const _kDeviceAlias = 'webhook_device_alias';
  static const _kPendingQueue = 'webhook_pending_queue';
  static const _kAutoSync = 'webhook_auto_sync';
  static const _kLastSyncAt = 'webhook_last_sync_at';
  static const _kLastSyncOk = 'webhook_last_sync_ok';

  // Chaves legadas migradas automaticamente para não perder configurações existentes.
  static const _kLegacyBaseUrl = 'nexo_base_url';
  static const _kLegacyApiToken = 'nexo_api_token';
  static const _kLegacyDeviceAlias = 'nexo_device_alias';
  static const _kLegacyPendingQueue = 'nexo_pending_queue';
  static const _kLegacyAutoSync = 'nexo_auto_sync';
  static const _kLegacyLastSyncAt = 'nexo_last_sync_at';
  static const _kLegacyLastSyncOk = 'nexo_last_sync_ok';

  String _baseUrl = '';
  String _apiToken = '';
  String _deviceAlias = '';
  bool _autoSyncEnabled = true;
  DateTime? _lastSyncAt;
  bool _lastSyncOk = false;
  final List<String> _pendingPayloads = [];
  bool _isSending = false;
  String? _lastStatus;

  Timer? _autoSyncTimer;
  WatchHealthSnapshot? _pendingAutoSnapshot;
  UserPhysicalProfile? _pendingAutoProfile;
  String? _lastSentFingerprint;

  String get baseUrl => _baseUrl;
  String get apiToken => _apiToken;
  String get deviceAlias => _deviceAlias;
  bool get autoSyncEnabled => _autoSyncEnabled;
  DateTime? get lastSyncAt => _lastSyncAt;
  bool get lastSyncOk => _lastSyncOk;
  int get pendingCount => _pendingPayloads.length;
  bool get isSending => _isSending;
  String? get lastStatus => _lastStatus;
  bool get isConfigured => _baseUrl.trim().isNotEmpty;

  /// Normaliza espaços extras da URL informada sem impor caminho proprietário.
  static String normalizeEndpointUrl(String raw) => raw.trim();

  /// Verifica se o host é local, rede privada (RFC 1918) ou Tailscale/CGNAT (RFC 6598).
  static bool isPrivateOrLocalHost(String host) {
    final h = host.trim().toLowerCase();
    if (h.isEmpty) return false;
    if (h == 'localhost' ||
        h == '::1' ||
        h.endsWith('.local') ||
        h.endsWith('.lan') ||
        h.endsWith('.internal') ||
        h.endsWith('.ts.net')) {
      return true;
    }
    final parts = h.split('.');
    if (parts.length == 4) {
      final octets = parts.map(int.tryParse).toList();
      if (octets.every((o) => o != null && o >= 0 && o <= 255)) {
        final a = octets[0]!;
        final b = octets[1]!;
        if (a == 127) return true; // Loopback 127.0.0.0/8
        if (a == 10) return true; // RFC 1918 10.0.0.0/8
        if (a == 172 && b >= 16 && b <= 31) return true; // RFC 1918 172.16.0.0/12
        if (a == 192 && b == 168) return true; // RFC 1918 192.168.0.0/16
        if (a == 100 && b >= 64 && b <= 127) return true; // RFC 6598 / Tailscale
      }
    }
    return false;
  }

  /// Valida a URL do webhook aplicando segurança de transporte:
  /// - Permite `https://` para qualquer host válido;
  /// - Permite `http://` apenas para hosts locais, LAN privada ou Tailscale/VPN;
  /// - Bloqueia `http://` para hosts públicos (evita vazamento de dados/token em texto puro).
  /// Retorna `null` se válida (ou vazia), ou uma mensagem de erro legível.
  static String? validateEndpointUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parsed = Uri.tryParse(trimmed);
    if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
      return 'URL inválida. Use o formato https://host/caminho ou http://IP-privado:porta/caminho.';
    }
    final scheme = parsed.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') {
      return 'Esquema não suportado ($scheme). Use https:// ou http://.';
    }
    if (scheme == 'http' && !isPrivateOrLocalHost(parsed.host)) {
      return 'Por segurança, endpoints públicos exigem HTTPS. HTTP sem TLS só é permitido em rede local, localhost ou Tailscale.';
    }
    return null;
  }

  Future<void> loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    _baseUrl = prefs.getString(_kBaseUrl) ??
        prefs.getString(_kLegacyBaseUrl) ??
        '';
    _apiToken = prefs.getString(_kApiToken) ??
        prefs.getString(_kLegacyApiToken) ??
        '';
    _deviceAlias = prefs.getString(_kDeviceAlias) ??
        prefs.getString(_kLegacyDeviceAlias) ??
        '';
    _autoSyncEnabled = prefs.getBool(_kAutoSync) ??
        prefs.getBool(_kLegacyAutoSync) ??
        true;
    final rawSyncAt = prefs.getString(_kLastSyncAt) ??
        prefs.getString(_kLegacyLastSyncAt);
    _lastSyncAt = rawSyncAt != null ? DateTime.tryParse(rawSyncAt) : null;
    _lastSyncOk = prefs.getBool(_kLastSyncOk) ??
        prefs.getBool(_kLegacyLastSyncOk) ??
        false;
    _pendingPayloads
      ..clear()
      ..addAll(
        prefs.getStringList(_kPendingQueue) ??
            prefs.getStringList(_kLegacyPendingQueue) ??
            const [],
      );
    notifyListeners();
  }

  /// Salva a configuração localmente. Retorna `false` se a URL violar a política de segurança.
  Future<bool> saveConfig({
    required String baseUrl,
    required String apiToken,
    required String deviceAlias,
    bool? autoSyncEnabled,
  }) async {
    final normalized = normalizeEndpointUrl(baseUrl);
    final validationError = validateEndpointUrl(normalized);
    if (validationError != null) {
      _lastSyncOk = false;
      _lastStatus = validationError;
      notifyListeners();
      return false;
    }

    _baseUrl = normalized;
    _apiToken = apiToken.trim();
    _deviceAlias = deviceAlias.trim();
    if (autoSyncEnabled != null) {
      _autoSyncEnabled = autoSyncEnabled;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kBaseUrl, _baseUrl);
    await prefs.setString(_kApiToken, _apiToken);
    await prefs.setString(_kDeviceAlias, _deviceAlias);
    await prefs.setBool(_kAutoSync, _autoSyncEnabled);
    _lastStatus = 'Configuração salva localmente.';
    notifyListeners();
    return true;
  }

  Future<void> setAutoSyncEnabled(bool enabled) async {
    _autoSyncEnabled = enabled;
    if (!enabled) {
      _autoSyncTimer?.cancel();
      _autoSyncTimer = null;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAutoSync, enabled);
    notifyListeners();
  }

  Map<String, dynamic> buildPayloadMap(
    WatchHealthSnapshot snapshot, {
    UserPhysicalProfile? profile,
  }) {
    final map = snapshot.toHealthPayload(
      deviceAlias: _deviceAlias.isEmpty ? null : _deviceAlias,
    );
    if (profile != null) {
      map['profile'] = profile.toJson();
    }
    return map;
  }

  String formatSnapshotJson(
    WatchHealthSnapshot snapshot, {
    UserPhysicalProfile? profile,
  }) {
    final payload = buildPayloadMap(snapshot, profile: profile);
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static bool _hasMeaningfulData(WatchHealthSnapshot s) {
    return s.activity != null ||
        s.sleepRecords.isNotEmpty ||
        s.battery != null ||
        s.stepsBy30Min.any((v) => v > 0) ||
        s.heartRateBy30Min.any((v) => v > 0) ||
        s.spo2By30Min.any((v) => v > 0) ||
        s.bloodPressureBy30Min.any((v) => v.isValid);
  }

  static String _fingerprint(WatchHealthSnapshot s) {
    final date = s.capturedAt.toIso8601String().substring(0, 10);
    final act = s.activity;
    final bat = s.battery;
    final sleep = s.sleepRecords.isNotEmpty ? s.sleepRecords.first : null;
    final hrNonZero = s.heartRateBy30Min.where((v) => v > 0).length;
    final spo2NonZero = s.spo2By30Min.where((v) => v > 0).length;
    final bpValid = s.bloodPressureBy30Min.where((v) => v.isValid).length;
    final stepsBuckets = s.stepsBy30Min.where((v) => v > 0).length;
    return '$date|${act?.steps}|${act?.caloriesKcal}|${act?.heartRateBpm}|${bat?.levelPercent}|${sleep?.totalMinutes}|${sleep?.deepMinutes}|$hrNonZero|$spo2NonZero|$bpValid|$stepsBuckets';
  }

  static String? _extractDateKeyFromJson(String encoded) {
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is Map<String, dynamic>) {
        final d = decoded['date'] as String?;
        if (d != null && d.length >= 10) return d.substring(0, 10);
        final cap = decoded['captured_at'] as String?;
        if (cap != null && cap.length >= 10) return cap.substring(0, 10);
      }
    } catch (_) {
      // ignore malformed
    }
    return null;
  }

  /// Agenda sincronização automática com debounce (agrupa rajadas de pacotes BLE em 1 único POST).
  void scheduleAutoSync(
    WatchHealthSnapshot snapshot, {
    UserPhysicalProfile? profile,
    Duration debounce = const Duration(seconds: 10),
  }) {
    if (!isConfigured || !_autoSyncEnabled) return;
    if (!_hasMeaningfulData(snapshot)) return;

    final fp = _fingerprint(snapshot);
    if (fp == _lastSentFingerprint && _pendingPayloads.isEmpty) return;

    _pendingAutoSnapshot = snapshot;
    _pendingAutoProfile = profile;
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer(debounce, () {
      final snap = _pendingAutoSnapshot;
      final prof = _pendingAutoProfile;
      _pendingAutoSnapshot = null;
      _pendingAutoProfile = null;
      if (snap != null) {
        unawaited(_enqueueAndFlushAuto(snap, profile: prof));
      }
    });
  }

  Future<void> _enqueueAndFlushAuto(
    WatchHealthSnapshot snapshot, {
    UserPhysicalProfile? profile,
  }) async {
    final fp = _fingerprint(snapshot);
    await enqueueSnapshot(snapshot, profile: profile, silent: true);
    final ok = await flushQueue();
    if (ok) {
      _lastSentFingerprint = fp;
    }
  }

  /// Enfileira um snapshot real para envio ao webhook (consolidando por dia para não duplicar fila offline).
  Future<void> enqueueSnapshot(
    WatchHealthSnapshot snapshot, {
    UserPhysicalProfile? profile,
    bool silent = false,
  }) async {
    final payload = buildPayloadMap(snapshot, profile: profile);
    final encoded = jsonEncode(payload);
    final dateKey = _extractDateKeyFromJson(encoded);

    if (dateKey != null) {
      final idx = _pendingPayloads.indexWhere(
        (existing) => _extractDateKeyFromJson(existing) == dateKey,
      );
      if (idx >= 0) {
        _pendingPayloads[idx] = encoded;
      } else {
        _pendingPayloads.add(encoded);
      }
    } else {
      _pendingPayloads.add(encoded);
    }

    if (_pendingPayloads.length > 30) {
      _pendingPayloads.removeAt(0);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kPendingQueue, _pendingPayloads);
    if (!silent) {
      _lastStatus =
          'Snapshot salvo na fila local (${_pendingPayloads.length} pendente(s)).';
      notifyListeners();
    }
  }

  /// Tenta enviar todos os snapshots pendentes (ou o snapshot atual) para o endpoint configurado.
  Future<bool> flushQueue({
    WatchHealthSnapshot? currentSnapshot,
    UserPhysicalProfile? profile,
  }) async {
    if (_isSending) return false;

    if (!isConfigured) {
      _lastStatus =
          'Defina a URL do webhook antes de enviar. Os dados continuam seguros na fila local.';
      notifyListeners();
      return false;
    }

    final urlError = validateEndpointUrl(_baseUrl);
    if (urlError != null) {
      _lastSyncOk = false;
      _lastStatus = urlError;
      notifyListeners();
      return false;
    }

    if (currentSnapshot != null && _hasMeaningfulData(currentSnapshot)) {
      await enqueueSnapshot(currentSnapshot, profile: profile, silent: true);
    }
    if (_pendingPayloads.isEmpty) {
      _lastStatus = 'Nenhum snapshot pendente para enviar.';
      notifyListeners();
      return true;
    }

    _isSending = true;
    notifyListeners();

    final uri = Uri.parse(_baseUrl);
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (_apiToken.isNotEmpty) 'Authorization': 'Bearer $_apiToken',
    };

    var sent = 0;
    try {
      while (_pendingPayloads.isNotEmpty) {
        final body = _pendingPayloads.first;
        final resp = await http
            .post(uri, headers: headers, body: body)
            .timeout(const Duration(seconds: 12));
        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          _pendingPayloads.removeAt(0);
          sent++;
        } else {
          _lastSyncOk = false;
          _lastStatus = resp.statusCode == 401
              ? 'Token inválido ou não autorizado (HTTP 401). Confira o Bearer Token do seu endpoint.'
              : 'Endpoint respondeu HTTP ${resp.statusCode}. Restam ${_pendingPayloads.length} na fila.';
          break;
        }
      }
      if (_pendingPayloads.isEmpty && sent > 0) {
        _lastSyncAt = DateTime.now();
        _lastSyncOk = true;
        _lastStatus = '$sent snapshot(s) enviado(s) com sucesso.';
        if (currentSnapshot != null) {
          _lastSentFingerprint = _fingerprint(currentSnapshot);
        }
      }
    } catch (_) {
      _lastSyncOk = false;
      _lastStatus =
          'Endpoint inacessível no momento (verifique rede/VPN). ${_pendingPayloads.length} item(ns) preservado(s) na fila.';
      debugPrint('[WebhookSync] flush failed (host unreachable)');
    } finally {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_kPendingQueue, _pendingPayloads);
      if (_lastSyncAt != null) {
        await prefs.setString(_kLastSyncAt, _lastSyncAt!.toIso8601String());
      }
      await prefs.setBool(_kLastSyncOk, _lastSyncOk);
      _isSending = false;
      notifyListeners();
    }

    return _pendingPayloads.isEmpty;
  }

  /// Envia em lote até 30 dias do histórico local salvo no Open Ultra para o webhook.
  Future<bool> syncHistoryRecords(
    List<DailyHealthRecord> records, {
    UserPhysicalProfile? profile,
  }) async {
    if (_isSending) return false;
    if (!isConfigured) {
      _lastStatus = 'Configure a URL do webhook antes de sincronizar.';
      notifyListeners();
      return false;
    }
    final urlError = validateEndpointUrl(_baseUrl);
    if (urlError != null) {
      _lastSyncOk = false;
      _lastStatus = urlError;
      notifyListeners();
      return false;
    }
    if (records.isEmpty) {
      _lastStatus = 'Nenhum dia salvo no histórico local do Open Ultra ainda.';
      notifyListeners();
      return false;
    }

    _isSending = true;
    notifyListeners();

    try {
      final batch = records.take(30).map((r) {
        final m = r.toJson();
        m['source'] = 'open-ultra';
        if (_deviceAlias.isNotEmpty) {
          m['device'] = {'alias': _deviceAlias, 'mac': r.deviceMac};
        }
        if (profile != null) {
          m['profile'] = profile.toJson();
        }
        return m;
      }).toList();

      final uri = Uri.parse(_baseUrl);
      final headers = <String, String>{
        'Content-Type': 'application/json',
        if (_apiToken.isNotEmpty) 'Authorization': 'Bearer $_apiToken',
      };
      final resp = await http
          .post(uri, headers: headers, body: jsonEncode(batch))
          .timeout(const Duration(seconds: 20));

      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        _lastSyncAt = DateTime.now();
        _lastSyncOk = true;
        _lastStatus =
            'Histórico sincronizado com sucesso (${batch.length} dia(s)).';
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kLastSyncAt, _lastSyncAt!.toIso8601String());
        await prefs.setBool(_kLastSyncOk, true);
        return true;
      } else {
        _lastSyncOk = false;
        _lastStatus = resp.statusCode == 401
            ? 'Token inválido ou não autorizado (HTTP 401). Confira o Bearer Token.'
            : 'Endpoint respondeu HTTP ${resp.statusCode} ao enviar histórico.';
        return false;
      }
    } catch (_) {
      _lastSyncOk = false;
      _lastStatus =
          'Não foi possível conectar ao endpoint (verifique rede/VPN).';
      debugPrint('[WebhookSync] history sync failed (host unreachable)');
      return false;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  Future<void> clearQueue() async {
    _pendingPayloads.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kPendingQueue);
    _lastStatus = 'Fila local limpa.';
    notifyListeners();
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    super.dispose();
  }
}
