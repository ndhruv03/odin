import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/saved_skill.dart';
import '../core/memory_policy.dart';
import 'encrypted_file_store.dart';

class SkillMemoryService {
  List<SavedSkill> _skills = [];
  bool _isLoaded = false;

  Future<File> get _localFile async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/skills_memory.jsonl');
  }

  Future<void> _loadSkills() async {
    if (_isLoaded) return;
    try {
      final file = await _localFile;
      if (!await file.exists()) {
        _isLoaded = true;
        return;
      }
      final content = await EncryptedFileStore.read(file);
      final lines = content.split('\n');
      _skills = lines
          .where((line) => line.trim().isNotEmpty)
          .map((line) => SavedSkill.fromJson(jsonDecode(line) as Map<String, dynamic>))
          .toList();
      final before = _skills.length;
      _applyRetention();
      _isLoaded = true;
      if (_skills.length != before) {
        await _saveAllSkills();
      }
    } catch (e) {
      print('Failed to load skills: $e');
    }
  }

  void _applyRetention() {
    _skills.removeWhere((skill) => !MemoryPolicy.isFresh(skill.lastUsed));
    _skills.sort((a, b) => b.lastUsed.compareTo(a.lastUsed));
    if (_skills.length > MemoryPolicy.maxSkills) {
      _skills = _skills.take(MemoryPolicy.maxSkills).toList();
    }
  }

  Future<void> _saveAllSkills() async {
    try {
      _applyRetention();
      final file = await _localFile;
      final lines = _skills.map((s) => jsonEncode(s.toJson())).join('\n');
      await EncryptedFileStore.write(
        file,
        lines + (lines.isNotEmpty ? '\n' : ''),
      );
    } catch (e) {
      print('Failed to save skills: $e');
    }
  }

  List<String> _extractKeywords(String text) {
    final stopWords = {'to', 'and', 'the', 'a', 'in', 'of', 'for', 'on', 'with', 'at', 'by', 'from', 'go', 'turn', 'open'};
    final words = text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), '').split(RegExp(r'\s+'));
    return words.where((w) => w.isNotEmpty && !stopWords.contains(w)).toList();
  }

  double _jaccardSimilarity(List<String> a, List<String> b) {
    if (a.isEmpty || b.isEmpty) return 0.0;
    final setA = a.toSet();
    final setB = b.toSet();
    final intersection = setA.intersection(setB).length;
    final union = setA.union(setB).length;
    return intersection / union;
  }

  Future<List<SavedSkill>> listSkills() async {
    await _loadSkills();
    return List<SavedSkill>.from(_skills);
  }

  Future<void> deleteSkill(String skillId) async {
    await _loadSkills();
    _skills.removeWhere((skill) => skill.id == skillId);
    await _saveAllSkills();
  }

  Future<List<String>> relevantHints(String taskGoal) async {
    await _loadSkills();
    if (_skills.isEmpty) return const [];

    final queryKeywords = _extractKeywords(taskGoal);
    final scored = _skills
        .map(
          (skill) => (
            skill: skill,
            score: _jaccardSimilarity(queryKeywords, skill.taskKeywords),
          ),
        )
        .where((item) => item.score >= 0.35)
        .toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    return scored
        .take(2)
        .map(
          (item) =>
              '- ${item.skill.task} (${item.skill.successCount} successful runs)',
        )
        .toList(growable: false);
  }

  Future<SavedSkill?> findSkill(String taskGoal) async {
    await _loadSkills();
    if (_skills.isEmpty) return null;

    final queryKeywords = _extractKeywords(taskGoal);
    SavedSkill? bestMatch;
    double highestSim = 0.0;

    for (final skill in _skills) {
      final sim = _jaccardSimilarity(queryKeywords, skill.taskKeywords);
      if (sim > highestSim) {
        highestSim = sim;
        bestMatch = skill;
      }
    }

    if (highestSim > 0.6) {
      return bestMatch;
    }
    return null;
  }

  Future<void> saveSkill(String taskGoal, List<ActionStep> steps) async {
    await _loadSkills();
    
    final queryKeywords = _extractKeywords(taskGoal);
    for (final skill in _skills) {
      if (_jaccardSimilarity(queryKeywords, skill.taskKeywords) > 0.8) {
        skill.successCount++;
        skill.lastUsed = DateTime.now();
        if (steps.length < skill.steps.length) {
          skill.steps.clear();
          skill.steps.addAll(steps);
        }
        await _saveAllSkills();
        return;
      }
    }

    final newSkill = SavedSkill(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      task: taskGoal,
      taskKeywords: queryKeywords,
      successCount: 1,
      failCount: 0,
      lastUsed: DateTime.now(),
      steps: steps,
    );
    _skills.add(newSkill);
    await _saveAllSkills();
  }

  Future<void> clearAll() async {
    _skills = [];
    _isLoaded = true;
    try {
      final file = await _localFile;
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      print('Failed to clear skills: $e');
    }
  }

  Future<void> recordFailure(String skillId) async {
    await _loadSkills();
    final index = _skills.indexWhere((s) => s.id == skillId);
    if (index != -1) {
      _skills[index].failCount++;
      await _saveAllSkills();
    }
  }
}
