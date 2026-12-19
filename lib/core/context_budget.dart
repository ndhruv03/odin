class ContextBudget {
  ContextBudget._();

  /// Recent turns sent to the model. Older turns stay on disk.
  static const int maxTurns = 8;

  /// Characters kept from one chat turn.
  static const int maxTurnChars = 500;

  /// Characters of screen text included in one automation step.
  static const int maxScreenChars = 1800;

  /// Matching skill summaries included with a task.
  static const int maxSkillHints = 2;

  static String clip(String value, int maxChars) {
    final trimmed = value.trim();
    if (trimmed.length <= maxChars) return trimmed;
    return '${trimmed.substring(0, maxChars)}...';
  }
}
