class LlmMessage {
  final String role;
  final String content;

  const LlmMessage({required this.role, required this.content});

  Map<String, String> toMap() => {'role': role, 'content': content};
}

class LlmRequest {
  final String systemPrompt;
  final List<LlmMessage> messages;
  final bool agentMode;
  final bool taskMode;

  const LlmRequest({
    required this.systemPrompt,
    required this.messages,
    required this.agentMode,
    this.taskMode = false,
  });
}

class LlmResult {
  final String content;
  final int totalTokens;

  const LlmResult({required this.content, this.totalTokens = 0});
}

abstract class LlmAdapter {
  Future<LlmResult> complete(LlmRequest request);
  Stream<String> completeStream(LlmRequest request);
  void cancel();
}
