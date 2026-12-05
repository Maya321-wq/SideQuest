import 'package:flutter/material.dart';

/// Permission & availability outcome from a real device GPS lookup.
enum DeviceLocationStatus {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
  error,
}

/// Structured result returned by [LocationService] when reading device GPS.
@immutable
class DeviceLocationResult {
  const DeviceLocationResult({
    required this.status,
    required this.message,
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    this.capturedAt,
  });

  final DeviceLocationStatus status;
  final String message;
  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;
  final DateTime? capturedAt;

  bool get hasValidCoordinates =>
      latitude != null &&
      longitude != null &&
      latitude!.isFinite &&
      longitude!.isFinite &&
      latitude! >= -90.0 &&
      latitude! <= 90.0 &&
      longitude! >= -180.0 &&
      longitude! <= 180.0;

  bool get isSuccess =>
      status == DeviceLocationStatus.granted && hasValidCoordinates;

  bool get needsSettingsAction =>
      status == DeviceLocationStatus.deniedForever ||
      status == DeviceLocationStatus.serviceDisabled;

  String get formattedCoordinates {
    if (!hasValidCoordinates) return 'Unavailable';
    return '${latitude!.toStringAsFixed(4)}°, ${longitude!.toStringAsFixed(4)}°';
  }
}
