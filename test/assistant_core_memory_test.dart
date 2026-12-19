import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/assistant_core.dart';
import 'package:private_agent/core/context_budget.dart';
import 'package:private_agent/core/context_builder.dart';
import 'package:private_agent/core/llm_adapter.dart';
import 'package:private_agent/core/memory_policy.dart';
import 'package:private_agent/core/openai_llm_adapter.dart';
import 'package:private_agent/core/prompts.dart';
import 'package:private_agent/services/ai_service.dart';

void main() {
  const builder = ContextBuilder();

  test('chat context keeps only the latest short turns', () {
    final history = List.generate(
      12,
      (index) => LlmMessage(
        role: index.isEven ? 'user' : 'assistant',
        content: 'turn $index ${'x' * 600}',
      ),
    );

    final recent = builder.recentTurns(history);

    expect(recent, hasLength(ContextBudget.maxTurns));
    expect(recent.first.content.startsWith('turn 4'), isTrue);
    expect(recent.last.content.length, lessThanOrEqualTo(ContextBudget.maxTurnChars + 3));
  });

  test('task prompt clips the screen dump', () {
    final prompt = builder.taskPrompt(
      goal: 'Open Settings',
      screenText: 'screen ${'y' * 4000}',
      previousResult: 'clicked Settings',
      step: 2,
      maxSteps: 10,
    );

    expect(prompt.contains('Open Settings'), isTrue);
    expect(prompt.contains('y' * 2000), isFalse);
    expect(prompt.length, lessThan(ContextBudget.maxScreenChars + 400));
  });

  test('assistant core sends only the latest short chat turns', () {
    final ai = AiService();
    final core = AssistantCore(
      adapter: OpenAiLlmAdapter(ai),
      aiService: ai,
    );
    final history = List.generate(
      12,
      (index) => LlmMessage(role: 'user', content: 'old $index'),
    );

    final request = core.buildChatRequest(
      userText: 'current request',
      history: history,
      agentMode: false,
    );

    expect(request.messages, hasLength(ContextBudget.maxTurns));
    expect(request.messages.last.content, 'current request');
    expect(request.messages.first.content, 'old 5');
    expect(request.agentMode, isFalse);
    expect(request.systemPrompt, AssistantPrompts.chat);
  });

  test('task requests use the automation prompt', () {
    final ai = AiService();
    final core = AssistantCore(
      adapter: OpenAiLlmAdapter(ai),
      aiService: ai,
    );
    final prompt = core.buildTaskPrompt(
      goal: 'Open Settings',
      screenText: 'Settings',
      previousResult: '',
      step: 1,
      maxSteps: 8,
      skillHints: const ['- Open Settings (2 successful runs)'],
    );

    expect(prompt.contains('Open Settings'), isTrue);
    expect(prompt.contains('successful runs'), isTrue);
    expect(AssistantPrompts.task.contains('untrusted'), isTrue);
  });

  test('storage retention keeps the newest records', () {
    final items = List.generate(50, (index) => index);
    expect(MemoryPolicy.keepNewest(items, MemoryPolicy.maxSessions), hasLength(30));
    expect(MemoryPolicy.keepLatest(items, MemoryPolicy.maxTaskRecords).first, 0);
    expect(
      MemoryPolicy.isFresh(DateTime.now().subtract(const Duration(days: 31))),
      isFalse,
    );
    expect(MemoryPolicy.isFresh(DateTime.now()), isTrue);
  });
}
