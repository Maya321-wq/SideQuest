import 'package:flutter/material.dart';

/// Structured meteorological model parsed from the live Open-Meteo Forecast API
/// and translated into SideQuest Mystic Grove atmospheric conditions.
@immutable
class RealmWeather {
  const RealmWeather({
    required this.temperatureCelsius,
    required this.windSpeedKmh,
    required this.weatherCode,
    required this.isDay,
    required this.latitude,
    required this.longitude,
    required this.regionLabel,
    required this.fetchedAt,
    this.isUsingDefaultLocation = false,
  });

  final double temperatureCelsius;
  final double windSpeedKmh;
  final int weatherCode;
  final bool isDay;
  final double latitude;
  final double longitude;
  final String regionLabel;
  final DateTime fetchedAt;

  /// True when weather was requested with fallback default coordinates
  /// instead of a live verified device GPS reading.
  final bool isUsingDefaultLocation;

  String get formattedTemperature => '${temperatureCelsius.round()}°C';

  String get formattedWind => '${windSpeedKmh.round()} km/h';

  bool isFresh(Duration maxAge, {DateTime? now}) {
    final DateTime reference = now ?? DateTime.now();
    return reference.difference(fetchedAt) < maxAge;
  }

  /// Real meteorological condition label mapped from WMO weather codes.
  String get conditionTitle {
    if (weatherCode == 0) {
      return isDay ? 'Clear Skies' : 'Clear Starlight';
    }
    if (weatherCode <= 3) {
      return isDay ? 'Partly Mist-Veiled' : 'Moonlit Clouds';
    }
    if (weatherCode == 45 || weatherCode == 48) {
      return 'Mist Lands Fog';
    }
    if (weatherCode >= 51 && weatherCode <= 67) {
      return 'Emerald Drizzle';
    }
    if (weatherCode >= 71 && weatherCode <= 77) {
      return 'Frostfall Flurries';
    }
    if (weatherCode >= 80 && weatherCode <= 82) {
      return 'Forest Showers';
    }
    if (weatherCode >= 95) {
      return 'Arcane Tempest';
    }
    return 'Shifting Winds';
  }

  /// RPG buff description derived from live local weather conditions.
  String get rpgBonusHint {
    if (weatherCode >= 51 && weatherCode <= 82) {
      return 'Dew-Fern Bloom Active • Ideal for Herbalist Quests';
    }
    if (!isDay && weatherCode <= 3) {
      return 'Dusk-to-Midnight Window • Whispering Shrine Resonance';
    }
    if (weatherCode == 45 || weatherCode == 48) {
      return 'Lantern Glow Boosted • +15% Mist Lore Focus';
    }
    if (weatherCode >= 95) {
      return 'Inner Sanctum Shelter • Campfire Lore Recommended';
    }
    return 'Trail Conditions Clear • +10% Explorer Stamina';
  }

  IconData get icon {
    if (weatherCode == 0) {
      return isDay ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded;
    }
    if (weatherCode <= 3) {
      return isDay ? Icons.wb_cloudy_rounded : Icons.cloud_queue_rounded;
    }
    if (weatherCode == 45 || weatherCode == 48) {
      return Icons.blur_on_rounded;
    }
    if (weatherCode >= 51 && weatherCode <= 67 ||
        (weatherCode >= 80 && weatherCode <= 82)) {
      return Icons.water_drop_rounded;
    }
    if (weatherCode >= 71 && weatherCode <= 77) {
      return Icons.ac_unit_rounded;
    }
    if (weatherCode >= 95) {
      return Icons.thunderstorm_rounded;
    }
    return Icons.air_rounded;
  }

  /// Parses an Open-Meteo `/v1/forecast` JSON response payload.
  ///
  /// Throws [FormatException] when required fields or valid coordinates are missing.
  /// Never silently falls back to `(0.0, 0.0)` Null Island.
  factory RealmWeather.fromOpenMeteoJson(
    Map<String, dynamic> json, {
    required String regionLabel,
    double? requestedLatitude,
    double? requestedLongitude,
    bool isUsingDefaultLocation = false,
    DateTime? fetchedAt,
  }) {
    final Object? currentRaw = json['current'];
    if (currentRaw is! Map) {
      throw const FormatException('Missing "current" weather payload.');
    }
    final Object? temp = currentRaw['temperature_2m'];
    final Object? wind = currentRaw['wind_speed_10m'];
    final Object? code = currentRaw['weather_code'];
    final Object? isDayRaw = currentRaw['is_day'];
    final Object? latRaw = json['latitude'];
    final Object? lngRaw = json['longitude'];

    if (temp is! num ||
        !temp.isFinite ||
        wind is! num ||
        !wind.isFinite ||
        code is! num ||
        !code.isFinite) {
      throw const FormatException(
        'Incomplete or invalid meteorological values in Open-Meteo response.',
      );
    }

    final bool responseHasValidCoords = latRaw is num &&
        lngRaw is num &&
        latRaw.isFinite &&
        lngRaw.isFinite &&
        latRaw >= -90 &&
        latRaw <= 90 &&
        lngRaw >= -180 &&
        lngRaw <= 180;

    final bool requestHasValidCoords = requestedLatitude != null &&
        requestedLongitude != null &&
        requestedLatitude.isFinite &&
        requestedLongitude.isFinite &&
        requestedLatitude >= -90 &&
        requestedLatitude <= 90 &&
        requestedLongitude >= -180 &&
        requestedLongitude <= 180;

    if (!responseHasValidCoords && !requestHasValidCoords) {
      throw const FormatException(
        'Missing valid geographic coordinates in weather response.',
      );
    }

    final double safeLat =
        responseHasValidCoords ? latRaw.toDouble() : requestedLatitude!;
    final double safeLng =
        responseHasValidCoords ? lngRaw.toDouble() : requestedLongitude!;

    return RealmWeather(
      temperatureCelsius: temp.toDouble(),
      windSpeedKmh: wind.toDouble() < 0 ? 0.0 : wind.toDouble(),
      weatherCode: code.toInt(),
      isDay: (isDayRaw is num && isDayRaw.isFinite ? isDayRaw.toInt() : 1) == 1,
      latitude: safeLat,
      longitude: safeLng,
      regionLabel: regionLabel,
      fetchedAt: fetchedAt ?? DateTime.now(),
      isUsingDefaultLocation: isUsingDefaultLocation,
    );
  }
}
