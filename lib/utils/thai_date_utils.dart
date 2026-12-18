import 'package:flutter/material.dart';
import '../constants/app_constants.dart';

class HourRange {
  final int startH;
  final int endH;
  final int startMinutes;
  final int endMinutes;
  final String startHHMMSS;
  final String endHHMMSS;

  const HourRange({
    required this.startH,
    required this.endH,
    required this.startMinutes,
    required this.endMinutes,
    required this.startHHMMSS,
    required this.endHHMMSS,
  });
}

class ThaiDateUtils {
  static DateTime getTodayDate() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static String toYMD(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static String toDMY(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final m = d.month.toString().padLeft(2, '0');
    final y = d.year.toString().padLeft(4, '0');
    return '$day/$m/$y';
  }

  static DateTime? parseYMD(String? ymd) {
    if (ymd == null || ymd.trim().isEmpty) return null;
    final parts = ymd.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  static int? diffDaysFromToday(String? ymd) {
    final dt = parseYMD(ymd);
    if (dt == null) return null;
    final today = getTodayDate();
    return dt.difference(today).inDays;
  }

  static String formatThaiHeaderDate(DateTime d) {
    final dow = AppConstants.thaiDow[d.weekday % 7];
    final mon = AppConstants.thaiMonths[d.month - 1];
    final thaiYear = d.year + 543;
    return 'วัน$dowที่ ${d.day} $mon $thaiYear';
  }

  static String formatThaiShortDate(String ymd) {
    final dt = parseYMD(ymd);
    if (dt == null) return 'ไม่กำหนดวัน';
    final mon = AppConstants.thaiMonths[dt.month - 1];
    final thaiYear = (dt.year + 543) % 100;
    return '${dt.day} $mon $thaiYear';
  }

  static HourRange? parseHourRange(String? timeStr) {
    if (timeStr == null || timeStr.trim().isEmpty) return null;
    final clean = timeStr.trim().replaceAll('.', ':');
    final regex = RegExp(r'(\d{1,2})(?::(\d{2}))?\s*[-–—]\s*(\d{1,2})(?::(\d{2}))?');
    final match = regex.firstMatch(clean);
    if (match == null) return null;
    final sh = int.tryParse(match.group(1) ?? '') ?? 8;
    final sm = int.tryParse(match.group(2) ?? '0') ?? 0;
    final eh = int.tryParse(match.group(3) ?? '') ?? (sh + 1);
    final em = int.tryParse(match.group(4) ?? '0') ?? 0;
    final startMin = sh * 60 + sm;
    final endMin = eh * 60 + em;
    if (endMin <= startMin) return null;
    return HourRange(
      startH: sh,
      endH: eh,
      startMinutes: startMin,
      endMinutes: endMin,
      startHHMMSS:
          '${sh.toString().padLeft(2, '0')}${sm.toString().padLeft(2, '0')}00',
      endHHMMSS:
          '${eh.toString().padLeft(2, '0')}${em.toString().padLeft(2, '0')}00',
    );
  }

  static String formatEnglishSubjectName(String name, bool englishOnly) {
    if (!englishOnly) return name;
    final stripped = name
        .replaceAll(RegExp(r'\s*\([^)]*[\u0E00-\u0E7F][^)]*\)'), '')
        .replaceAll(RegExp(r'[\u0E00-\u0E7F]+'), '')
        .replaceAll(RegExp(r'\(\s*\)'), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
    return RegExp(r'[A-Za-z]{2,}').hasMatch(stripped) ? stripped : name;
  }

  static Color hexToColor(String hex, {Color fallback = const Color(0xFFD5F0EC)}) {
    final clean = hex.replaceAll('#', '').trim();
    if (clean.length == 6) {
      final val = int.tryParse('FF$clean', radix: 16);
      if (val != null) return Color(val);
    } else if (clean.length == 8) {
      final val = int.tryParse(clean, radix: 16);
      if (val != null) return Color(val);
    }
    return fallback;
  }
}
