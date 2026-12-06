import 'package:flutter/material.dart';
import 'json_parsing.dart';

/// Immutable model representing a hero's persisted Field Journal / Chronicle entry.
///
/// Supports full CRUD persistence via [LocalStorageService] and optional GPS
/// coordinates stamped by [LocationService].
@immutable
class ChronicleEntry {
  const ChronicleEntry({
    required this.id,
    required this.title,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.questId,
    this.questTitle,
    this.moodTag = 'Discovery',
    this.latitude,
    this.longitude,
  });

  final String id;
  final String title;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? questId;
  final String? questTitle;
  final String moodTag;
  final double? latitude;
  final double? longitude;

  bool get hasCoordinates =>
      latitude != null &&
      longitude != null &&
      latitude!.isFinite &&
      longitude!.isFinite &&
      latitude! >= -90.0 &&
      latitude! <= 90.0 &&
      longitude! >= -180.0 &&
      longitude! <= 180.0;

  String get formattedCoordinates {
    if (!hasCoordinates) return '';
    return '${latitude!.toStringAsFixed(4)}, ${longitude!.toStringAsFixed(4)}';
  }

  ChronicleEntry copyWith({
    String? id,
    String? title,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? questId,
    String? questTitle,
    String? moodTag,
    double? latitude,
    double? longitude,
  }) {
    return ChronicleEntry(
      id: id ?? this.id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      questId: questId ?? this.questId,
      questTitle: questTitle ?? this.questTitle,
      moodTag: moodTag ?? this.moodTag,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'notes': notes,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'questId': questId,
      'questTitle': questTitle,
      'moodTag': moodTag,
      'latitude': hasCoordinates ? latitude : null,
      'longitude': hasCoordinates ? longitude : null,
    };
  }

  factory ChronicleEntry.fromJson(Map<String, dynamic> json) {
    final DateTime now = DateTime.now();
    final DateTime parsedCreated = JsonParsing.safeDateTime(
      json['createdAt'],
      now,
    );
    final DateTime parsedUpdated = JsonParsing.safeDateTime(
      json['updatedAt'],
      parsedCreated,
    );
    final ({double? latitude, double? longitude, bool hadInvalidCoordinate})
        coords = JsonParsing.safeCoordinatePair(
      json['latitude'],
      json['longitude'],
    );

    return ChronicleEntry(
      id: JsonParsing.safeString(
        json['id'],
        'chronicle_${now.millisecondsSinceEpoch}',
        allowEmpty: false,
      ),
      title: JsonParsing.safeString(
        json['title'],
        'Untitled Revelation',
        allowEmpty: false,
      ),
      notes: JsonParsing.safeString(json['notes'], ''),
      createdAt: parsedCreated,
      updatedAt:
          parsedUpdated.isBefore(parsedCreated) ? parsedCreated : parsedUpdated,
      questId: JsonParsing.safeNullableString(
        json['questId'],
        emptyAsNull: true,
      ),
      questTitle: JsonParsing.safeNullableString(
        json['questTitle'],
        emptyAsNull: true,
      ),
      moodTag: JsonParsing.safeString(
        json['moodTag'],
        'Discovery',
        allowEmpty: false,
      ),
      latitude: coords.latitude,
      longitude: coords.longitude,
    );
  }
}
