/// External API configuration for SideQuest.
///
/// Uses the public Open-Meteo Forecast API (HTTPS, CORS-enabled, no API key
/// required) with configurable overrides for custom endpoints or headers.
abstract final class ApiConfig {
  /// Base HTTPS URL for Open-Meteo weather forecasts.
  static const String weatherBaseUrl =
      'https://api.open-meteo.com/v1/forecast';

  /// Request timeout applied to network calls so slow connections fail safely.
  static const Duration requestTimeout = Duration(seconds: 10);

  /// Fallback coordinates (Mystic Grove / Pacific Northwest temperate forest)
  /// used when device GPS permission has not been granted yet.
  static const double defaultLatitude = 47.6062;
  static const double defaultLongitude = -122.3321;
  static const String defaultRegionLabel = 'Mist Lands Outpost';

  /// Builds the forecast request URI for [latitude] and [longitude].
  static Uri buildWeatherUri({
    required double latitude,
    required double longitude,
  }) {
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
