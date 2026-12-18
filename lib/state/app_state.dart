import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';
import '../models/app_models.dart';
import '../services/firebase_sync_service.dart';
import '../services/notification_service.dart';
import '../utils/thai_date_utils.dart';

class AppState extends ChangeNotifier {
  static const String _prefProfile = 'hwlist_local_profile_v1';
  static const String _prefNotif = 'hwlist_notif_prefs_v1';
  static const String _prefCourses = 'hwlist_data_courses_v1';
  static const String _prefActive = 'hwlist_data_active_v1';
  static const String _prefHistory = 'hwlist_data_history_v1';
  static const String _prefGradePlans = 'hwlist_data_grade_plans_v1';
  static const String _prefGeminiKey = 'hwlist_gemini_api_key_v1';

  UserProfile profile = UserProfile();
  NotifPrefs notifPrefs = NotifPrefs();
  String geminiApiKey = '';

  List<Course> courses = [];
  List<TaskItem> activeItems = [];
  List<TaskItem> historyItems = [];
  List<GradePlan> gradePlans = [];
  String? activeGradePlanId;

  int currentTabIndex = 0;
  String selectedSubjectFilter = 'ALL';
  bool isSubjectFilterExpanded = false;

  // Undo snapshot
  List<TaskItem>? _undoActive;
  List<TaskItem>? _undoHistory;
  String? undoMessage;

  late final FirebaseSyncService syncService;

  AppState() {
    syncService = FirebaseSyncService(
      onStateChanged: notifyListeners,
      buildPayload: buildFullBackupPayload,
      applyRemotePayload: (payload) =>
          applyStructuredBackupObject(payload, skipCloudPush: true),
    );
  }

  AppThemeConfig get activeTheme => AppConstants.getThemeById(profile.themeId);
  bool get isDark => profile.darkMode;

  Future<void> init() async {
    await _loadLocalData();
    _syncCoursesIntoGrades(saveAfter: false);
    notifyListeners();
    await NotificationService.requestPermissions(includeExactAlarm: false);
    await _rescheduleNotifications();
    await syncService.init();
  }

  Future<void> _loadLocalData() async {
    final prefs = await SharedPreferences.getInstance();

    final profStr = prefs.getString(_prefProfile);
    if (profStr != null && profStr.isNotEmpty) {
      try {
        profile = UserProfile.fromJson(
            jsonDecode(profStr) as Map<String, dynamic>);
      } catch (_) {}
    }

    final notifStr = prefs.getString(_prefNotif);
    if (notifStr != null && notifStr.isNotEmpty) {
      try {
        notifPrefs =
            NotifPrefs.fromJson(jsonDecode(notifStr) as Map<String, dynamic>);
      } catch (_) {}
    }

    geminiApiKey = prefs.getString(_prefGeminiKey) ?? '';

    courses = _decodeList(prefs.getString(_prefCourses), Course.fromJson);
    activeItems = _decodeList(prefs.getString(_prefActive), TaskItem.fromJson);
    historyItems =
        _decodeList(prefs.getString(_prefHistory), TaskItem.fromJson);
    gradePlans =
        _decodeList(prefs.getString(_prefGradePlans), GradePlan.fromJson);

    if (gradePlans.isNotEmpty) {
      activeGradePlanId = gradePlans.first.id;
    }
  }

