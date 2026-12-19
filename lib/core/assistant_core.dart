import '../models/agent_action.dart';
import '../services/action_policy.dart';
import '../services/ai_service.dart';
import 'context_budget.dart';
import 'context_builder.dart';
import 'llm_adapter.dart';
import 'prompts.dart';

class AssistantTurn {
  final String text;
  final AgentAction? action;

  const AssistantTurn({required this.text, this.action});
}

class AssistantCore {
  AssistantCore({
    required this.adapter,
    required this.aiService,
    this.contextBuilder = const ContextBuilder(),
  });

  final LlmAdapter adapter;
  final AiService aiService;
  final ContextBuilder contextBuilder;
  final List<LlmMessage> _history = [];

  String personality({required bool agentMode}) {
    return agentMode ? AssistantPrompts.agent : AssistantPrompts.chat;
  }

  void remember(String role, String content) {
    _history.add(
      LlmMessage(
        role: role,
        content: ContextBudget.clip(content, ContextBudget.maxTurnChars),
      ),
    );
    if (_history.length > ContextBudget.maxTurns) {
      _history.removeRange(0, _history.length - ContextBudget.maxTurns);
    }
  }

  void clearHistory() => _history.clear();

  void loadHistory(Iterable<LlmMessage> messages) {
    _history
      ..clear()
      ..addAll(contextBuilder.recentTurns(messages.toList()));
  }

  LlmRequest buildChatRequest({
    required String userText,
    required List<LlmMessage> history,
    required bool agentMode,
  }) {
    final turns = contextBuilder.recentTurns([
      ...history,
      LlmMessage(role: 'user', content: userText),
    ]);
    return LlmRequest(
      systemPrompt: personality(agentMode: agentMode),
      messages: turns,
      agentMode: agentMode,
    );
  }

  Stream<String> streamChat({
    required String userText,
    required bool agentMode,
  }) async* {
    final request = buildChatRequest(
      userText: userText,
      history: List<LlmMessage>.from(_history),
      agentMode: agentMode,
    );
    remember('user', userText);

    final visible = StringBuffer();
    await for (final chunk in adapter.completeStream(request)) {
      visible.write(chunk);
      yield chunk;
    }
    remember('assistant', visible.toString());
  }

  String buildTaskPrompt({
    required String goal,
    required String screenText,
    required String previousResult,
    required int step,
    required int maxSteps,
    List<String> skillHints = const [],
  }) {
    return contextBuilder.taskPrompt(
      goal: goal,
      screenText: screenText,
      previousResult: previousResult,
      step: step,
      maxSteps: maxSteps,
      skillHints: skillHints,
    );
  }

  Future<LlmResult> completeTask(String prompt) {
    return adapter.complete(
      LlmRequest(
        systemPrompt: AssistantPrompts.task,
        messages: [LlmMessage(role: 'user', content: prompt)],
        agentMode: true,
        taskMode: true,
      ),
    );
  }

  Future<AssistantTurn> interpret(
    LlmResult result, {
    required bool agentMode,
  }) async {
    final action = agentMode ? aiService.parseAction(result.content) : null;
    final allowed =
        ActionPolicy.shouldExecuteAction(isAgentMode: agentMode, action: action)
        ? action
        : null;
    return AssistantTurn(text: result.content, action: allowed);
  }

  void cancel() => adapter.cancel();
}
