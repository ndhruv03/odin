import 'dart:convert';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_identity.dart';
import '../models/agent_action.dart';
import '../core/context_budget.dart';
import '../core/prompts.dart';
import 'action_policy.dart';
import 'local_endpoint.dart';
import 'secure_store.dart';

class AiResponse {
  final String content;
  final int totalTokens;
  AiResponse(this.content, this.totalTokens);
}

class AiService {
  static const String _defaultBaseUrl = 'https://api.deepseek.com';
  static const String _defaultModel = 'deepseek-chat';
  static const String nvidiaBaseUrl = 'https://integrate.api.nvidia.com/v1';
  static const String nvidiaDefaultModel = 'z-ai/glm-5.2';

  /// Free, general-purpose chat endpoints verified in NVIDIA's NIM catalog.
  /// The live /models response is intersected with this list so unavailable or
  /// non-chat models never appear in Odin's NVIDIA model picker.
  static const List<String> nvidiaFreeChatModels = [
    'z-ai/glm-5.2',
    'nvidia/nemotron-3-nano-30b-a3b',
    'nvidia/nemotron-3-super-120b-a12b',
    'nvidia/nemotron-3-ultra-550b-a55b',
    'nvidia/nvidia-nemotron-nano-9b-v2',
    'openai/gpt-oss-20b',
    'openai/gpt-oss-120b',
    'meta/llama-3.3-70b-instruct',
    'meta/llama-3.2-3b-instruct',
    'meta/llama-3.1-8b-instruct',
    'meta/llama-3.1-70b-instruct',
    'mistralai/mistral-nemotron',
    'deepseek-ai/deepseek-v4-flash',
    'deepseek-ai/deepseek-v4-pro',
  ];

  static bool isNvidiaBaseUrl(String baseUrl) {
    final uri = Uri.tryParse(baseUrl.trim());
    return uri?.host.toLowerCase() == 'integrate.api.nvidia.com';
  }

  static List<String> filterNvidiaFreeModels(Iterable<String> models) {
    final availableModels = models.toSet();
    return nvidiaFreeChatModels
        .where(availableModels.contains)
        .toList(growable: false);
  }

  String? _apiKey;
  String _baseUrl = _defaultBaseUrl;
  String _model = _defaultModel;
  int _maxSteps = 15;
  bool _disableMaxSteps = false;
  double _temperature = 1.0;
  int _maxTokens = 1024;
  bool _useScreenCompression = true;
  bool _useSystemPrompt = true;
  final List<Map<String, String>> _conversationHistory = [];

  static const String _systemPrompt = AssistantPrompts.agent;
  static const String _chatSystemPrompt = AssistantPrompts.chat;

