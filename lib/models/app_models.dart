import 'package:flutter/material.dart';

class AppThemeConfig {
  final String id;
  final String name;
  final Color primary;
  final Color secondary;
  final Color soft;
  final Color text;
  final Color subtext;

  const AppThemeConfig({
    required this.id,
    required this.name,
    required this.primary,
    required this.secondary,
    required this.soft,
    required this.text,
    required this.subtext,
  });
}

class SubjectColorPreset {
  final String label;
  final String bgHex;
  final String fgHex;
  final String dotHex;

  const SubjectColorPreset({
    required this.label,
    required this.bgHex,
    required this.fgHex,
    required this.dotHex,
  });
}

class TaskCategory {
  final String id;
  final String label;
  final String icon;
  final Color lightBg;
  final Color lightText;
  final Color lightBorder;
  final Color darkBg;
  final Color darkText;
  final Color darkBorder;

  const TaskCategory({
    required this.id,
    required this.label,
    required this.icon,
    required this.lightBg,
    required this.lightText,
    required this.lightBorder,
    required this.darkBg,
    required this.darkText,
    required this.darkBorder,
  });
}

class GradeLevel {
  final String key;
  final String label;
  final double point;
  final double defaultMin;
  final Color badgeBg;
  final Color lightText;
  final Color darkText;

  const GradeLevel({
    required this.key,
    required this.label,
    required this.point,
    required this.defaultMin,
    required this.badgeBg,
    required this.lightText,
    required this.darkText,
  });
}

class UserProfile {
  String themeId;
  bool darkMode;
  bool englishSubjectOnly;
  String morningTime;
  String nightTime;

  UserProfile({
    this.themeId = 'pastel-blue',
    this.darkMode = false,
    this.englishSubjectOnly = false,
    this.morningTime = '08:00',
    this.nightTime = '21:00',
  });

  factory UserProfile.fromJson(Map<String, dynamic>? json) {
    if (json == null) return UserProfile();
    return UserProfile(
      themeId: (json['themeId'] as String?) ?? 'pastel-blue',
      darkMode: json['darkMode'] == true,
      englishSubjectOnly: json['englishSubjectOnly'] == true,
      morningTime: (json['morningTime'] as String?)?.isNotEmpty == true
          ? json['morningTime'] as String
          : '08:00',
      nightTime: (json['nightTime'] as String?)?.isNotEmpty == true
          ? json['nightTime'] as String
          : '21:00',
    );
  }

  Map<String, dynamic> toJson() => {
        'themeId': themeId,
        'darkMode': darkMode,
        'englishSubjectOnly': englishSubjectOnly,
        'morningTime': morningTime,
        'nightTime': nightTime,
      };

  UserProfile copyWith({
    String? themeId,
    bool? darkMode,
    bool? englishSubjectOnly,
    String? morningTime,
    String? nightTime,
  }) {
    return UserProfile(
      themeId: themeId ?? this.themeId,
      darkMode: darkMode ?? this.darkMode,
      englishSubjectOnly: englishSubjectOnly ?? this.englishSubjectOnly,
      morningTime: morningTime ?? this.morningTime,
      nightTime: nightTime ?? this.nightTime,
    );
  }
}

class NotifPrefs {
  bool autoPopup;
  bool sound;

  NotifPrefs({
    this.autoPopup = true,
    this.sound = true,
  });

