import '../models/agent_action.dart';

class ActionPolicy {
  ActionPolicy._();

  static const Set<String> allowedActions = {
    'open_app',
    'launch_package',
    'make_call',
    'send_sms',
    'search_contact',
    'set_alarm',
    'set_timer',
    'set_volume',
    'set_brightness',
    'send_email',
    'open_url',
    'read_screen',
    'click_element',
    'type_on_screen',
    'scroll_screen',
    'press_back',
    'execute_task',
    'general_query',
  };

  static const Set<String> sensitiveActions = {
    'make_call',
    'send_sms',
    'search_contact',
    'send_email',
    'open_url',
    'launch_package',
    'execute_task',
  };

  static final RegExp sensitiveTap = RegExp(
    r'\b(send|pay|delete|allow|install|confirm|purchase|buy|transfer|password|submit|grant)\b',
    caseSensitive: false,
  );

  static bool isAllowed(String action) => allowedActions.contains(action);

  static bool requiresConfirmation(String action) =>
      sensitiveActions.contains(action);

  static bool isSensitiveTap(String text) => sensitiveTap.hasMatch(text);

  static AgentAction? sanitize(AgentAction? action) {
    if (action == null) return null;
    if (!isAllowed(action.action)) return null;
    return action;
  }

  static bool shouldExecuteAction({
    required bool isAgentMode,
    required AgentAction? action,
  }) {
    return isAgentMode && sanitize(action) != null;
  }
}
