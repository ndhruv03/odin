import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/models/agent_action.dart';
import 'package:private_agent/services/action_policy.dart';
import 'package:private_agent/services/local_endpoint.dart';
import 'package:private_agent/services/screen_redactor.dart';

void main() {
  test('chat mode never executes parsed actions', () {
    final action = AgentAction(
      action: 'open_app',
      params: {'app_name': 'YouTube'},
      response: 'Opening YouTube',
    );

    expect(
      ActionPolicy.shouldExecuteAction(isAgentMode: false, action: action),
      isFalse,
    );
    expect(
      ActionPolicy.shouldExecuteAction(isAgentMode: true, action: action),
      isTrue,
    );
  });

  test('unknown actions are rejected by the allowlist', () {
    final action = AgentAction(
      action: 'run_adb_command',
      params: {'command': 'id'},
      response: '',
    );
    expect(ActionPolicy.sanitize(action), isNull);
  });

  test('local endpoints allow HTTP only on local or LAN hosts', () {
    expect(
      LocalEndpoint.isAllowedBaseUrl('http://127.0.0.1:11434/v1'),
      isTrue,
    );
    expect(
      LocalEndpoint.isAllowedBaseUrl('http://192.168.1.20:11434/v1'),
      isTrue,
    );
    expect(LocalEndpoint.isAllowedBaseUrl('https://api.deepseek.com'), isTrue);
    expect(LocalEndpoint.isAllowedBaseUrl('http://example.com/v1'), isFalse);
    expect(LocalEndpoint.requiresApiKey('http://127.0.0.1:11434/v1'), isFalse);
    expect(LocalEndpoint.requiresApiKey('https://api.deepseek.com'), isTrue);
  });

  test('screen redactor hides password fields and card-like numbers', () {
    expect(
      ScreenRedactor.redactNodeText(text: 'hunter2', isPassword: true),
      '[password hidden]',
    );
    expect(
      ScreenRedactor.redact('Card 4111 1111 1111 1111'),
      contains('[redacted-number]'),
    );
  });
}
