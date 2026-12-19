import '../models/agent_action.dart';
import '../models/chat_message.dart';
import 'action_policy.dart';
import 'app_launcher_service.dart';
import 'contacts_service.dart';
import 'communication_service.dart';
import 'alarm_service.dart';
import 'system_control_service.dart';
import 'screen_automation_service.dart';
import 'task_executor.dart';
import 'ai_service.dart';

typedef ConfirmCallback = Future<bool> Function(String title, String message);
typedef ChoiceCallback = Future<String?> Function(
  String title,
  List<String> options,
);

class ActionHandler {
  final AppLauncherService _appLauncher = AppLauncherService();
  final ContactsService _contacts = ContactsService();
  final CommunicationService _communication = CommunicationService();
  final AlarmService _alarm = AlarmService();
  final SystemControlService _systemControl = SystemControlService();
  final ScreenAutomationService _screenAutomation = ScreenAutomationService();

  ScreenAutomationService get screenAutomation => _screenAutomation;

  TaskExecutor? _currentExecutor;

  Future<AgentActionResult> execute(
    AgentAction action, {
    AiService? aiService,
    void Function(String)? onProgress,
    ConfirmCallback? confirm,
    ChoiceCallback? choose,
    bool isAgentMode = true,
  }) async {
    try {
      final sanitized = ActionPolicy.sanitize(action);
      if (!ActionPolicy.shouldExecuteAction(
        isAgentMode: isAgentMode,
        action: sanitized,
      )) {
        return AgentActionResult(
          actionType: action.action,
          success: false,
          details: 'This action is only available in Agent mode.',
        );
      }

      final safeAction = sanitized!;
      if (ActionPolicy.requiresConfirmation(safeAction.action)) {
        final approved = await _confirmAction(safeAction, confirm, choose);
        if (!approved) {
          return AgentActionResult(
            actionType: safeAction.action,
            success: false,
            details: 'Cancelled.',
          );
        }
      }

      String result;

      switch (safeAction.action) {
        case 'open_app':
          result = await _openApp(
            safeAction.params['app_name'] as String? ?? '',
            choose,
          );
          break;

        case 'launch_package':
          final packageName = safeAction.params['package_name'] as String? ?? '';
          result = await _appLauncher.openPackage(packageName);
          break;

        case 'make_call':
          result = await _makeCall(safeAction, choose);
          break;

        case 'send_sms':
          result = await _sendSms(safeAction, choose);
          break;

        case 'search_contact':
          result = await _contacts.searchAndFormat(
            safeAction.params['query'] as String? ?? '',
          );
          break;

        case 'set_alarm':
          result = await _alarm.setAlarm(
            hour: (safeAction.params['hour'] as num?)?.toInt() ?? 0,
            minute: (safeAction.params['minute'] as num?)?.toInt() ?? 0,
            label: safeAction.params['label'] as String?,
          );
          break;

        case 'set_timer':
          result = await _alarm.setTimer(
            seconds: (safeAction.params['seconds'] as num?)?.toInt() ?? 60,
            label: safeAction.params['label'] as String?,
          );
          break;

        case 'set_volume':
          result = await _systemControl.setVolume(
            (safeAction.params['level'] as num?)?.toInt() ?? 50,
          );
          break;

        case 'set_brightness':
          result = await _systemControl.setBrightness(
            (safeAction.params['level'] as num?)?.toInt() ?? 50,
          );
          break;

        case 'send_email':
          result = await _communication.sendEmail(
            to: safeAction.params['to'] as String? ?? '',
            subject: safeAction.params['subject'] as String?,
            body: safeAction.params['body'] as String?,
          );
          break;

        case 'open_url':
          result = await _appLauncher.openUrl(
            safeAction.params['url'] as String? ?? '',
          );
          break;

        case 'read_screen':
          result = await _screenAutomation.getScreenDescription();
          break;

        case 'click_element':
          final text = safeAction.params['text'] as String? ?? '';
          final success = await _screenAutomation.clickByText(text);
          result = success ? 'Clicked "$text"' : 'Could not find "$text" to click';
          break;

        case 'type_on_screen':
          final text = safeAction.params['text'] as String? ?? '';
          final hint = safeAction.params['field_hint'] as String?;
          final success = await _screenAutomation.typeText(text, fieldHint: hint);
          result = success ? 'Typed "$text"' : 'Could not type into field';
          break;

        case 'scroll_screen':
          final direction = safeAction.params['direction'] as String? ?? 'down';
          final success = await _screenAutomation.scroll(direction);
          result = success ? 'Scrolled $direction' : 'Could not scroll';
          break;

        case 'press_back':
          final success = await _screenAutomation.pressBack();
          result = success ? 'Pressed back' : 'Could not press back';
          break;

        case 'execute_task':
          final goal = safeAction.params['goal'] as String? ?? safeAction.response;
          if (aiService == null) {
            result = 'AI service not available for task execution.';
            break;
          }
          _currentExecutor = TaskExecutor(
            aiService: aiService,
            screenService: _screenAutomation,
            appLauncher: _appLauncher,
            onProgress: onProgress,
            confirmSensitive: confirm,
            chooseOption: choose,
          );
          result = await _currentExecutor!.executeTask(goal);
          _currentExecutor = null;
          break;

        default:
          result = safeAction.response;
      }

      return AgentActionResult(
        actionType: safeAction.action,
        success: true,
        details: result,
      );
    } catch (e) {
      return AgentActionResult(
        actionType: action.action,
        success: false,
        details: 'Error: $e',
      );
    }
  }

