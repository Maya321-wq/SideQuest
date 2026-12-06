import 'package:flutter/material.dart';

/// Bidirectional icon registry using compile-time constant [IconData] values.
///
/// Serializing icons by string key keeps Flutter's `--tree-shake-icons`
/// optimization intact across Android and Web builds.
abstract final class AppIcons {
  static const Map<String, IconData> _byKey = <String, IconData>{
    'shield_moon': Icons.shield_moon_rounded,
    'backpack': Icons.backpack_rounded,
    'flare': Icons.flare_rounded,
    'explore': Icons.explore_rounded,
    'light_mode': Icons.light_mode_rounded,
    'dark_mode': Icons.dark_mode_rounded,
    'diamond': Icons.diamond_rounded,
    'eco': Icons.eco_rounded,
    'pets': Icons.pets_rounded,
    'auto_awesome': Icons.auto_awesome_rounded,
    'auto_stories': Icons.auto_stories_rounded,
    'menu_book': Icons.menu_book_rounded,
    'self_improvement': Icons.self_improvement_rounded,
    'spa': Icons.spa_rounded,
    'visibility': Icons.visibility_rounded,
    'forest': Icons.forest_rounded,
    'account_balance': Icons.account_balance_rounded,
    'landscape': Icons.landscape_rounded,
    'local_fire_department': Icons.local_fire_department_rounded,
    'hiking': Icons.hiking_rounded,
    'stars': Icons.stars_rounded,
  };

  /// Returns a `const` [IconData] for [key], falling back to [fallback].
  static IconData fromKey(
    String? key, {
    IconData fallback = Icons.auto_awesome_rounded,
  }) {
    if (key == null || key.isEmpty) return fallback;
    return _byKey[key] ?? fallback;
  }

  /// Returns the serialization key for [icon], defaulting to `'auto_awesome'`.
  static String keyFor(IconData icon) {
    for (final MapEntry<String, IconData> entry in _byKey.entries) {
      if (entry.value.codePoint == icon.codePoint &&
          entry.value.fontFamily == icon.fontFamily) {
        return entry.key;
      }
    }
    return 'auto_awesome';
  }
}
