import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../config/app_config.dart';
import '../data/database.dart';
import '../data/task_extensions.dart';
import '../ui/format.dart';

/// Alertes des tâches : tout est reprogrammé à chaque changement.
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  var _ready = false;
  Future<void> _queue = Future.value();

  /// Alertes programmées au plus (Android en limite le nombre).
  static const _maxScheduled = 60;

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> init() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@drawable/ic_notification'),
          windows: WindowsInitializationSettings(
            appName: AppConfig.appName,
            appUserModelId: AppConfig.windowsAppUserModelId,
            guid: AppConfig.windowsGuid,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Notifications indisponibles : $e');
    }
  }

  Future<bool> notificationsAllowed() async =>
      await _androidPlugin?.areNotificationsEnabled() ?? true;

  Future<bool> exactAlarmsAllowed() async =>
      await _androidPlugin?.canScheduleExactNotifications() ?? true;

  Future<void> requestNotifications() async =>
      _androidPlugin?.requestNotificationsPermission();

  Future<void> requestExactAlarms() async =>
      _androidPlugin?.requestExactAlarmsPermission();

  Future<void> reschedule(List<Task> tasks, int allDayMinute) => _queue = _queue
      .then((_) => _reschedule(tasks, allDayMinute))
      .catchError((Object e) => debugPrint('Programmation des alertes : $e'));

  Future<void> _reschedule(List<Task> tasks, int allDayMinute) async {
    if (!_ready) return;
    // Android : les notifications déjà affichées restent.
    if (_android) {
      await _plugin.cancelAllPendingNotifications();
    } else {
      await _plugin.cancelAll();
    }
    final now = DateTime.now();
    final upcoming = [
      for (final t in tasks)
        if (!t.deleted)
          if (t.alertAt(allDayMinute) case final at? when at.isAfter(now))
            (task: t, at: at),
    ]..sort((a, b) => a.at.compareTo(b.at));
    final exact = _android && await exactAlarmsAllowed();
    var id = 1;
    for (final (:task, :at) in upcoming.take(_maxScheduled)) {
      await _plugin.zonedSchedule(
        id: id++,
        title: task.displayTitle,
        body: task.notes.isEmpty ? formatTaskDue(task) : task.notes,
        // Instant unique : sa représentation UTC le désigne sans ambiguïté.
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'tasks',
            'Taskable',
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.reminder,
          ),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: task.id,
      );
    }
  }
}