  List<T> _decodeList<T>(
      String? raw, T Function(Map<String, dynamic>) fromJson) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        return list
            .whereType<Map>()
            .map((m) => fromJson(Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> _saveLocalData({bool skipCloudPush = false}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefProfile, jsonEncode(profile.toJson()));
    await prefs.setString(_prefNotif, jsonEncode(notifPrefs.toJson()));
    await prefs.setString(
        _prefCourses, jsonEncode(courses.map((e) => e.toJson()).toList()));
    await prefs.setString(
        _prefActive, jsonEncode(activeItems.map((e) => e.toJson()).toList()));
    await prefs.setString(
        _prefHistory, jsonEncode(historyItems.map((e) => e.toJson()).toList()));
    await prefs.setString(
        _prefGradePlans, jsonEncode(gradePlans.map((e) => e.toJson()).toList()));

    if (!skipCloudPush) {
      await syncService.markLocalChanged();
      syncService.queuePush();
    }
    await _rescheduleNotifications();
  }

  Future<void> _rescheduleNotifications() async {
    await NotificationService.rescheduleAll(
      profile: profile,
      prefs: notifPrefs,
      activeItems: activeItems,
    );
  }

  Map<String, dynamic> buildFullBackupPayload() {
    return {
      'app': AppConstants.backupAppId,
      'version': AppConstants.backupVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'profile': profile.toJson(),
      'courses': courses.map((c) => c.toJson()).toList(),
      'active': activeItems.map((t) => t.toJson()).toList(),
      'history': historyItems.map((t) => t.toJson()).toList(),
      'gradePlans': gradePlans.map((g) => g.toJson()).toList(),
      'notifPrefs': notifPrefs.toJson(),
    };
  }

  Future<void> applyStructuredBackupObject(
    Map<String, dynamic> parsed, {
    bool skipCloudPush = false,
  }) async {
    final srcProfile = parsed['profile'] ?? parsed['userRecord'];
    if (srcProfile is Map) {
      final pMap = Map<String, dynamic>.from(srcProfile);
      final themeId = pMap['themeId']?.toString();
      if (themeId != null &&
          AppConstants.appThemes.any((t) => t.id == themeId)) {
        profile.themeId = themeId;
      }
      if (pMap['darkMode'] is bool) profile.darkMode = pMap['darkMode'] as bool;
      if (pMap['englishSubjectOnly'] is bool) {
        profile.englishSubjectOnly = pMap['englishSubjectOnly'] as bool;
      }
      if (pMap['morningTime'] != null &&
          pMap['morningTime'].toString().isNotEmpty) {
        profile.morningTime = pMap['morningTime'].toString();
      }
      if (pMap['nightTime'] != null &&
          pMap['nightTime'].toString().isNotEmpty) {
        profile.nightTime = pMap['nightTime'].toString();
      }
    }

    courses = (parsed['courses'] as List? ?? [])
        .whereType<Map>()
        .map((m) => Course.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    activeItems = (parsed['active'] as List? ?? [])
        .whereType<Map>()
        .map((m) => TaskItem.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    historyItems = (parsed['history'] as List? ?? [])
        .whereType<Map>()
        .map((m) => TaskItem.fromJson(Map<String, dynamic>.from(m)))
        .toList();

    if (parsed['gradePlans'] is List) {
      gradePlans = (parsed['gradePlans'] as List)
          .whereType<Map>()
          .map((m) => GradePlan.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    }

    if (parsed['notifPrefs'] is Map) {
      notifPrefs = NotifPrefs.fromJson(
          Map<String, dynamic>.from(parsed['notifPrefs'] as Map));
    }

    _syncCoursesIntoGrades(saveAfter: false);
    if (selectedSubjectFilter != 'ALL' &&
        !courses.any((c) => c.name == selectedSubjectFilter) &&
        !activeItems.any((t) => t.subject == selectedSubjectFilter)) {
      selectedSubjectFilter = 'ALL';
    }
    await _saveLocalData(skipCloudPush: skipCloudPush);
    notifyListeners();
  }

  // Navigation & Filters
  void setTab(int index) {
    currentTabIndex = index;
    notifyListeners();
  }

  void setSubjectFilter(String subject) {
    selectedSubjectFilter = subject;
    notifyListeners();
  }

  void toggleSubjectFilterExpanded() {
    isSubjectFilterExpanded = !isSubjectFilterExpanded;
    notifyListeners();
  }

  // Course helpers
  List<Course> getUniqueCoursesByName() {
    final seen = <String>{};
    final result = <Course>[];
    for (final c in courses) {
      if (seen.add(c.name)) {
        result.add(c);
      }
    }
    return result;
  }

  Course getCourseByName(String name) {
    return courses.firstWhere(
      (c) => c.name == name,
      orElse: () => Course(
        id: '',
        code: 'TASK',
        name: name,
        dow: 1,
        time: '',
        room: '',
        info: '',
        bg: '#D5F0EC',
        fg: '#0B4F48',
        dot: '#0F766E',
      ),
    );
  }

  // Summary Counts
  int get totalActiveCount => activeItems.length;

  int get urgent7DaysCount => activeItems.where((t) {
        final d = ThaiDateUtils.diffDaysFromToday(t.due);
        return d != null && d >= 0 && d <= 7;
      }).length;

  int get overdueOrSoonCount => activeItems.where((t) {
        final d = ThaiDateUtils.diffDaysFromToday(t.due);
        return d != null && d <= 1;
      }).length;

  int get completedCount => historyItems.length;

  List<TaskItem> get filteredSortedTasks {
    final list = activeItems.where((t) {
      if (selectedSubjectFilter == 'ALL') return true;
      return t.subject == selectedSubjectFilter;
    }).toList();

    list.sort((a, b) {
      final da = ThaiDateUtils.diffDaysFromToday(a.due);
      final db = ThaiDateUtils.diffDaysFromToday(b.due);
      if (da == null && db == null) return a.subject.compareTo(b.subject);
      if (da == null) return 1;
      if (db == null) return -1;
      if (da != db) return da.compareTo(db);
      return a.subject.compareTo(b.subject);
    });
    return list;
  }

  // Task CRUD
  Future<void> addOrUpdateTask({
    String? id,
    required String subject,
    required String due,
    required String task,
    required String category,
  }) async {
    if (id == null || id.isEmpty) {
      activeItems.add(TaskItem(
        id: 't-${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(999)}',
        due: due,
        subject: subject,
        task: task,
        category: category,
        readyToSubmit: false,
      ));
    } else {
      final idx = activeItems.indexWhere((t) => t.id == id);
      if (idx != -1) {
        activeItems[idx] = activeItems[idx].copyWith(
          subject: subject,
          due: due,
          task: task,
          category: category,
        );
      }
    }
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> toggleTaskReady(String id) async {
    final idx = activeItems.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    activeItems[idx].readyToSubmit = !activeItems[idx].readyToSubmit;
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> completeTask(String id) async {
    final idx = activeItems.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    _saveUndoSnapshot('ทำเครื่องหมายส่งงาน "${activeItems[idx].subject}" แล้ว');
    final item = activeItems.removeAt(idx);
    item.completedAt = DateTime.now().toIso8601String();
    historyItems.insert(0, item);
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> deleteTask(String id) async {
    final idx = activeItems.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    _saveUndoSnapshot('ลบงาน "${activeItems[idx].subject}" แล้ว');
    activeItems.removeAt(idx);
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> restoreFromHistory(String id) async {
    final idx = historyItems.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final item = historyItems.removeAt(idx);
    item.completedAt = null;
    activeItems.add(item);
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    historyItems.clear();
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> deleteHistoryItem(String id) async {
    historyItems.removeWhere((h) => h.id == id);
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> clearAllCourses() async {
    courses.clear();
    selectedSubjectFilter = 'ALL';
    await _saveLocalData();
    notifyListeners();
  }

  String getNextClassDateYMD(String subjectName) {
    final slots = courses.where((c) => c.name == subjectName).toList();
    if (slots.isEmpty) return '';
    final today = ThaiDateUtils.getTodayDate();
    final todayDow = today.weekday % 7;
    int? bestDiff;
    for (final s in slots) {
      var diff = (s.dow - todayDow + 7) % 7;
      if (diff == 0) diff = 7;
      if (bestDiff == null || diff < bestDiff) {
        bestDiff = diff;
      }
    }
    if (bestDiff == null) return '';
    return ThaiDateUtils.toYMD(today.add(Duration(days: bestDiff)));
  }

  void _saveUndoSnapshot(String msg) {
    _undoActive = activeItems.map((e) => e.copyWith()).toList();
    _undoHistory = historyItems.map((e) => e.copyWith()).toList();
    undoMessage = msg;
  }

  Future<void> undoLastTaskAction() async {
    if (_undoActive == null || _undoHistory == null) return;
    activeItems = _undoActive!;
    historyItems = _undoHistory!;
    _undoActive = null;
    _undoHistory = null;
    undoMessage = null;
    await _saveLocalData();
    notifyListeners();
  }

  void clearUndo() {
    _undoActive = null;
    _undoHistory = null;
    undoMessage = null;
    notifyListeners();
  }

  Future<void> addMultipleTasks(List<TaskItem> items) async {
    activeItems.addAll(items);
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> replaceActiveTasksFromTxt(List<TaskItem> items) async {
    activeItems = items;
    await _saveLocalData();
    notifyListeners();
  }

  // Course CRUD
  Future<void> addOrUpdateCourse({
    String? id,
    required String code,
    required String name,
    required int dow,
    required String time,
    required String room,
    required String info,
    required int colorIndex,
  }) async {
    final preset =
        AppConstants.pastelThemes[colorIndex % AppConstants.pastelThemes.length];
    final cleanTime = time
        .trim()
        .replaceAll('.', ':')
        .replaceAll(RegExp(r'\s*[-–—]\s*'), '–');
    if (id == null || id.isEmpty) {
      courses.add(Course(
        id: 'c-${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(999)}',
        code: code.trim().isEmpty ? 'COURSE' : code.trim(),
        name: name.trim(),
        dow: dow,
        time: cleanTime,
        room: room.trim().isEmpty ? 'ห้อง N/A' : room.trim(),
        info: info.trim(),
        bg: preset.bgHex,
        fg: preset.fgHex,
        dot: preset.dotHex,
      ));
    } else {
      final idx = courses.indexWhere((c) => c.id == id);
      if (idx != -1) {
        courses[idx] = Course(
          id: id,
          code: code.trim().isEmpty ? 'COURSE' : code.trim(),
          name: name.trim(),
          dow: dow,
          time: cleanTime,
          room: room.trim().isEmpty ? 'ห้อง N/A' : room.trim(),
          info: info.trim(),
          bg: preset.bgHex,
          fg: preset.fgHex,
          dot: preset.dotHex,
        );
      }
    }
    _syncCoursesIntoGrades(saveAfter: false);
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> updateCourseInfo(String id, String info) async {
    final idx = courses.indexWhere((c) => c.id == id);
    if (idx == -1) return;
    courses[idx].info = info.trim();
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> deleteCourse(String id) async {
    courses.removeWhere((c) => c.id == id);
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> importCoursesFromSlots(
    List<Course> newCourses, {
    required bool replaceAll,
  }) async {
    if (replaceAll) {
      courses = newCourses;
    } else {
      courses.addAll(newCourses);
    }
    _syncCoursesIntoGrades(saveAfter: false);
    await _saveLocalData();
    notifyListeners();
  }

  // Grades Engine
  int _syncCoursesIntoGrades({bool saveAfter = true}) {
    final unique = getUniqueCoursesByName();
    int added = 0;
    final now = DateTime.now().millisecondsSinceEpoch;

    for (var i = 0; i < unique.length; i++) {
      final c = unique[i];
      final key = '${c.code}::${c.name}';
      final existingIdx = gradePlans.indexWhere((p) =>
          p.sourceKey == key ||
          (!p.isCustom && p.name == c.name && p.code == c.code));
      if (existingIdx == -1) {
        final fallback =
            AppConstants.pastelThemes[i % AppConstants.pastelThemes.length];
        gradePlans.add(GradePlan(
          id: 'gp-$now-$i',
          sourceKey: key,
          code: c.code.isEmpty ? 'COURSE' : c.code,
          name: c.name,
          credits: 3,
          includeInGpa: true,
          isCustom: false,
          bg: c.bg.isNotEmpty ? c.bg : fallback.bgHex,
          fg: c.fg.isNotEmpty ? c.fg : fallback.fgHex,
          dot: c.dot.isNotEmpty ? c.dot : fallback.dotHex,
          scale: AppConstants.defaultGradeScale(),
          components: _defaultComponents(now + i),
        ));
        added++;
      } else {
        gradePlans[existingIdx].code =
            c.code.isNotEmpty ? c.code : gradePlans[existingIdx].code;
        gradePlans[existingIdx].bg = c.bg;
        gradePlans[existingIdx].fg = c.fg;
        gradePlans[existingIdx].dot = c.dot;
      }
    }

    if (gradePlans.isNotEmpty &&
        (activeGradePlanId == null ||
            !gradePlans.any((p) => p.id == activeGradePlanId))) {
      activeGradePlanId = gradePlans.first.id;
    }

    if (added > 0 && saveAfter) {
      _saveLocalData();
    }
    return added;
  }

  List<GradeComponent> _defaultComponents(int seed) => [
        GradeComponent(
          id: 'gc-$seed-1',
          name: 'คะแนนเก็บ / การบ้าน / แล็บ',
          max: 40,
          score: 0,
          isActual: true,
        ),
        GradeComponent(
          id: 'gc-$seed-2',
          name: 'สอบกลางภาค (Midterm)',
          max: 30,
          score: 0,
          isActual: true,
        ),
        GradeComponent(
          id: 'gc-$seed-3',
          name: 'สอบปลายภาค (Final)',
          max: 30,
          score: 0,
          isActual: false,
        ),
      ];

  Future<int> syncCoursesIntoGradesManual() async {
    final added = _syncCoursesIntoGrades(saveAfter: false);
    if (added > 0) {
      await _saveLocalData();
    }
    notifyListeners();
    return added;
  }

  void selectGradePlan(String id) {
    activeGradePlanId = id;
    notifyListeners();
  }

  GradePlan? get activeGradePlan {
    if (gradePlans.isEmpty) return null;
    return gradePlans.firstWhere(
      (p) => p.id == activeGradePlanId,
      orElse: () => gradePlans.first,
    );
  }

  GradeEvaluation evaluatePlanGrade(GradePlan plan) {
    double totalWeight = 0;
    double actualEarned = 0;
    double actualMax = 0;
    double predictedEarned = 0;
    double remainingMax = 0;

    for (final item in plan.components) {
      final maxVal = max(0.0, item.max);
      final clampedScore = item.score.clamp(0.0, maxVal);
      totalWeight += maxVal;
      if (item.isActual) {
        actualEarned += clampedScore;
        actualMax += maxVal;
      } else {
        predictedEarned += clampedScore;
        remainingMax += maxVal;
      }
    }

    double round2(double v) => (v * 100).roundToDouble() / 100;
    final projectedTotal = round2(actualEarned + predictedEarned);
    actualEarned = round2(actualEarned);
    actualMax = round2(actualMax);
    remainingMax = round2(remainingMax);
    totalWeight = round2(totalWeight);

    String letter = 'F';
    double point = 0.0;
    Color badgeBg = const Color(0xFFE11D48);

    for (final lvl in AppConstants.gradeLevels) {
      final threshold = plan.scale[lvl.key] ?? lvl.defaultMin;
      if (projectedTotal >= threshold) {
        letter = lvl.label;
        point = lvl.point;
        badgeBg = lvl.badgeBg;
        break;
      }
    }

    return GradeEvaluation(
      projectedTotal: projectedTotal,
      actualEarned: actualEarned,
      actualMax: actualMax,
      remainingMax: remainingMax,
      totalWeight: totalWeight,
      letter: letter,
      point: point,
      badgeBg: badgeBg,
    );
  }

  double get overallGpa {
    double totalPoints = 0;
    double totalCredits = 0;
    for (final p in gradePlans) {
      if (!p.includeInGpa || p.credits <= 0) continue;
      final ev = evaluatePlanGrade(p);
      totalPoints += ev.point * p.credits;
      totalCredits += p.credits;
    }
    if (totalCredits <= 0) return 0.0;
    return ((totalPoints / totalCredits) * 100).roundToDouble() / 100;
  }

  double get totalGpaCredits => gradePlans
      .where((p) => p.includeInGpa && p.credits > 0)
      .fold(0.0, (sum, p) => sum + p.credits);

  Future<void> addCustomGradePlan(String code, String name, double credits) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final preset = AppConstants
        .pastelThemes[gradePlans.length % AppConstants.pastelThemes.length];
    final plan = GradePlan(
      id: 'gp-custom-$now',
      sourceKey: '',
      code: code.trim().isEmpty ? 'COURSE' : code.trim(),
      name: name.trim(),
      credits: credits,
      includeInGpa: true,
      isCustom: true,
      bg: preset.bgHex,
      fg: preset.fgHex,
      dot: preset.dotHex,
      scale: AppConstants.defaultGradeScale(),
      components: _defaultComponents(now),
    );
    gradePlans.add(plan);
    activeGradePlanId = plan.id;
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> deleteActiveGradePlan() async {
    if (activeGradePlanId == null) return;
    gradePlans.removeWhere((p) => p.id == activeGradePlanId);
    activeGradePlanId = gradePlans.isNotEmpty ? gradePlans.first.id : null;
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> updateActiveGradePlan() async {
    await _saveLocalData();
    notifyListeners();
  }

  // Profile & Settings
  Future<void> setDarkMode(bool value) async {
    profile.darkMode = value;
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> setTheme(String themeId) async {
    profile.themeId = themeId;
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> setEnglishSubjectOnly(bool value) async {
    profile.englishSubjectOnly = value;
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> setNotificationTimes(String morning, String night) async {
    profile.morningTime = morning;
    profile.nightTime = night;
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> setNotifPrefs({bool? autoPopup, bool? sound}) async {
    if (autoPopup != null) {
      notifPrefs.autoPopup = autoPopup;
      if (autoPopup) {
        await NotificationService.requestPermissions(includeExactAlarm: true);
      }
    }
    if (sound != null) notifPrefs.sound = sound;
    await _saveLocalData();
    notifyListeners();
  }

  Future<void> setGeminiApiKey(String key) async {
    geminiApiKey = key.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefGeminiKey, geminiApiKey);
    notifyListeners();
  }
}
