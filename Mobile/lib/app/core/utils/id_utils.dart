class IdUtils {
  /// Safely extracts an ID from a map, checking both '_id' and 'id' keys.
  /// Returns null if neither is found.
  static String? safeId(dynamic data) {
    if (data == null) return null;
    if (data is String) return data;
    if (data is Map) {
      final id = data['_id'] ?? data['id'];
      return id?.toString();
    }
    return null;
  }

  /// Safely extracts an ID from a map and throws a descriptive error if not found.
  /// Useful for mandatory navigation arguments.
  static String requiredId(dynamic data, String context) {
    final id = safeId(data);
    if (id == null) {
      throw ArgumentError('Required ID missing in $context. Data: $data');
    }
    return id;
  }
}
