/// Defensive JSON parsing utilities used across SideQuest persisted models and
/// snapshot deserialization so malformed types, missing keys, `NaN`, `Infinity`,
/// invalid dates, and out-of-range coordinates never crash recovery.
abstract final class JsonParsing {
  /// Reads a string value safely without unsafe casts.
  ///
  /// When [allowEmpty] is `false`, whitespace-only strings fall back to [fallback].
  static String safeString(
    Object? raw,
    String fallback, {
    bool allowEmpty = true,
  }) {
    if (raw is String) {
      if (!allowEmpty && raw.trim().isEmpty) {
        return fallback;
      }
      return raw;
    }
    return fallback;
  }

  /// Reads an optional string value safely, returning `null` if missing,
  /// incorrectly typed, or (when [emptyAsNull] is true) blank.
  static String? safeNullableString(
    Object? raw, {
    bool emptyAsNull = false,
  }) {
    if (raw is String) {
      if (emptyAsNull && raw.trim().isEmpty) {
        return null;
      }
      return raw;
    }
    return null;
  }

  /// Reads a boolean safely, returning [fallback] if missing or wrongly typed.
  static bool safeBool(Object? raw, bool fallback) {
    return raw is bool ? raw : fallback;
  }

  /// Reads an integer from any finite [num] value and clamps to `[min, max]`.
  ///
  /// Rejects `NaN`, `Infinity`, `-Infinity`, and non-numeric types by returning
  /// [fallback] clamped to `[min, max]`.
  static int safeInt(
    Object? raw,
    int fallback, {
    int min = 0,
    int max = 10000000,
  }) {
    final int safeFallback = fallback.clamp(min, max);
    if (raw is int) {
      return raw.clamp(min, max);
    }
    if (raw is num && raw.isFinite) {
      return raw.toInt().clamp(min, max);
    }
    return safeFallback;
  }

  /// Reads a finite [double] and clamps to `[min, max]`.
  static double safeDouble(
    Object? raw,
    double fallback, {
    double min = -double.infinity,
    double max = double.infinity,
  }) {
    final double safeFallback = fallback.clamp(min, max).toDouble();
    if (raw is num && raw.isFinite) {
      return raw.toDouble().clamp(min, max).toDouble();
    }
    return safeFallback;
  }

  /// Parses an optional latitude (`[-90, 90]`) or longitude (`[-180, 180]`),
  /// returning `null` for non-numeric, `NaN`, infinite, or out-of-range inputs.
  static double? safeCoordinate(
    Object? raw, {
    required bool isLatitude,
  }) {
    if (raw is! num || !raw.isFinite) {
      return null;
    }
    final double value = raw.toDouble();
    final double min = isLatitude ? -90.0 : -180.0;
    final double max = isLatitude ? 90.0 : 180.0;
    if (value < min || value > max) {
      return null;
    }
    return value;
  }

  /// Validates a coordinate pair so neither half survives without a valid peer.
  static ({double? latitude, double? longitude, bool hadInvalidCoordinate})
      safeCoordinatePair(
    Object? rawLatitude,
    Object? rawLongitude,
  ) {
    final double? lat = safeCoordinate(rawLatitude, isLatitude: true);
    final double? lng = safeCoordinate(rawLongitude, isLatitude: false);
    final bool providedLat = rawLatitude != null;
    final bool providedLng = rawLongitude != null;

    if (lat != null && lng != null) {
      return (latitude: lat, longitude: lng, hadInvalidCoordinate: false);
    }

    final bool hadInvalid =
        providedLat || providedLng || (lat == null) != (lng == null);
    return (
      latitude: null,
      longitude: null,
      hadInvalidCoordinate: hadInvalid && (providedLat || providedLng),
    );
  }

  /// Parses an ISO-8601 date string safely without throwing.
  static DateTime safeDateTime(Object? raw, DateTime fallback) {
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw) ?? fallback;
    }
    return fallback;
  }

  /// Resolves an enum by `.name` safely without unsafe casts.
  static T safeEnum<T extends Enum>(
    Object? raw,
    List<T> values,
    T fallback,
  ) {
    if (raw is String) {
      for (final T value in values) {
        if (value.name == raw) {
          return value;
        }
      }
    }
    return fallback;
  }

  /// Converts an arbitrary [Map] with dynamic keys into `Map<String, dynamic>`,
  /// returning `null` if [raw] is not a Map.
  static Map<String, dynamic>? asStringKeyMap(Object? raw) {
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    if (raw is Map) {
      final Map<String, dynamic> normalized = <String, dynamic>{};
      raw.forEach((Object? key, Object? value) {
        if (key != null) {
          normalized[key.toString()] = value;
        }
      });
      return normalized;
    }
    return null;
  }

  /// Parses a JSON list defensively, isolating and reporting malformed items
  /// instead of failing the entire collection.
  ///
  /// Returns `null` when [raw] itself is not a `List` (structural corruption).
  static List<T>? parseCollection<T>(
    Object? raw,
    T Function(Map<String, dynamic> itemJson) itemParser, {
    required String collectionName,
    List<String>? warnings,
  }) {
    if (raw is! List) {
      return null;
    }

    final List<T> parsed = <T>[];
    for (int i = 0; i < raw.length; i++) {
      final Map<String, dynamic>? itemMap = asStringKeyMap(raw[i]);
      if (itemMap == null) {
        warnings?.add(
          'Skipped non-object item at index $i in $collectionName.',
        );
        continue;
      }
      try {
        parsed.add(itemParser(itemMap));
      } catch (error) {
        warnings?.add(
          'Skipped corrupted item at index $i in $collectionName ($error).',
        );
      }
    }
    return parsed;
  }
}
