import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/app_models.dart';
import '../utils/thai_date_utils.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const String _channelId = 'hw_daily_reminders';
  static const String _channelName = 'แจ้งเตือนการบ้านรายวัน';
  static const String _channelDesc =
      'แจ้งเตือนรายการการบ้านและกำหนดส่งช่วงเช้า ค่ำ และเที่ยงคืน';

  static const int _morningBaseId = 1000;
  static const int _nightBaseId = 2000;
  static const int _midnightBaseId = 3000;
  static const int _testId = 9999;
  static const int _horizonDays = 7;

  static Future<void> init() async {
    if (_initialized) return;

    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Bangkok'));

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(initSettings);

    final androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDesc,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        ),
      );
    }

    _initialized = true;
  }

  static Future<bool> requestPermissions({bool includeExactAlarm = false}) async {
    await init();
    final androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return false;

    final granted = await androidPlugin.requestNotificationsPermission();
    if (includeExactAlarm) {
      await androidPlugin.requestExactAlarmsPermission();
    }
    return granted ?? true;
  }

  static Future<void> rescheduleAll({
    required UserProfile profile,
    required NotifPrefs prefs,
    required List<TaskItem> activeItems,
  }) async {
    await init();
    for (var i = 0; i < _horizonDays; i++) {
      await _plugin.cancel(_morningBaseId + i);
      await _plugin.cancel(_nightBaseId + i);
      await _plugin.cancel(_midnightBaseId + i);
    }

    if (!prefs.autoPopup) return;

    final morningParts = _parseHHMM(profile.morningTime, 8, 0);
    final nightParts = _parseHHMM(profile.nightTime, 21, 0);
    final now = tz.TZDateTime.now(tz.local);

    for (var i = 0; i < _horizonDays; i++) {
      final targetDay = DateTime(now.year, now.month, now.day).add(Duration(days: i));
      final summary = _buildSummaryForDate(activeItems, targetDay);

      await _scheduleOneShot(
        id: _morningBaseId + i,
        date: targetDay,
        hour: morningParts.$1,
        minute: morningParts.$2,
        now: now,
        title: '🌅 สรุปการบ้านช่วงเช้า (${profile.morningTime})',
        body: summary,
        playSound: prefs.sound,
      );

      await _scheduleOneShot(
        id: _nightBaseId + i,
        date: targetDay,
        hour: nightParts.$1,
        minute: nightParts.$2,
        now: now,
        title: '🌙 เช็กการบ้านก่อนนอน (${profile.nightTime})',
        body: summary,
        playSound: prefs.sound,
      );

      await _scheduleOneShot(
        id: _midnightBaseId + i,
        date: targetDay,
        hour: 0,
        minute: 1,
        now: now,
        title: '🕛 อัปเดตกำหนดส่งวันใหม่ (Homework List)',
        body: summary,
        playSound: prefs.sound,
      );
    }
  }

  static Future<void> showTestNotification({
    required List<TaskItem> activeItems,
    required bool playSound,
  }) async {
    await init();
    await requestPermissions(includeExactAlarm: true);
    final summary = _buildSummaryForDate(activeItems, ThaiDateUtils.getTodayDate());
    await _plugin.show(
      _testId,
      '🔔 ทดสอบแจ้งเตือน Homework List',
      summary,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          playSound: playSound,
          enableVibration: true,
          styleInformation: BigTextStyleInformation(summary),
        ),
      ),
    );
  }

  static Future<void> _scheduleOneShot({
    required int id,
    required DateTime date,
    required int hour,
    required int minute,
    required tz.TZDateTime now,
    required String title,
    required String body,
    required bool playSound,
  }) async {
    final scheduled = tz.TZDateTime(
      tz.local,
      date.year,
      date.month,
      date.day,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) return;

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        playSound: playSound,
        enableVibration: true,
        styleInformation: BigTextStyleInformation(body),
      ),
    );

    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduled,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduled,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  static (int, int) _parseHHMM(String hhmm, int defH, int defM) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return (defH, defM);
    final h = int.tryParse(parts[0]) ?? defH;
    final m = int.tryParse(parts[1]) ?? defM;
    return (h.clamp(0, 23), m.clamp(0, 59));
  }

  static String _buildSummaryForDate(
      List<TaskItem> activeItems, DateTime refDate) {
    if (activeItems.isEmpty) {
      return 'ตอนนี้ไม่มีงานค้างเลย เยี่ยมมาก! 🎉';
    }
    int overdue = 0;
    int today = 0;
    int tomorrow = 0;
    int urgent = 0;

    final refDay = DateTime(refDate.year, refDate.month, refDate.day);
    for (final item in activeItems) {
      final dt = ThaiDateUtils.parseYMD(item.due);
      if (dt == null) continue;
      final d = dt.difference(refDay).inDays;
      if (d < 0) overdue++;
      if (d == 0) today++;
      if (d == 1) tomorrow++;
      if (d >= 0 && d <= 7) urgent++;
    }

    final parts = <String>[];
    if (overdue > 0) parts.add('เลยกำหนด $overdue งาน');
    if (today > 0) parts.add('ส่งวันนี้ $today งาน');
    if (tomorrow > 0) parts.add('พรุ่งนี้ $tomorrow งาน');
    if (parts.isEmpty) {
      parts.add('งานด่วนใน 7 วัน $urgent งาน');
    }
    return 'งานค้างทั้งหมด ${activeItems.length} รายการ (${parts.join(', ')})';
  }
}
