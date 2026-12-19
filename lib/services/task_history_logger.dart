import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../core/context_budget.dart';
import '../core/memory_policy.dart';
import 'encrypted_file_store.dart';

class TaskHistoryLogger {
  static Future<File> get _localFile async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/task_history.jsonl');
  }

  /// Appends a task execution record to the history file
  static Future<void> logTask(String goal, String status, int totalTokens, int steps, List<String> trace) async {
    try {
      final file = await _localFile;
      
      final data = {
        "goal": ContextBudget.clip(goal.trim(), ContextBudget.maxTurnChars),
        "status": status, // "Success", "Failed", "Cancelled"
        "total_tokens": totalTokens,
        "steps_taken": steps,
        "trace": trace
            .map((line) => ContextBudget.clip(line, ContextBudget.maxTurnChars))
            .toList(),
        "timestamp": DateTime.now().toIso8601String(),
      };

      final existing = await EncryptedFileStore.read(file);
      final lines = existing
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .toList();
      lines.add(jsonEncode(data));
      final kept = MemoryPolicy.keepLatest(lines, MemoryPolicy.maxTaskRecords);
      await EncryptedFileStore.write(file, '${kept.join('\n')}\n');
    } catch (e) {
      print('Failed to write task history: $e');
    }
  }

  /// Reads the entire task history file for previewing
  static Future<List<Map<String, dynamic>>> readHistory() async {
    try {
      final file = await _localFile;
      if (!await file.exists()) return [];

      final content = await EncryptedFileStore.read(file);
      final lines = content
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .toList();
      final kept = MemoryPolicy.keepLatest(lines, MemoryPolicy.maxTaskRecords);
      if (kept.length != lines.length) {
        await EncryptedFileStore.write(file, '${kept.join('\n')}\n');
      }
      return kept
          .map((line) => jsonDecode(line) as Map<String, dynamic>)
          .toList()
          .reversed
          .toList(); // newest first
    } catch (e) {
      print('Failed to read task history: $e');
      return [];
    }
  }

  /// Clears the task history file
  static Future<void> clearHistory() async {
    try {
      final file = await _localFile;
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      print('Failed to clear task history: $e');
    }
  }

  /// Calculates analytics from task history
  static Future<Map<String, dynamic>> getAnalytics() async {
    final history = await readHistory();
    if (history.isEmpty) {
      return {
        'totalTasks': 0,
        'successRate': 0.0,
        'successCount': 0,
        'failedCount': 0,
      };
    }

    int successCount = 0;
    int failedCount = 0;

    for (final task in history) {
      if (task['status'] == 'Success') {
        successCount++;
      } else if (task['status'] == 'Failed' || task['status'] == 'Cancelled') {
        failedCount++;
      }
    }

    return {
      'totalTasks': history.length,
      'successRate': successCount / history.length,
      'successCount': successCount,
      'failedCount': failedCount,
    };
  }
}
