import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'i18n.dart';

/// Free weather from Open-Meteo (no API key needed).
class Weather {
  final double temp;
  final int code;
  final double? max;
  final double? min;
  final String city;

  const Weather({
    required this.temp,
    required this.code,
    required this.city,
    this.max,
    this.min,
  });

  String get tempText => '${temp.round()}°';

  IconData get icon => weatherIcon(code);

  String get description => weatherText(code);
}

class Place {
  final String name;
  final double lat;
  final double lon;
  const Place(this.name, this.lat, this.lon);
}

Future<Weather?> fetchWeather(String city, double lat, double lon) async {
  try {
    final uri = Uri.parse('https://api.open-meteo.com/v1/forecast'
        '?latitude=$lat&longitude=$lon'
        '&current=temperature_2m,weather_code'
        '&daily=temperature_2m_max,temperature_2m_min'
        '&timezone=auto&forecast_days=1');
    final r = await http.get(uri).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) return null;
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final cur = j['current'] as Map<String, dynamic>;
    final daily = j['daily'] as Map<String, dynamic>?;
    double? first(dynamic list) {
      if (list is List && list.isNotEmpty && list.first is num) {
        return (list.first as num).toDouble();
      }
      return null;
    }

    return Weather(
      temp: (cur['temperature_2m'] as num).toDouble(),
      code: (cur['weather_code'] as num).toInt(),
      max: first(daily?['temperature_2m_max']),
      min: first(daily?['temperature_2m_min']),
      city: city,
    );
  } catch (e) {
    debugPrint('weather failed: $e');
    return null;
  }
}

Future<Place?> geocodeCity(String name) async {
  try {
    final uri = Uri.parse('https://geocoding-api.open-meteo.com/v1/search'
        '?name=${Uri.encodeQueryComponent(name)}&count=1');
    final r = await http.get(uri).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) return null;
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final results = j['results'];
    if (results is! List || results.isEmpty) return null;
    final m = results.first as Map<String, dynamic>;
    return Place(
      '${m['name']}',
      (m['latitude'] as num).toDouble(),
      (m['longitude'] as num).toDouble(),
    );
  } catch (e) {
    return null;
  }
}

IconData weatherIcon(int code) {
  if (code == 0) return Icons.wb_sunny_rounded;
  if (code <= 2) return Icons.wb_cloudy_outlined;
  if (code == 3) return Icons.cloud_rounded;
  if (code == 45 || code == 48) return Icons.foggy;
  if (code >= 51 && code <= 67) return Icons.grain_rounded;
  if (code >= 71 && code <= 77) return Icons.ac_unit_rounded;
  if (code >= 80 && code <= 82) return Icons.umbrella_rounded;
  if (code >= 95) return Icons.thunderstorm_rounded;
  return Icons.cloud_queue_rounded;
}

String weatherText(int code) {
  if (code == 0) return t('wClear');
  if (code <= 2) return t('wPartly');
  if (code == 3) return t('wCloudy');
  if (code == 45 || code == 48) return t('wFog');
  if (code >= 51 && code <= 57) return t('wDrizzle');
  if (code >= 61 && code <= 67) return t('wRain');
  if (code >= 71 && code <= 77) return t('wSnow');
  if (code >= 80 && code <= 82) return t('wShowers');
  if (code >= 95) return t('wThunder');
  return t('wCloudy');
}
