import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Abstraction for OGTT 2-hour local reminder scheduling.
abstract class OgttNotificationService {
  Future<bool> requestPermissions();
  Future<void> scheduleTwoHourReminder({
    required String testId,
    required DateTime dueAt,
    required String title,
    required String body,
  });
  Future<void> cancelReminder(String testId);
  Future<void> scheduleCheckupReminder({
    required DateTime dueAt,
    required String title,
    required String body,
  });
  Future<void> cancelCheckupReminder();
}

class FlutterLocalOgttNotificationService implements OgttNotificationService {
  FlutterLocalOgttNotificationService([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    try {
      tzdata.initializeTimeZones();
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings();
      await _plugin.initialize(
        const InitializationSettings(
          android: androidInit,
          iOS: darwinInit,
          macOS: darwinInit,
        ),
      );
      _initialized = true;
    } catch (_) {
      // Gracefully no-op on unsupported/headless runtimes.
    }
  }

  int _notificationId(String testId) => testId.hashCode & 0x7fffffff;

  @override
  Future<bool> requestPermissions() async {
    await _ensureInitialized();
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final notifGranted = await android?.requestNotificationsPermission() ?? true;
      await android?.requestExactAlarmsPermission();

      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      final iosGranted = await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? true;
      return notifGranted && iosGranted;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> scheduleTwoHourReminder({
    required String testId,
    required DateTime dueAt,
    required String title,
    required String body,
  }) async {
    await _ensureInitialized();
    try {
      final scheduled = tz.TZDateTime.from(dueAt.toUtc(), tz.UTC);
      await _plugin.zonedSchedule(
        _notificationId(testId),
        title,
        body,
        scheduled,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'dreama_ogtt_timer',
            'OGTT 2-hour reminders',
            channelDescription: 'Reminds you when your 2-hour OGTT blood sugar reading is due.',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {
      // On-screen due time + server push backup remain active even if local notifications fail.
    }
  }

  static const _checkupNotificationId = 900001;

  @override
  Future<void> cancelReminder(String testId) async {
    try {
      await _plugin.cancel(_notificationId(testId));
    } catch (_) {}
  }

  @override
  Future<void> scheduleCheckupReminder({
    required DateTime dueAt,
    required String title,
    required String body,
  }) async {
    await _ensureInitialized();
    final now = DateTime.now();
    final target = dueAt.isAfter(now) ? dueAt : now.add(const Duration(minutes: 1));
    final scheduled = tz.TZDateTime.from(target.toUtc(), tz.UTC);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'dreama_checkup_reminders',
        'Checkup schedule reminders',
        channelDescription: 'Reminds you when your scheduled Dreama diabetes risk or blood sugar checkup is due.',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    try {
      await _plugin.zonedSchedule(
        _checkupNotificationId,
        title,
        body,
        scheduled,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {
      // Fallback to inexact scheduling if exact alarm permission was declined
      try {
        await _plugin.zonedSchedule(
          _checkupNotificationId,
          title,
          body,
          scheduled,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
      } catch (_) {}
    }
  }

  @override
  Future<void> cancelCheckupReminder() async {
    try {
      await _plugin.cancel(_checkupNotificationId);
    } catch (_) {}
  }
}

/// Deterministic in-memory scheduler for widget and integration tests.
class InMemoryOgttNotificationService implements OgttNotificationService {
  bool permissionsRequested = false;
  bool grantPermissions = true;
  final Map<String, DateTime> scheduledReminders = {};
  final List<String> cancelledIds = [];
  DateTime? scheduledCheckupAt;
  String? scheduledCheckupTitle;
  bool checkupCancelled = false;

  @override
  Future<bool> requestPermissions() async {
    permissionsRequested = true;
    return grantPermissions;
  }

  @override
  Future<void> scheduleTwoHourReminder({
    required String testId,
    required DateTime dueAt,
    required String title,
    required String body,
  }) async {
    scheduledReminders[testId] = dueAt;
  }

  @override
  Future<void> cancelReminder(String testId) async {
    scheduledReminders.remove(testId);
    cancelledIds.add(testId);
  }

  @override
  Future<void> scheduleCheckupReminder({
    required DateTime dueAt,
    required String title,
    required String body,
  }) async {
    scheduledCheckupAt = dueAt;
    scheduledCheckupTitle = title;
    checkupCancelled = false;
  }

  @override
  Future<void> cancelCheckupReminder() async {
    scheduledCheckupAt = null;
    checkupCancelled = true;
  }
}
