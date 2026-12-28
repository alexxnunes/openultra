import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../protocol/watch_models.dart';

class FetchedWeather {
  final String cityName;
  final int currentTempC;
  final int currentConditionCode;
  final List<WeatherForecastDay> forecast7Days;

  const FetchedWeather({
    required this.cityName,
    required this.currentTempC,
    required this.currentConditionCode,
    required this.forecast7Days,
  });

  Map<String, dynamic> toJson() => {
        'cityName': cityName,
        'currentTempC': currentTempC,
        'currentConditionCode': currentConditionCode,
        'forecast7Days': forecast7Days
            .map((d) => {
                  'dayOfWeek': d.dayOfWeek,
                  'conditionCode': d.conditionCode,
                  'tempMaxC': d.tempMaxC,
                  'tempMinC': d.tempMinC,
                  'pressureHpa': d.pressureHpa,
                  'uvIndex': d.uvIndex,
                  'humidityPercent': d.humidityPercent,
                })
            .toList(),
      };

  factory FetchedWeather.fromJson(Map<String, dynamic> m) => FetchedWeather(
        cityName: m['cityName'] as String? ?? '',
        currentTempC: (m['currentTempC'] as num?)?.toInt() ?? 24,
        currentConditionCode: (m['currentConditionCode'] as num?)?.toInt() ?? 2,
        forecast7Days: (m['forecast7Days'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map((d) => WeatherForecastDay(
                  dayOfWeek: (d['dayOfWeek'] as num?)?.toInt() ?? 0,
                  conditionCode: (d['conditionCode'] as num?)?.toInt() ?? 2,
                  tempMaxC: (d['tempMaxC'] as num?)?.toInt() ?? 26,
                  tempMinC: (d['tempMinC'] as num?)?.toInt() ?? 18,
                  pressureHpa: (d['pressureHpa'] as num?)?.toInt() ?? 1013,
                  uvIndex: (d['uvIndex'] as num?)?.toInt() ?? 5,
                  humidityPercent: (d['humidityPercent'] as num?)?.toInt() ?? 60,
                ))
            .toList(),
      );
}

/// Serviço de clima automático 100% aberto usando Open-Meteo (sem API key),
/// com cache persistente local para nunca perder dados quando offline.
class OpenMeteoWeatherService {
  static const _kCityKey = 'weather_city_name';
  static const _kCachedWeatherKey = 'weather_cached_payload_v1';

  Future<void> saveCachedWeather(FetchedWeather weather) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCachedWeatherKey, jsonEncode(weather.toJson()));
  }

  Future<FetchedWeather?> loadCachedWeather() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kCachedWeatherKey);
      if (raw == null || raw.isEmpty) return null;
      return FetchedWeather.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<String> loadSavedCity() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kCityKey) ?? 'São Paulo';
  }

  Future<void> saveCity(String city) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCityKey, city.trim());
  }

  /// Mapeia código WMO (Open-Meteo) para código de ícone do Ultra5:
  /// 1 = ensolarado/limpo, 2 = parcialmente nublado, 3 = nublado, 4 = chuva leve, 5 = chuva/tempestade.
  static int mapWmoToWatchCondition(int wmo) {
    if (wmo == 0) return 1;
    if (wmo <= 2) return 2;
    if (wmo <= 48) return 3;
    if (wmo <= 65 || (wmo >= 80 && wmo <= 82)) return 4;
    return 5;
  }

  Future<FetchedWeather> fetchByCity(String cityName) async {
    final query = cityName.trim();
    if (query.isEmpty) {
      throw ArgumentError('Informe o nome da cidade.');
    }

    // 1. Geocoding aberto do Open-Meteo
    final geoUri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
      'name': query,
      'count': '1',
      'language': 'pt',
      'format': 'json',
    });
    final geoResp = await http.get(geoUri).timeout(const Duration(seconds: 10));
    if (geoResp.statusCode != 200) {
      throw Exception('Falha ao buscar cidade (HTTP ${geoResp.statusCode}).');
    }
    final geoJson = jsonDecode(geoResp.body) as Map<String, dynamic>;
    final results = geoJson['results'] as List<dynamic>?;
    if (results == null || results.isEmpty) {
      throw Exception('Cidade "$query" não encontrada.');
    }
    final first = results.first as Map<String, dynamic>;
    final lat = (first['latitude'] as num).toDouble();
    final lon = (first['longitude'] as num).toDouble();
    final resolvedName = (first['name'] as String?) ?? query;

    final result = await fetchByCoordinates(
      latitude: lat,
      longitude: lon,
      cityLabel: resolvedName,
    );
    await saveCity(resolvedName);
    return result;
  }

  /// Busca clima atual + previsão de 7 dias diretamente por coordenadas GPS reais (Open-Meteo).
  Future<FetchedWeather> fetchByCoordinates({
    required double latitude,
    required double longitude,
    String cityLabel = '',
  }) async {
    final wxUri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': latitude.toStringAsFixed(4),
      'longitude': longitude.toStringAsFixed(4),
      'current':
          'temperature_2m,weather_code,relative_humidity_2m,surface_pressure',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min,uv_index_max',
      'timezone': 'auto',
      'forecast_days': '7',
    });
    final wxResp = await http.get(wxUri).timeout(const Duration(seconds: 10));
    if (wxResp.statusCode != 200) {
      throw Exception('Falha ao buscar previsão (HTTP ${wxResp.statusCode}).');
    }
    final wxJson = jsonDecode(wxResp.body) as Map<String, dynamic>;
    final current = wxJson['current'] as Map<String, dynamic>;
    final daily = wxJson['daily'] as Map<String, dynamic>;

    final curTemp = (current['temperature_2m'] as num).round();
    final curWmo = (current['weather_code'] as num).toInt();
    final curHumidity = (current['relative_humidity_2m'] as num?)?.round() ?? 65;
    final curPressure = (current['surface_pressure'] as num?)?.round() ?? 1013;

    final times = (daily['time'] as List<dynamic>).cast<String>();
    final codes = (daily['weather_code'] as List<dynamic>).cast<num>();
    final maxs = (daily['temperature_2m_max'] as List<dynamic>).cast<num>();
    final mins = (daily['temperature_2m_min'] as List<dynamic>).cast<num>();
    final uvs = (daily['uv_index_max'] as List<dynamic>).cast<num>();

    final days = <WeatherForecastDay>[];
    for (var i = 0; i < times.length && i < 7; i++) {
      final dt = DateTime.parse(times[i]);
      final dow = dt.weekday % 7; // 0=dom, 1=seg, ..., 6=sáb
      days.add(
        WeatherForecastDay(
          dayOfWeek: dow,
          conditionCode: mapWmoToWatchCondition(codes[i].toInt()),
          tempMaxC: maxs[i].round(),
          tempMinC: mins[i].round(),
          pressureHpa: curPressure,
          uvIndex: uvs[i].round().clamp(0, 15),
          humidityPercent: curHumidity.clamp(0, 100),
        ),
      );
    }

    final displayLabel = cityLabel.trim().isNotEmpty
        ? cityLabel.trim()
        : 'GPS (${latitude.toStringAsFixed(2)}, ${longitude.toStringAsFixed(2)})';

    return FetchedWeather(
      cityName: displayLabel,
      currentTempC: curTemp,
      currentConditionCode: mapWmoToWatchCondition(curWmo),
      forecast7Days: days,
    );
  }
}
