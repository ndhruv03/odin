import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool? _notificationsAllowed;
  int _nextNotificationId = 1000;

  Future<void> init() async {
    if (_initialized) return;

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings =
        InitializationSettings(android: initializationSettingsAndroid);

    await _notificationsPlugin.initialize(initializationSettings);
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    if (!_initialized) await init();
    if (_notificationsAllowed != null) return _notificationsAllowed!;

    final android = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await android?.requestNotificationsPermission();
    _notificationsAllowed = granted ?? true;
    return _notificationsAllowed!;
  }

  static const int ongoingTaskNotificationId = 42;

  Future<void> showOngoingTaskNotification(String body) async {
    if (!_initialized) await init();
    if (!await requestPermission()) return;

    const androidPlatformChannelSpecifics = AndroidNotificationDetails(
      'task_progress_channel',
      'Task Progress',
      channelDescription: 'Shown while Odin is controlling the phone',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      autoCancel: false,
      category: AndroidNotificationCategory.progress,
    );

    await _notificationsPlugin.show(
      ongoingTaskNotificationId,
      'Odin is working',
      body,
      const NotificationDetails(android: androidPlatformChannelSpecifics),
    );
  }

  Future<void> cancelOngoingTaskNotification() async {
    if (!_initialized) await init();
    await _notificationsPlugin.cancel(ongoingTaskNotificationId);
  }

  Future<void> showTaskCompleteNotification(String title, String body) async {
    if (!_initialized) await init();
    if (!await requestPermission()) return;

    final AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
          'task_completion_channel',
          'Task Completions',
          channelDescription: 'Notifications for when a task completes',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          category: AndroidNotificationCategory.status,
          styleInformation: BigTextStyleInformation(body),
        );

    final NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
    );

    await _notificationsPlugin.show(
      _nextNotificationId++,
      title,
      body,
      platformChannelSpecifics,
    );
  }
}
