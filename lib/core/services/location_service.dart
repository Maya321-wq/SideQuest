import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';
import '../config/api_config.dart';
import '../models/device_location_result.dart';

/// Device GPS & runtime permission contract so screens and [GameStateRepository]
/// can verify proximity and stamp coordinates without hardcoding platform checks.
abstract class LocationService {
  Future<DeviceLocationResult> getCurrentLocation();
  Future<bool> openPermissionSettings();
  double distanceBetweenMeters({
    required double startLatitude,
    required double startLongitude,
    required double endLatitude,
    required double endLongitude,
  });
}

/// Real GPS implementation backed by `package:geolocator`.
///
/// Works on Android (runtime `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION`),
/// iOS (`NSLocationWhenInUseUsageDescription`), and Web (`navigator.geolocation`),
/// handling disabled services, denied/permanently denied permissions, timeouts,
/// missing/invalid coordinates, and excessively inaccurate fixes.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService({
    this.timeout = const Duration(seconds: 12),
    this.maxAcceptableAccuracyMeters = 150.0,
  });

  final Duration timeout;
  final double maxAcceptableAccuracyMeters;

  @override
  Future<DeviceLocationResult> getCurrentLocation() async {
    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const DeviceLocationResult(
          status: DeviceLocationStatus.serviceDisabled,
          message:
              'Device location services are disabled. Enable GPS to lock onto waypoints.',
        );
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return const DeviceLocationResult(
          status: DeviceLocationStatus.denied,
          message:
              'Location permission was denied. Grant location access to verify GPS waypoints.',
        );
      }

      if (permission == LocationPermission.deniedForever) {
        return DeviceLocationResult(
          status: DeviceLocationStatus.deniedForever,
          message: kIsWeb
              ? 'Location access is blocked in your browser settings. Allow location for this site to sync GPS.'
              : 'Location permission is permanently denied. Open App Settings to enable GPS.',
        );
      }

      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      ).timeout(timeout);

      if (!ApiConfig.areValidCoordinates(
        position.latitude,
        position.longitude,
      )) {
        return const DeviceLocationResult(
          status: DeviceLocationStatus.error,
          message:
              'Received invalid GPS coordinates from device sensor. Please try again.',
        );
      }

      if (!position.accuracy.isFinite ||
          position.accuracy < 0 ||
          position.accuracy > maxAcceptableAccuracyMeters) {
        return DeviceLocationResult(
          status: DeviceLocationStatus.error,
          message:
              'GPS accuracy (±${position.accuracy.isFinite ? position.accuracy.round() : "?"} m) is too coarse to verify a waypoint. Move outdoors and retry.',
          accuracyMeters: position.accuracy.isFinite ? position.accuracy : null,
          capturedAt: position.timestamp,
        );
      }

      return DeviceLocationResult(
        status: DeviceLocationStatus.granted,
        message: 'GPS waypoint synchronized.',
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
        capturedAt: position.timestamp,
      );
    } on TimeoutException {
      return const DeviceLocationResult(
        status: DeviceLocationStatus.error,
        message:
            'GPS signal lookup timed out. Step into clearer sky and try again.',
      );
    } catch (_) {
      return const DeviceLocationResult(
        status: DeviceLocationStatus.error,
        message: 'Unable to read device GPS coordinates on this platform.',
      );
    }
  }

  @override
  Future<bool> openPermissionSettings() async {
    if (kIsWeb) {
      return false;
    }
    final bool openedAppSettings = await Geolocator.openAppSettings();
    if (openedAppSettings) return true;
    return Geolocator.openLocationSettings();
  }

  @override
  double distanceBetweenMeters({
    required double startLatitude,
    required double startLongitude,
    required double endLatitude,
    required double endLongitude,
  }) {
    return Geolocator.distanceBetween(
      startLatitude,
      startLongitude,
      endLatitude,
      endLongitude,
    );
  }
}
