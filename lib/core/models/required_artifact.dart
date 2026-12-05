import 'package:flutter/material.dart';
import '../theme/app_icons.dart';
import 'json_parsing.dart';

/// Immutable model representing a recommended or required artifact for a quest
/// on the Quest Portal screen (e.g., Lantern, Rune Compass, Field Parchment).
@immutable
class RequiredArtifact {
  const RequiredArtifact({
    required this.id,
    required this.name,
    required this.statusLabel,
    required this.icon,
    this.isEquipped = true,
    this.useAmberAccent = false,
  });

  final String id;
  final String name;
  final String statusLabel;
  final IconData icon;
  final bool isEquipped;
  final bool useAmberAccent;

  RequiredArtifact copyWith({
    String? id,
    String? name,
    String? statusLabel,
    IconData? icon,
    bool? isEquipped,
    bool? useAmberAccent,
  }) {
    return RequiredArtifact(
      id: id ?? this.id,
      name: name ?? this.name,
      statusLabel: statusLabel ?? this.statusLabel,
      icon: icon ?? this.icon,
      isEquipped: isEquipped ?? this.isEquipped,
      useAmberAccent: useAmberAccent ?? this.useAmberAccent,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'statusLabel': statusLabel,
      'iconKey': AppIcons.keyFor(icon),
      'isEquipped': isEquipped,
      'useAmberAccent': useAmberAccent,
    };
  }

  factory RequiredArtifact.fromJson(Map<String, dynamic> json) {
    return RequiredArtifact(
      id: JsonParsing.safeString(
        json['id'],
        'req_artifact',
        allowEmpty: false,
      ),
      name: JsonParsing.safeString(
        json['name'],
        'Artifact',
        allowEmpty: false,
      ),
      statusLabel: JsonParsing.safeString(
        json['statusLabel'],
        'Ready',
        allowEmpty: false,
      ),
      icon: AppIcons.fromKey(
        JsonParsing.safeNullableString(json['iconKey']),
        fallback: Icons.flare_rounded,
      ),
      isEquipped: JsonParsing.safeBool(json['isEquipped'], true),
      useAmberAccent: JsonParsing.safeBool(json['useAmberAccent'], false),
    );
  }
}
