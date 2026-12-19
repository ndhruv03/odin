class MemoryPolicy {
  MemoryPolicy._();

  /// Stored chat sessions. Older sessions are dropped.
  static const int maxSessions = 30;

  /// Messages kept in one saved session.
  static const int maxMessagesPerSession = 40;

  /// Saved automation skills.
  static const int maxSkills = 40;

  /// Task history rows.
  static const int maxTaskRecords = 80;

  /// How long stored sessions and skills are kept.
  static const Duration retention = Duration(days: 30);

  static DateTime cutoff([DateTime? now]) =>
      (now ?? DateTime.now()).subtract(retention);

  static bool isFresh(DateTime timestamp, [DateTime? now]) =>
      !timestamp.isBefore(cutoff(now));

  static List<T> keepNewest<T>(List<T> items, int max) {
    if (items.length <= max) return items;
    return items.sublist(0, max);
  }

  static List<T> keepLatest<T>(List<T> items, int max) {
    if (items.length <= max) return items;
    return items.sublist(items.length - max);
  }
}
