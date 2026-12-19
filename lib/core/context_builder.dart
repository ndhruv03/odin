import 'context_budget.dart';
import 'llm_adapter.dart';

class ContextBuilder {
  const ContextBuilder();

  List<LlmMessage> recentTurns(List<LlmMessage> history) {
    final recent = history.length <= ContextBudget.maxTurns
        ? history
        : history.sublist(history.length - ContextBudget.maxTurns);
    return recent
        .map(
          (message) => LlmMessage(
            role: message.role,
            content: ContextBudget.clip(
              message.content,
              ContextBudget.maxTurnChars,
            ),
          ),
        )
        .toList(growable: false);
  }

  String screenExcerpt(String screenText) {
    return ContextBudget.clip(screenText, ContextBudget.maxScreenChars);
  }

  String taskPrompt({
    required String goal,
    required String screenText,
    required String previousResult,
    required int step,
    required int maxSteps,
    List<String> skillHints = const [],
  }) {
    final hints = skillHints.take(ContextBudget.maxSkillHints).join('\n');
    final hintBlock = hints.isEmpty ? '' : '\nRELEVANT SAVED SKILLS:\n$hints\n';
    final previous = previousResult.trim().isEmpty
        ? ''
        : '\nPREVIOUS ACTION RESULT: ${ContextBudget.clip(previousResult, 300)}\n';

    return '''TASK: ${ContextBudget.clip(goal, ContextBudget.maxTurnChars)}
$hintBlock
CURRENT SCREEN TEXT DUMP:
${screenExcerpt(screenText)}$previous
Step $step/$maxSteps. Look at the text dump and coordinates. What is the next action?''';
  }
}