  Future<bool> _confirmAction(
    AgentAction action,
    ConfirmCallback? confirm,
    ChoiceCallback? choose,
  ) async {
    if (confirm == null) return false;

    switch (action.action) {
      case 'make_call':
        final resolved = await _resolvePhone(action, choose);
        if (resolved == null) return false;
        return confirm('Place call?', 'Call $resolved?');
      case 'send_sms':
        final resolved = await _resolvePhone(action, choose);
        if (resolved == null) return false;
        final message = action.params['message'] as String? ?? '';
        return confirm(
          'Open SMS composer?',
          'Open a message to $resolved with:\n$message\n\nOdin will not tap Send automatically.',
        );
      case 'search_contact':
        return confirm(
          'Search contacts?',
          'Look up contacts matching "${action.params['query'] ?? ''}"?',
        );
      case 'execute_task':
        return confirm(
          'Start phone control?',
          'Odin will read the screen and operate other apps to complete:\n${action.params['goal'] ?? action.response}',
        );
      case 'open_url':
        return confirm('Open URL?', '${action.params['url'] ?? ''}');
      case 'send_email':
        return confirm('Open email?', 'Compose email to ${action.params['to'] ?? ''}');
      case 'launch_package':
        return confirm(
          'Launch app?',
          'Open package ${action.params['package_name'] ?? ''}?',
        );
      default:
        return confirm('Confirm action', 'Run ${action.action}?');
    }
  }

  Future<String?> _resolvePhone(AgentAction action, ChoiceCallback? choose) async {
    final phoneNumber = action.params['phone_number'] as String?;
    if (phoneNumber != null && phoneNumber.trim().isNotEmpty) {
      return phoneNumber.trim();
    }

    final contactName = action.params['contact_name'] as String?;
    if (contactName == null || contactName.trim().isEmpty) return null;

    final matches = await _contacts.searchContacts(contactName);
    final withPhones = matches.where((c) => c.phones.isNotEmpty).toList();
    if (withPhones.isEmpty) return null;
    if (withPhones.length == 1 || choose == null) {
      return '${withPhones.first.displayName} (${withPhones.first.phones.first.number})';
    }

    final options = withPhones
        .map((c) => '${c.displayName} (${c.phones.first.number})')
        .toList();
    return choose('Choose a contact', options);
  }

  Future<String> _openApp(String appName, ChoiceCallback? choose) async {
    final matches = await _appLauncher.searchApps(appName);
    if (matches.isEmpty) {
      return 'Could not find app "$appName". Try being more specific.';
    }
    if (matches.length == 1 || choose == null) {
      return _appLauncher.openApp(appName);
    }

    final exact = matches.where(
      (app) => app.name.toLowerCase() == appName.toLowerCase(),
    );
    if (exact.length == 1) {
      return _appLauncher.openApp(exact.first.name);
    }

    final selected = await choose(
      'Choose an app',
      matches.map((app) => app.name).toList(),
    );
    if (selected == null) return 'Cancelled.';
    return _appLauncher.openApp(selected);
  }

  Future<String> _makeCall(AgentAction action, ChoiceCallback? choose) async {
    final resolved = await _resolvePhone(action, choose);
    if (resolved == null) {
      return 'Could not resolve a phone number.';
    }
    final number = RegExp(r'\(([^)]+)\)\s*$').firstMatch(resolved)?.group(1) ??
        action.params['phone_number'] as String? ??
        resolved;
    return _communication.makeCall(phoneNumber: number);
  }

  Future<String> _sendSms(AgentAction action, ChoiceCallback? choose) async {
    final resolved = await _resolvePhone(action, choose);
    if (resolved == null) {
      return 'Could not resolve a phone number.';
    }
    final number = RegExp(r'\(([^)]+)\)\s*$').firstMatch(resolved)?.group(1) ??
        action.params['phone_number'] as String? ??
        resolved;
    return _communication.sendSms(
      phoneNumber: number,
      message: action.params['message'] as String? ?? '',
    );
  }

  void cancelTask() {
    _currentExecutor?.cancel();
  }
}
