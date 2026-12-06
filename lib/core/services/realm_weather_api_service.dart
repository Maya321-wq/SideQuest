import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/realm_weather.dart';

/// Typed exception surfaced when [RealmWeatherApiService] encounters a network,
/// timeout, HTTP status, or JSON parsing failure.
class WeatherApiException implements Exception {
  const WeatherApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => statusCode != null
      ? 'WeatherApiException($statusCode): $message'
      : 'WeatherApiException: $message';
}

/// Network service fetching real-time weather conditions from Open-Meteo and
/// converting them into SideQuest [RealmWeather] atmospheric telemetry.
class RealmWeatherApiService {
  RealmWeatherApiService({
    http.Client? client,
    Duration? timeout,
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _timeout = timeout ?? ApiConfig.requestTimeout;

  final http.Client _client;
  final bool _ownsClient;
  final Duration _timeout;

  /// Requests live weather for [latitude] and [longitude].
  ///
  /// Throws [WeatherApiException] on offline failures, HTTP error codes, empty
  /// responses, invalid JSON payloads, or timeouts.
  Future<RealmWeather> fetchCurrentWeather({
    double latitude = ApiConfig.defaultLatitude,
    double longitude = ApiConfig.defaultLongitude,
    String regionLabel = ApiConfig.defaultRegionLabel,
  }) async {
    final Uri uri = ApiConfig.buildWeatherUri(
      latitude: latitude,
      longitude: longitude,
    );

    final http.Response response;
    try {
      response = await _client.get(
        uri,
        headers: const <String, String>{'Accept': 'application/json'},
      ).timeout(_timeout);
    } on TimeoutException {
      throw const WeatherApiException(
        'Atmospheric oracle timed out. Check your connection and retry.',
      );
    } on http.ClientException {
      throw const WeatherApiException(
        'Unable to reach the realm weather oracle. You appear to be offline.',
      );
    } catch (_) {
      throw const WeatherApiException(
        'Network connection failed while contacting the weather oracle.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw WeatherApiException(
        'Weather oracle returned server error (${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    if (response.body.trim().isEmpty) {
      throw const WeatherApiException(
        'Weather oracle returned an empty response.',
      );
    }

    try {
      final Object? decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Unexpected non-object weather JSON.');
      }
      return RealmWeather.fromOpenMeteoJson(
        decoded,
        regionLabel: regionLabel,
      );
    } on FormatException catch (error) {
      throw WeatherApiException(
        'Received invalid weather data: ${error.message}',
      );
    }
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