  factory NotifPrefs.fromJson(Map<String, dynamic>? json) {
    if (json == null) return NotifPrefs();
    return NotifPrefs(
      autoPopup: json['autoPopup'] != false,
      sound: json['sound'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'autoPopup': autoPopup,
        'sound': sound,
      };
}

class Course {
  String id;
  String code;
  String name;
  int dow; // 0 = Sunday .. 6 = Saturday
  String time;
  String room;
  String info;
  String bg;
  String fg;
  String dot;

  Course({
    required this.id,
    required this.code,
    required this.name,
    required this.dow,
    required this.time,
    required this.room,
    this.info = '',
    required this.bg,
    required this.fg,
    required this.dot,
  });

  factory Course.fromJson(Map<String, dynamic> json) {
    return Course(
      id: (json['id'] ?? '').toString(),
      code: (json['code'] ?? 'COURSE').toString(),
      name: (json['name'] ?? '').toString(),
      dow: _parseInt(json['dow'], 1),
      time: (json['time'] ?? '09:00–12:00').toString(),
      room: (json['room'] ?? 'ห้อง N/A').toString(),
      info: (json['info'] ?? '').toString(),
      bg: (json['bg'] ?? '#D5F0EC').toString(),
      fg: (json['fg'] ?? '#0B4F48').toString(),
      dot: (json['dot'] ?? '#0F766E').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'dow': dow,
        'time': time,
        'room': room,
        'info': info,
        'bg': bg,
        'fg': fg,
        'dot': dot,
      };
}

class TaskItem {
  String id;
  String due; // YYYY-MM-DD or ''
  String subject;
  String task;
  String category;
  bool readyToSubmit;
  String? completedAt;

  TaskItem({
    required this.id,
    required this.due,
    required this.subject,
    required this.task,
    this.category = 'homework',
    this.readyToSubmit = false,
    this.completedAt,
  });

  factory TaskItem.fromJson(Map<String, dynamic> json) {
    return TaskItem(
      id: (json['id'] ?? '').toString(),
      due: (json['due'] ?? '').toString(),
      subject: (json['subject'] ?? '').toString(),
      task: (json['task'] ?? '').toString(),
      category: (json['category'] ?? 'homework').toString(),
      readyToSubmit: json['readyToSubmit'] == true,
      completedAt: json['completedAt']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'id': id,
      'due': due,
      'subject': subject,
      'task': task,
      'category': category,
      'readyToSubmit': readyToSubmit,
    };
    if (completedAt != null && completedAt!.isNotEmpty) {
      map['completedAt'] = completedAt;
    }
    return map;
  }

  TaskItem copyWith({
    String? id,
    String? due,
    String? subject,
    String? task,
    String? category,
    bool? readyToSubmit,
    String? completedAt,
  }) {
    return TaskItem(
      id: id ?? this.id,
      due: due ?? this.due,
      subject: subject ?? this.subject,
      task: task ?? this.task,
      category: category ?? this.category,
      readyToSubmit: readyToSubmit ?? this.readyToSubmit,
      completedAt: completedAt ?? this.completedAt,
    );
  }
}

class GradeComponent {
  String id;
  String name;
  double max;
  double score;
  bool isActual;

  GradeComponent({
    required this.id,
    required this.name,
    required this.max,
    required this.score,
    this.isActual = true,
  });

  factory GradeComponent.fromJson(Map<String, dynamic> json) {
    return GradeComponent(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      max: _parseDouble(json['max'], 0),
      score: _parseDouble(json['score'], 0),
      isActual: json['isActual'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'max': max,
        'score': score,
        'isActual': isActual,
      };
}

class GradePlan {
  String id;
  String sourceKey;
  String code;
  String name;
  double credits;
  bool includeInGpa;
  bool isCustom;
  String bg;
  String fg;
  String dot;
  Map<String, double> scale;
  List<GradeComponent> components;

  GradePlan({
    required this.id,
    required this.sourceKey,
    required this.code,
    required this.name,
    this.credits = 3,
    this.includeInGpa = true,
    this.isCustom = false,
    required this.bg,
    required this.fg,
    required this.dot,
    required this.scale,
    required this.components,
  });

  factory GradePlan.fromJson(Map<String, dynamic> json) {
    final rawScale = json['scale'];
    final scaleMap = <String, double>{
      'A': 80,
      'Bp': 75,
      'B': 70,
      'Cp': 65,
      'C': 60,
      'Dp': 55,
      'D': 50,
    };
    if (rawScale is Map) {
      rawScale.forEach((k, v) {
        scaleMap[k.toString()] = _parseDouble(v, scaleMap[k.toString()] ?? 50);
      });
    }

    final rawComps = json['components'];
    final comps = <GradeComponent>[];
    if (rawComps is List) {
      for (final item in rawComps) {
        if (item is Map) {
          comps.add(GradeComponent.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    return GradePlan(
      id: (json['id'] ?? '').toString(),
      sourceKey: (json['sourceKey'] ?? '').toString(),
      code: (json['code'] ?? 'COURSE').toString(),
      name: (json['name'] ?? '').toString(),
      credits: _parseDouble(json['credits'], 3),
      includeInGpa: json['includeInGpa'] != false,
      isCustom: json['isCustom'] == true,
      bg: (json['bg'] ?? '#D5F0EC').toString(),
      fg: (json['fg'] ?? '#0B4F48').toString(),
      dot: (json['dot'] ?? '#0F766E').toString(),
      scale: scaleMap,
      components: comps,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sourceKey': sourceKey,
        'code': code,
        'name': name,
        'credits': credits,
        'includeInGpa': includeInGpa,
        'isCustom': isCustom,
        'bg': bg,
        'fg': fg,
        'dot': dot,
        'scale': scale,
        'components': components.map((c) => c.toJson()).toList(),
      };
}

class GradeEvaluation {
  final double projectedTotal;
  final double actualEarned;
  final double actualMax;
  final double remainingMax;
  final double totalWeight;
  final String letter;
  final double point;
  final Color badgeBg;

  const GradeEvaluation({
    required this.projectedTotal,
    required this.actualEarned,
    required this.actualMax,
    required this.remainingMax,
    required this.totalWeight,
    required this.letter,
    required this.point,
    required this.badgeBg,
  });
}

class AiExtractedTask {
  String subject;
  String due;
  String category;
  String task;

  AiExtractedTask({
    required this.subject,
    required this.due,
    required this.category,
    required this.task,
  });
}

class AiExtractedCourseSlot {
  String code;
  String name;
  int dow;
  String time;
  String room;
  String info;

  AiExtractedCourseSlot({
    required this.code,
    required this.name,
    required this.dow,
    required this.time,
    required this.room,
    this.info = '',
  });
}

class PresenceCounts {
  final int total;
  final int pc;
  final int mobile;
  final int tablet;

  const PresenceCounts({
    this.total = 1,
    this.pc = 0,
    this.mobile = 1,
    this.tablet = 0,
  });
}

int _parseInt(dynamic val, int fallback) {
  if (val is int) return val;
  if (val is num) return val.toInt();
  return int.tryParse(val?.toString() ?? '') ?? fallback;
}

double _parseDouble(dynamic val, double fallback) {
  if (val is double) return val;
  if (val is num) return val.toDouble();
  return double.tryParse(val?.toString() ?? '') ?? fallback;
}