  http.Client? _inFlightClient;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _apiKey = await SecureStore.readApiKey();
    final legacyKey = prefs.getString('api_key');
    if ((_apiKey == null || _apiKey!.isEmpty) &&
        legacyKey != null &&
        legacyKey.isNotEmpty) {
      _apiKey = legacyKey;
      await SecureStore.writeApiKey(legacyKey);
      await prefs.remove('api_key');
    }
    _baseUrl = prefs.getString('api_base_url') ?? _defaultBaseUrl;
    _model = prefs.getString('api_model') ?? _defaultModel;
    _maxSteps = prefs.getInt('api_max_steps') ?? 15;
    _disableMaxSteps = prefs.getBool('api_disable_max_steps') ?? false;
    _temperature = prefs.getDouble('api_temperature') ?? 1.0;
    _maxTokens = prefs.getInt('api_max_tokens') ?? 1024;
    _useScreenCompression = prefs.getBool('api_use_screen_compression') ?? true;
    _useSystemPrompt = prefs.getBool('api_use_system_prompt') ?? true;
  }

  Future<void> saveSettings({
    required String apiKey,
    String? baseUrl,
    String? model,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    // Clean up the API key in case the user pasted "Bearer sk-..."
    String cleanApiKey = apiKey.trim();
    if (cleanApiKey.toLowerCase().startsWith('bearer ')) {
      cleanApiKey = cleanApiKey.substring(7).trim();
    }

    _apiKey = cleanApiKey;
    await SecureStore.writeApiKey(cleanApiKey);
    await prefs.remove('api_key');

    if (baseUrl != null && baseUrl.isNotEmpty) {
      _baseUrl = baseUrl;
      await prefs.setString('api_base_url', baseUrl);
    }
    if (model != null && model.isNotEmpty) {
      _model = model;
      await prefs.setString('api_model', model);
    }
  }

  Future<void> saveMaxSteps(int steps) async {
    final prefs = await SharedPreferences.getInstance();
    _maxSteps = steps;
    await prefs.setInt('api_max_steps', steps);
  }

  Future<void> saveDisableMaxSteps(bool disable) async {
    final prefs = await SharedPreferences.getInstance();
    _disableMaxSteps = disable;
    await prefs.setBool('api_disable_max_steps', disable);
  }

  Future<void> saveAdvancedSettings({
    required double temperature,
    required int maxTokens,
    required bool useScreenCompression,
    required bool useSystemPrompt,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    _temperature = temperature;
    _maxTokens = maxTokens;
    _useScreenCompression = useScreenCompression;
    _useSystemPrompt = useSystemPrompt;
    await prefs.setDouble('api_temperature', temperature);
    await prefs.setInt('api_max_tokens', maxTokens);
    await prefs.setBool('api_use_screen_compression', useScreenCompression);
    await prefs.setBool('api_use_system_prompt', useSystemPrompt);
  }

  bool get isLocalModel => LocalEndpoint.isLocalHost(_baseUrl);
  bool get requiresApiKey => LocalEndpoint.requiresApiKey(_baseUrl);
  bool get isConfigured {
    if (_baseUrl.isEmpty || _model.isEmpty) return false;
    if (!LocalEndpoint.isAllowedBaseUrl(_baseUrl)) return false;
    if (requiresApiKey) return _apiKey != null && _apiKey!.isNotEmpty;
    return true;
  }

  String get baseUrl => _baseUrl;
  String get model => _model;
  String get apiKey => _apiKey ?? '';
  int get maxSteps => _disableMaxSteps ? 50 : _maxSteps;
  double get taskTemperature => _temperature > 0.4 ? 0.4 : _temperature;
  int get rawMaxSteps => _maxSteps; // For the slider UI
  bool get disableMaxSteps => _disableMaxSteps;
  double get temperature => _temperature;
  int get maxTokens => _maxTokens;
  bool get useScreenCompression => _useScreenCompression;
  bool get useSystemPrompt => _useSystemPrompt;
  String get agentSystemPrompt => _systemPrompt;
  String get chatSystemPrompt => _chatSystemPrompt;

  int get _effectiveMaxTokens {
    // GLM is a reasoning model. With the app's 1,024-token default it can
    // consume the whole budget reasoning and finish without visible content.
    if (isNvidiaBaseUrl(_baseUrl) &&
        _model == nvidiaDefaultModel &&
        _maxTokens < 4096) {
      return 4096;
    }
    return _maxTokens;
  }

  void clearHistory() {
    _conversationHistory.clear();
  }

  void cancelInFlight() {
    _inFlightClient?.close();
    _inFlightClient = null;
  }

  void _debugLog(String message) {
    if (kDebugMode) {
      developer.log(message, name: AppIdentity.appName);
    }
  }

  Map<String, String> _headers() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'HTTP-Referer': 'https://github.com/orailnoor/private-agent',
      'X-Title': AppIdentity.appName,
    };
    final key = _apiKey ?? '';
    if (key.isNotEmpty) {
      headers['Authorization'] = 'Bearer $key';
    } else if (isLocalModel) {
      headers['Authorization'] = 'Bearer local';
    }
    return headers;
  }

  void _ensureReady() {
    if (!LocalEndpoint.isAllowedBaseUrl(_baseUrl)) {
      throw Exception(
        'This API URL is blocked. Use HTTPS, or HTTP only for a local/LAN model server.',
      );
    }
    if (requiresApiKey && (_apiKey == null || _apiKey!.isEmpty)) {
      throw Exception('API Key is not configured. Please go to Settings.');
    }
  }

  String _chatCompletionsUrl() {
    var requestUrl = _baseUrl;
    if (!requestUrl.endsWith('/chat/completions')) {
      requestUrl = requestUrl.endsWith('/')
          ? '${requestUrl}chat/completions'
          : '$requestUrl/chat/completions';
    }
    return requestUrl;
  }

  List<Map<String, String>> _withSystemPrompt(
    String systemPrompt,
    List<Map<String, String>> messages,
  ) {
    return [
      if (_useSystemPrompt) {'role': 'system', 'content': systemPrompt},
      ...messages,
    ];
  }

  void addHistoryMessage(String role, String content) {
    _conversationHistory.add({
      'role': role,
      'content': ContextBudget.clip(content, ContextBudget.maxTurnChars),
    });
    _trimHistory();
  }

  void _trimHistory() {
    if (_conversationHistory.length > ContextBudget.maxTurns) {
      _conversationHistory.removeRange(
        0,
        _conversationHistory.length - ContextBudget.maxTurns,
      );
    }
  }

  /// Send a message to the AI and get a response.
  Future<String> sendMessage(String message, {bool isAgentMode = true}) async {
    _ensureReady();

    addHistoryMessage('user', message);

    try {
      // Build the prompt including system instructions
      final systemPrompt = isAgentMode ? _systemPrompt : _chatSystemPrompt;
      final messages = [
        if (_useSystemPrompt) {'role': 'system', 'content': systemPrompt},
        ..._conversationHistory,
      ];

      String requestUrl = _baseUrl;
      if (requestUrl.endsWith('/chat/completions')) {
        requestUrl = requestUrl; // User already included it
      } else {
        if (requestUrl.endsWith('/')) {
          requestUrl = '${requestUrl}chat/completions';
        } else {
          requestUrl = '$requestUrl/chat/completions';
        }
      }

      final requestBody = jsonEncode({
        'model': _model,
        'messages': messages,
        'temperature': _temperature,
        'max_tokens': _effectiveMaxTokens,
      });

      _debugLog('API Request: $requestUrl');

      final response = await http
          .post(
            Uri.parse(requestUrl),
            headers: _headers(),
            body: requestBody,
          )
          .timeout(const Duration(minutes: 30));

      _debugLog('API Response [${response.statusCode}]');

      if (response.statusCode != 200) {
        String errorMessage = response.body;
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            if (decoded['error'] is Map<String, dynamic>) {
              errorMessage =
                  decoded['error']['message']?.toString() ?? response.body;
            } else if (decoded['error'] is String) {
              errorMessage = decoded['error'];
            }
          }
        } catch (_) {
          // ignore parsing errors, use raw body
        }
        throw Exception('API error (${response.statusCode}): $errorMessage');
      }

      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic> || !data.containsKey('choices')) {
        throw Exception('Unexpected API response format: $data');
      }

      String assistantMessage =
          data['choices'][0]['message']['content'] as String;

      // Strip <think> blocks commonly produced by reasoning models
      assistantMessage = assistantMessage
          .replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), '')
          .trim();

      if (assistantMessage.trim().isEmpty) {
        throw Exception(
          'API returned an empty response. This may be due to rate limits or API instability.',
        );
      }

      addHistoryMessage('assistant', assistantMessage);

      return assistantMessage;
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Network error: $e');
    }
  }

  /// Send a message and stream the response chunk-by-chunk.
  Stream<String> sendMessageStream(
    String message, {
    bool isAgentMode = true,
  }) async* {
    _ensureReady();
    addHistoryMessage('user', message);

    final visible = StringBuffer();
    await for (final chunk in streamPreparedMessages(
      systemPrompt: isAgentMode ? _systemPrompt : _chatSystemPrompt,
      messages: List<Map<String, String>>.from(_conversationHistory),
    )) {
      visible.write(chunk);
      yield chunk;
    }
    addHistoryMessage('assistant', visible.toString());
  }

  Future<AiResponse> sendPreparedMessages({
    required String systemPrompt,
    required List<Map<String, String>> messages,
  }) async {
    _ensureReady();
    final payload = _withSystemPrompt(systemPrompt, messages);
    final client = http.Client();
    _inFlightClient = client;
    try {
      final response = await client
          .post(
            Uri.parse(_chatCompletionsUrl()),
            headers: _headers(),
            body: jsonEncode({
              'model': _model,
              'messages': payload,
              'temperature': _temperature,
              'max_tokens': _effectiveMaxTokens,
            }),
          )
          .timeout(const Duration(minutes: 30));

      if (response.statusCode != 200) {
        throw Exception('API error (${response.statusCode}): ${response.body}');
      }

      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic> || !data.containsKey('choices')) {
        throw Exception('Unexpected API response format: $data');
      }

      var content = data['choices'][0]['message']['content'] as String;
      content = content
          .replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), '')
          .trim();
      if (content.isEmpty) {
        throw Exception(
          'API returned an empty response. This may be due to rate limits or API instability.',
        );
      }

      var tokens = 0;
      if (data['usage'] is Map && data['usage']['total_tokens'] != null) {
        tokens = data['usage']['total_tokens'] as int;
      }
      return AiResponse(content, tokens);
    } finally {
      client.close();
      if (identical(_inFlightClient, client)) {
        _inFlightClient = null;
      }
    }
  }

  Stream<String> streamPreparedMessages({
    required String systemPrompt,
    required List<Map<String, String>> messages,
  }) async* {
    _ensureReady();
    final payload = _withSystemPrompt(systemPrompt, messages);
    final client = http.Client();
    _inFlightClient = client;

    try {
      final request = http.Request('POST', Uri.parse(_chatCompletionsUrl()));
      request.headers.addAll(_headers());
      request.body = jsonEncode({
        'model': _model,
        'messages': payload,
        'temperature': _temperature,
        'max_tokens': _effectiveMaxTokens,
        'stream': true,
      });

      final response = await client
          .send(request)
          .timeout(const Duration(minutes: 30));

      if (response.statusCode != 200) {
        final body = await response.stream.bytesToString();
        throw Exception('API error (${response.statusCode}): $body');
      }

      final accumulatedContent = StringBuffer();
      var inThinkBlock = false;
      final lineStream = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter());

      await for (final line in lineStream) {
        final trimmedLine = line.trim();
        if (trimmedLine.isEmpty) continue;
        if (!trimmedLine.startsWith('data:')) continue;
        final dataStr = trimmedLine.substring(5).trim();
        if (dataStr == '[DONE]') break;
        try {
          final json = jsonDecode(dataStr);
          if (json is Map && json['choices'] is List) {
            final choices = json['choices'] as List;
            if (choices.isEmpty) continue;
            final choice = choices[0];
            if (choice is! Map) continue;
            final rawDelta = choice['delta'];
            final delta = rawDelta is Map ? rawDelta : const {};
            final rawContent = delta['content'];
            if (rawContent is String && rawContent.isNotEmpty) {
              accumulatedContent.write(rawContent);
              if (rawContent.contains('<think>')) {
                inThinkBlock = true;
                final parts = rawContent.split('<think>');
                if (parts[0].isNotEmpty) yield parts[0];
              } else if (rawContent.contains('</think>')) {
                inThinkBlock = false;
                final parts = rawContent.split('</think>');
                if (parts.length > 1 && parts[1].isNotEmpty) yield parts[1];
              } else if (!inThinkBlock) {
                yield rawContent;
              }
            }
            if (choice['finish_reason'] != null) break;
          }
        } catch (_) {
          // Ignore incomplete chunks
        }
      }

      final finalResponse = accumulatedContent
          .toString()
          .replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), '')
          .trim();
      if (finalResponse.isEmpty) {
        throw Exception(
          'The model finished without a visible answer. Increase Max Tokens '
          'or try another NVIDIA model.',
        );
      }
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Network error: $e');
    } finally {
      client.close();
      if (identical(_inFlightClient, client)) {
        _inFlightClient = null;
      }
    }
  }

  /// Send a task execution message — no conversation history, low temperature, limited tokens.
  /// This is much faster and cheaper than sendMessage.
  Future<AiResponse> sendTaskMessage(String systemPrompt, String prompt) async {
    _ensureReady();

    int maxRetries = 4;
    int currentTry = 0;

    while (true) {
      try {
        currentTry++;
        final messages = [
          if (_useSystemPrompt) {'role': 'system', 'content': systemPrompt},
          {'role': 'user', 'content': prompt},
        ];

        String requestUrl = _baseUrl;
        if (!requestUrl.endsWith('/chat/completions')) {
          if (requestUrl.endsWith('/')) {
            requestUrl = '${requestUrl}chat/completions';
          } else {
            requestUrl = '$requestUrl/chat/completions';
          }
        }

        final client = http.Client();
        _inFlightClient = client;
        final response = await client
            .post(
              Uri.parse(requestUrl),
              headers: _headers(),
              body: jsonEncode({
                'model': _model,
                'messages': messages,
                'temperature': taskTemperature,
                'max_tokens': _effectiveMaxTokens,
              }),
            )
            .timeout(const Duration(minutes: 30));
        client.close();
        if (identical(_inFlightClient, client)) {
          _inFlightClient = null;
        }

        if (response.statusCode != 200) {
          String errorMessage = response.body;
          try {
            final decoded = jsonDecode(response.body);
            if (decoded is Map<String, dynamic>) {
              if (decoded['error'] is Map<String, dynamic>) {
                errorMessage = decoded['error']['message'] ?? response.body;
              } else if (decoded['error'] is String) {
                errorMessage = decoded['error'];
              }
            }
          } catch (_) {
            // ignore parsing errors, use raw body
          }
          throw Exception('API error (${response.statusCode}): $errorMessage');
        }

        final data = jsonDecode(response.body);
        if (data is! Map<String, dynamic> || !data.containsKey('choices')) {
          throw Exception('Unexpected API response format: $data');
        }
        String content = data['choices'][0]['message']['content'] as String;

        // Strip <think> blocks commonly produced by reasoning models
        content = content
            .replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), '')
            .trim();

        if (content.trim().isEmpty) {
          throw Exception(
            'API returned an empty response. This may be due to strict rate limits or safety filters.',
          );
        }

        int tokens = 0;
        if (data.containsKey('usage') &&
            data['usage']['total_tokens'] != null) {
          tokens = data['usage']['total_tokens'] as int;
        }
        return AiResponse(content, tokens);
      } catch (e) {
        if (currentTry > maxRetries) {
          if (e is Exception) rethrow;
          throw Exception('Network error after $maxRetries retries: $e');
        }
        int delaySeconds = 3 * currentTry;
        _debugLog(
          'API call failed ($e), retrying $currentTry/$maxRetries in $delaySeconds seconds...',
        );
        await Future.delayed(Duration(seconds: delaySeconds));
      }
    }
  }

  /// Parse the AI response to check if it's an action or plain text
  AgentAction? parseAction(String response) {
    // Try to parse as JSON action
    try {
      final trimmed = response.trim();
      // Handle if the response is wrapped in code fences
      String jsonStr = trimmed;
      if (trimmed.startsWith('```')) {
        final lines = trimmed.split('\n');
        lines.removeAt(0); // Remove opening fence
        if (lines.isNotEmpty && lines.last.trim() == '```') {
          lines.removeLast(); // Remove closing fence
        }
        jsonStr = lines.join('\n').trim();
      }

      // If it looks like JSON but is missing a closing brace (common with some local models)
      if (jsonStr.startsWith('{') && !jsonStr.endsWith('}')) {
        jsonStr += '\n}';
      }

      if (jsonStr.startsWith('{') && jsonStr.contains('"action"')) {
        try {
          final json = jsonDecode(jsonStr) as Map<String, dynamic>;
          if (json.containsKey('action')) {
            return ActionPolicy.sanitize(AgentAction.fromJson(json));
          }
        } catch (e) {
          // If it still fails, it might be deeply truncated, try adding another brace
          if (e.toString().contains('Unexpected end of input')) {
            jsonStr += '\n}';
            final json = jsonDecode(jsonStr) as Map<String, dynamic>;
            if (json.containsKey('action')) {
              return ActionPolicy.sanitize(AgentAction.fromJson(json));
            }
          }
        }
      }
    } catch (_) {
      // Not JSON, it's plain text conversation
    }
    return null;
  }

  /// Fetches available models from the provider's /models endpoint
  Future<List<String>> fetchAvailableModels(
    String baseUrl,
    String apiKey,
  ) async {
    try {
      String cleanBaseUrl = baseUrl;
      // Many providers host it at /models, but some require the base URL without /chat/completions logic
      if (cleanBaseUrl.endsWith('/chat/completions')) {
        cleanBaseUrl = cleanBaseUrl.replaceAll('/chat/completions', '');
      }

      if (!LocalEndpoint.isAllowedBaseUrl(cleanBaseUrl)) {
        return [];
      }

      final headers = <String, String>{};
      if (apiKey.isNotEmpty) {
        headers['Authorization'] = 'Bearer $apiKey';
      } else if (LocalEndpoint.isLocalHost(cleanBaseUrl)) {
        headers['Authorization'] = 'Bearer local';
      }

      final response = await http.get(
        Uri.parse('$cleanBaseUrl/models'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        List<String> models;
        if (data is Map && data.containsKey('data')) {
          final modelsList = data['data'] as List;
          models = modelsList.map((m) => m['id'].toString()).toList();
        } else if (data is List) {
          models = data.map((m) => m['id'].toString()).toList();
        } else {
          return [];
        }

        if (isNvidiaBaseUrl(cleanBaseUrl)) {
          return filterNvidiaFreeModels(models);
        }
        models.sort();
        return models;
      }
      return [];
    } catch (e) {
      _debugLog('Error fetching models: $e');
      return [];
    }
  }
}
