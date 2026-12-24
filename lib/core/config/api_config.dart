/// Centralized external API configuration for SideQuest Phase 3.
///
/// Open-Meteo provides keyless real-time forecast telemetry suitable for
/// Android, iOS, and Web builds without exposing secrets in client code.
abstract final class ApiConfig {
  static const String weatherBaseUrl = 'https://api.open-meteo.com/v1/forecast';
  static const Duration requestTimeout = Duration(seconds: 10);

  /// Cache TTL to prevent redundant network requests during tab switches.
  static const Duration weatherCacheTtl = Duration(minutes: 10);

  /// Fallback coordinates (Mystic Grove / Pacific Northwest temperate forest)
  /// used only when device GPS permission has not been granted yet.
  static const double defaultLatitude = 47.6062;
  static const double defaultLongitude = -122.3321;
  static const String defaultRegionLabel = 'Mist Lands Outpost';

  /// Validates that [latitude] and [longitude] are finite real-world coordinates.
  static bool areValidCoordinates(double latitude, double longitude) {
    return latitude.isFinite &&
        longitude.isFinite &&
        latitude >= -90.0 &&
        latitude <= 90.0 &&
        longitude >= -180.0 &&
        longitude <= 180.0;
  }

  /// Builds the forecast request URI for validated [latitude] and [longitude].
  static Uri buildWeatherUri({
    required double latitude,
    required double longitude,
  }) {
    if (!areValidCoordinates(latitude, longitude)) {
      throw ArgumentError(
        'Invalid weather coordinates ($latitude, $longitude). Expected lat [-90, 90], lng [-180, 180].',
      );
    }
    return Uri.parse(weatherBaseUrl).replace(
      queryParameters: <String, String>{
        'latitude': latitude.toStringAsFixed(4),
        'longitude': longitude.toStringAsFixed(4),
        'current': 'temperature_2m,weather_code,wind_speed_10m,is_day',
        'timezone': 'auto',
      },
    );
  }
}
