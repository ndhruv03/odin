import '../services/ai_service.dart';
import 'llm_adapter.dart';

class OpenAiLlmAdapter implements LlmAdapter {
  OpenAiLlmAdapter(this._aiService);

  final AiService _aiService;

  @override
  Future<LlmResult> complete(LlmRequest request) async {
    if (request.taskMode) {
      final prompt = request.messages.isEmpty
          ? ''
          : request.messages.last.content;
      final response = await _aiService.sendTaskMessage(
        request.systemPrompt,
        prompt,
      );
      return LlmResult(
        content: response.content,
        totalTokens: response.totalTokens,
      );
    }

    final response = await _aiService.sendPreparedMessages(
      systemPrompt: request.systemPrompt,
      messages: request.messages.map((message) => message.toMap()).toList(),
    );
    return LlmResult(
      content: response.content,
      totalTokens: response.totalTokens,
    );
  }

  @override
  Stream<String> completeStream(LlmRequest request) {
    return _aiService.streamPreparedMessages(
      systemPrompt: request.systemPrompt,
      messages: request.messages.map((message) => message.toMap()).toList(),
    );
  }

  @override
  void cancel() => _aiService.cancelInFlight();
}
