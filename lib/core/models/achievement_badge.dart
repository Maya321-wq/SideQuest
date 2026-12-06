import 'package:flutter/material.dart';
import '../theme/app_icons.dart';
import 'json_parsing.dart';

/// Filterable categories for the "Badges of Honor" section on Hero's Journey.
enum BadgeCategory {
  all(label: 'All'),
  recent(label: 'Recent'),
  mystic(label: 'Mystic'),
  mastery(label: 'Mastery');

  const BadgeCategory({required this.label});

  final String label;
}

/// Visual accent palette for individual achievement badge tiles.
enum BadgeAccentStyle {
  gold,
  purple,
  mint,
  teal,
}

/// Immutable model representing an achievement badge on the Hero's Journey screen.
@immutable
class AchievementBadge {
  const AchievementBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.loreDetails,
    required this.category,
    required this.xpBonus,
    required this.icon,
    required this.isUnlocked,
    this.currentProgress = 1,
    this.targetProgress = 1,
    this.accentStyle = BadgeAccentStyle.mint,
    this.isRecent = false,
  });

  final String id;
  final String title;
  final String description;
  final String loreDetails;
  final BadgeCategory category;
  final int xpBonus;
  final IconData icon;
  final bool isUnlocked;
  final int currentProgress;
  final int targetProgress;
  final BadgeAccentStyle accentStyle;
  final bool isRecent;

  double get progressRatio {
    if (targetProgress <= 0) return 0.0;
    return (currentProgress / targetProgress).clamp(0.0, 1.0);
  }

  String get progressLabel => '$currentProgress / $targetProgress';

  AchievementBadge copyWith({
    String? id,
    String? title,
    String? description,
    String? loreDetails,
    BadgeCategory? category,
    int? xpBonus,
    IconData? icon,
    bool? isUnlocked,
    int? currentProgress,
    int? targetProgress,
    BadgeAccentStyle? accentStyle,
    bool? isRecent,
  }) {
    return AchievementBadge(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      loreDetails: loreDetails ?? this.loreDetails,
      category: category ?? this.category,
      xpBonus: xpBonus ?? this.xpBonus,
      icon: icon ?? this.icon,
      isUnlocked: isUnlocked ?? this.isUnlocked,
      currentProgress: currentProgress ?? this.currentProgress,
      targetProgress: targetProgress ?? this.targetProgress,
      accentStyle: accentStyle ?? this.accentStyle,
      isRecent: isRecent ?? this.isRecent,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'description': description,
      'loreDetails': loreDetails,
      'category': category.name,
      'xpBonus': xpBonus,
      'iconKey': AppIcons.keyFor(icon),
      'isUnlocked': isUnlocked,
      'currentProgress': currentProgress,
      'targetProgress': targetProgress,
      'accentStyle': accentStyle.name,
      'isRecent': isRecent,
    };
  }

  factory AchievementBadge.fromJson(Map<String, dynamic> json) {
    final bool unlocked = JsonParsing.safeBool(json['isUnlocked'], false);
    final int safeTarget = JsonParsing.safeInt(
      json['targetProgress'],
      1,
      min: 1,
      max: 10000,
    );
    final int safeCurrent = JsonParsing.safeInt(
      json['currentProgress'],
      unlocked ? safeTarget : 0,
      min: 0,
      max: safeTarget,
    );

    return AchievementBadge(
      id: JsonParsing.safeString(
        json['id'],
        'badge_unknown',
        allowEmpty: false,
      ),
      title: JsonParsing.safeString(json['title'], 'Badge', allowEmpty: false),
      description: JsonParsing.safeString(json['description'], ''),
      loreDetails: JsonParsing.safeString(json['loreDetails'], ''),
      category: JsonParsing.safeEnum<BadgeCategory>(
        json['category'],
        BadgeCategory.values,
        BadgeCategory.mystic,
      ),
      xpBonus: JsonParsing.safeInt(
        json['xpBonus'],
        100,
        min: 0,
        max: 100000,
      ),
      icon: AppIcons.fromKey(
        JsonParsing.safeNullableString(json['iconKey']),
        fallback: Icons.auto_awesome_rounded,
      ),
      isUnlocked: unlocked,
      currentProgress: unlocked ? safeTarget : safeCurrent,
      targetProgress: safeTarget,
      accentStyle: JsonParsing.safeEnum<BadgeAccentStyle>(
        json['accentStyle'],
        BadgeAccentStyle.values,
        BadgeAccentStyle.mint,
      ),
      isRecent: JsonParsing.safeBool(json['isRecent'], false),
    );
  }
}
