import 'package:flutter/material.dart';
import '../core/memory_policy.dart';
import '../models/saved_skill.dart';
import '../services/chat_history_service.dart';
import '../services/skill_memory_service.dart';
import '../services/task_history_logger.dart';
import '../widgets/confirm_dialogs.dart';

class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  final SkillMemoryService _skills = SkillMemoryService();
  List<ChatSession> _sessions = [];
  List<SavedSkill> _savedSkills = [];
  int _taskCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    final sessions = await ChatHistoryService.loadSessions();
    final skills = await _skills.listSkills();
    final tasks = await TaskHistoryLogger.readHistory();
    if (!mounted) return;
    setState(() {
      _sessions = sessions;
      _savedSkills = skills;
      _taskCount = tasks.length;
      _loading = false;
    });
  }

  Future<void> _clearChats() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete saved chats?',
      message: 'This removes every conversation stored on this phone.',
    );
    if (!confirmed) return;
    await ChatHistoryService.clearAll();
    await _reload();
  }

  Future<void> _clearSkills() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete saved skills?',
      message: 'Odin will forget replayable automation steps stored on this phone.',
    );
    if (!confirmed) return;
    await _skills.clearAll();
    await _reload();
  }

  Future<void> _clearTasks() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete task history?',
      message: 'This removes saved task traces from this phone.',
    );
    if (!confirmed) return;
    await TaskHistoryLogger.clearHistory();
    await _reload();
  }

  Future<void> _deleteSkill(SavedSkill skill) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this skill?',
      message: skill.task,
    );
    if (!confirmed) return;
    await _skills.deleteSkill(skill.id);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Memory',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Stored on this phone',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Chats, skills, and task traces are encrypted. Odin keeps up to ${MemoryPolicy.maxSessions} chats, ${MemoryPolicy.maxSkills} skills, and ${MemoryPolicy.maxTaskRecords} task records, and drops items older than ${MemoryPolicy.retention.inDays} days.',
                          style: TextStyle(
                            height: 1.45,
                            color: isDark
                                ? const Color(0xFF94A3B8)
                                : const Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _countTile(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: 'Saved chats',
                  count: _sessions.length,
                  onClear: _sessions.isEmpty ? null : _clearChats,
                ),
                _countTile(
                  icon: Icons.auto_awesome_outlined,
                  title: 'Saved skills',
                  count: _savedSkills.length,
                  onClear: _savedSkills.isEmpty ? null : _clearSkills,
                ),
                _countTile(
                  icon: Icons.history_rounded,
                  title: 'Task records',
                  count: _taskCount,
                  onClear: _taskCount == 0 ? null : _clearTasks,
                ),
                const SizedBox(height: 20),
                Text(
                  'SKILLS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                if (_savedSkills.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No saved skills yet. After a successful Agent task, Odin can remember the steps.',
                      style: TextStyle(
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  )
                else
                  ..._savedSkills.map(
                    (skill) => Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        title: Text(
                          skill.task,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${skill.steps.length} steps · ${skill.successCount} successes',
                        ),
                        trailing: IconButton(
                          tooltip: 'Delete skill',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () => _deleteSkill(skill),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _countTile({
    required IconData icon,
    required String title,
    required int count,
    required VoidCallback? onClear,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text('$count stored'),
        trailing: TextButton(
          onPressed: onClear,
          child: const Text('Delete'),
        ),
      ),
    );
  }
}
