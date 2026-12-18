import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../models/app_models.dart';

class AppConstants {
  static const String appName = 'Homework List';
  static const String backupAppId = 'HomeworkListPWA';
  static const int backupVersion = 5;
  static const String adminChatUrl = 'https://line.me/ti/p/yUi_747A-y';

  static const FirebaseOptions firebaseOptions = FirebaseOptions(
    apiKey: 'AIzaSyAZWRzAYC6urDjUkuM2nEdoLlOInZFGzpQ',
    appId: '1:413595618223:web:e2400a1336efd9a2d67d5a',
    messagingSenderId: '413595618223',
    projectId: 'homework-list-sync',
    authDomain: 'homework-list-sync.firebaseapp.com',
    databaseURL:
        'https://homework-list-sync-default-rtdb.asia-southeast1.firebasedatabase.app',
    storageBucket: 'homework-list-sync.firebasestorage.app',
  );

  static const List<String> thaiDow = [
    'อาทิตย์',
    'จันทร์',
    'อังคาร',
    'พุธ',
    'พฤหัสบดี',
    'ศุกร์',
    'เสาร์',
  ];

  static const List<String> thaiMonths = [
    'ม.ค.',
    'ก.พ.',
    'มี.ค.',
    'เม.ย.',
    'พ.ค.',
    'มิ.ย.',
    'ก.ค.',
    'ส.ค.',
    'ก.ย.',
    'ต.ค.',
    'พ.ย.',
    'ธ.ค.',
  ];

  static const List<AppThemeConfig> appThemes = [
    AppThemeConfig(
      id: 'pastel-blue',
      name: 'น้ำเงินพาสเทล',
      primary: Color(0xFF8AB4F8),
      secondary: Color(0xFF6EA0F2),
      soft: Color(0xFFE4EEFF),
      text: Color(0xFF14213D),
      subtext: Color(0xFF263B5E),
    ),
    AppThemeConfig(
      id: 'pastel-sky',
      name: 'ฟ้าครามอ่อน',
      primary: Color(0xFF93D5F6),
      secondary: Color(0xFF74C4ED),
      soft: Color(0xFFE5F5FD),
      text: Color(0xFF123347),
      subtext: Color(0xFF234C66),
    ),
    AppThemeConfig(
      id: 'pastel-mint',
      name: 'เขียวมิ้นต์',
      primary: Color(0xFF8CE0CE),
      secondary: Color(0xFF6FD1BC),
      soft: Color(0xFFE2F8F3),
      text: Color(0xFF0F3D34),
      subtext: Color(0xFF1E594E),
    ),
    AppThemeConfig(
      id: 'pastel-sage',
      name: 'เขียวใบเตยอ่อน',
      primary: Color(0xFFA8DFAF),
      secondary: Color(0xFF8ED197),
      soft: Color(0xFFE8F8EA),
      text: Color(0xFF163B1C),
      subtext: Color(0xFF26572E),
    ),
    AppThemeConfig(
      id: 'pastel-lavender',
      name: 'ม่วงลาเวนเดอร์',
      primary: Color(0xFFC4B0F9),
      secondary: Color(0xFFB097F4),
      soft: Color(0xFFF0EBFE),
      text: Color(0xFF2B1859),
      subtext: Color(0xFF42297A),
    ),
    AppThemeConfig(
      id: 'pastel-lilac',
      name: 'ม่วงชมพูอ่อน',
      primary: Color(0xFFE0B4F3),
      secondary: Color(0xFFD19BE8),
      soft: Color(0xFFF7ECFC),
      text: Color(0xFF3F1752),
      subtext: Color(0xFF5A2773),
    ),
    AppThemeConfig(
      id: 'pastel-pink',
      name: 'ชมพูซากุระ',
      primary: Color(0xFFF7B5CD),
      secondary: Color(0xFFEE9BB9),
      soft: Color(0xFFFDEBF2),
      text: Color(0xFF57152E),
      subtext: Color(0xFF752342),
    ),
    AppThemeConfig(
      id: 'pastel-peach',
      name: 'ส้มพีชละมุน',
      primary: Color(0xFFF9C49E),
      secondary: Color(0xFFF2B080),
      soft: Color(0xFFFEF0E6),
      text: Color(0xFF57280B),
      subtext: Color(0xFF753B17),
    ),
    AppThemeConfig(
      id: 'pastel-lemon',
      name: 'เหลืองวานิลลา',
      primary: Color(0xFFF6DF8B),
      secondary: Color(0xFFECD06C),
      soft: Color(0xFFFDF7E2),
      text: Color(0xFF4D3B06),
      subtext: Color(0xFF6B5410),
    ),
    AppThemeConfig(
      id: 'pastel-slate',
      name: 'เทาฟ้าพาสเทล',
      primary: Color(0xFFB6C4D8),
      secondary: Color(0xFF9EB0C9),
      soft: Color(0xFFECF0F6),
      text: Color(0xFF1E293B),
      subtext: Color(0xFF334155),
    ),
  ];

  static const List<SubjectColorPreset> pastelThemes = [
    SubjectColorPreset(
        label: 'เขียวมิ้นต์ (Teal)',
        bgHex: '#D5F0EC',
        fgHex: '#0B4F48',
        dotHex: '#0F766E'),
    SubjectColorPreset(
        label: 'เหลืองครีม (Amber)',
        bgHex: '#FCEFC3',
        fgHex: '#5C4308',
        dotHex: '#A16207'),
    SubjectColorPreset(
        label: 'ม่วงอ่อน (Lavender)',
        bgHex: '#EEE6FC',
        fgHex: '#3F1D78',
        dotHex: '#6D28D9'),
    SubjectColorPreset(
        label: 'ฟ้าพาสเทล (Blue)',
        bgHex: '#D6E6FA',
        fgHex: '#123B6B',
        dotHex: '#1D4ED8'),
    SubjectColorPreset(
        label: 'ม่วงเข้มพาสเทล (Violet)',
        bgHex: '#D9C8F7',
        fgHex: '#2E1065',
        dotHex: '#5B21B6'),
    SubjectColorPreset(
        label: 'ชมพูโรส (Pink)',
        bgHex: '#FADCE6',
        fgHex: '#7A1B3F',
        dotHex: '#BE185D'),
    SubjectColorPreset(
        label: 'เขียวใบไม้ (Green)',
        bgHex: '#D3EFD6',
        fgHex: '#14532D',
        dotHex: '#15803D'),
    SubjectColorPreset(
        label: 'ส้มพีช (Peach)',
        bgHex: '#FAD3B5',
        fgHex: '#6B2A06',
        dotHex: '#C2410C'),
    SubjectColorPreset(
        label: 'ส้มอ่อน (Apricot)',
        bgHex: '#FDE8D6',
        fgHex: '#7C2D12',
        dotHex: '#C2410C'),
    SubjectColorPreset(
        label: 'เทา slate (Slate)',
        bgHex: '#E3E6EC',
        fgHex: '#2B3240',
        dotHex: '#475569'),
  ];

  static const List<TaskCategory> taskCategories = [
    TaskCategory(
      id: 'homework',
      label: 'การบ้าน',
      icon: '📝',
      lightBg: Color(0xFFDBEAFE),
      lightText: Color(0xFF1E40AF),
      lightBorder: Color(0xFFBFDBFE),
      darkBg: Color(0x661E3A8A),
      darkText: Color(0xFFBFDBFE),
      darkBorder: Color(0xFF1D4ED8),
    ),
    TaskCategory(
      id: 'exam',
      label: 'สอบ',
      icon: '📖',
      lightBg: Color(0xFFFFE4E6),
      lightText: Color(0xFF9F1239),
      lightBorder: Color(0xFFFECDD3),
      darkBg: Color(0x66881337),
      darkText: Color(0xFFFECDD3),
      darkBorder: Color(0xFFBE123C),
    ),
    TaskCategory(
      id: 'lab',
      label: 'แล็บ',
      icon: '🧪',
      lightBg: Color(0xFFD1FAE5),
      lightText: Color(0xFF065F46),
      lightBorder: Color(0xFFA7F3D0),
      darkBg: Color(0x66064E3B),
      darkText: Color(0xFFA7F3D0),
      darkBorder: Color(0xFF047857),
    ),
    TaskCategory(
      id: 'project',
      label: 'โปรเจกต์',
      icon: '🚀',
      lightBg: Color(0xFFF3E8FF),
      lightText: Color(0xFF6B21A8),
      lightBorder: Color(0xFFE9D5FF),
      darkBg: Color(0x66581C87),
      darkText: Color(0xFFE9D5FF),
      darkBorder: Color(0xFF7E22CE),
    ),
    TaskCategory(
      id: 'report',
      label: 'รายงาน',
      icon: '📄',
      lightBg: Color(0xFFFEF3C7),
      lightText: Color(0xFF92400E),
      lightBorder: Color(0xFFFDE68A),
      darkBg: Color(0x6678350F),
      darkText: Color(0xFFFDE68A),
      darkBorder: Color(0xFFB45309),
    ),
  ];

  static const List<GradeLevel> gradeLevels = [
    GradeLevel(
      key: 'A',
      label: 'A',
      point: 4.0,
      defaultMin: 80,
      badgeBg: Color(0xFF059669),
      lightText: Color(0xFF047857),
      darkText: Color(0xFF6EE7B7),
    ),
    GradeLevel(
      key: 'Bp',
      label: 'B+',
      point: 3.5,
      defaultMin: 75,
      badgeBg: Color(0xFF0D9488),
      lightText: Color(0xFF0F766E),
      darkText: Color(0xFF5EEAD4),
    ),
    GradeLevel(
      key: 'B',
      label: 'B',
      point: 3.0,
      defaultMin: 70,
      badgeBg: Color(0xFF2563EB),
      lightText: Color(0xFF1D4ED8),
      darkText: Color(0xFF93C5FD),
    ),
    GradeLevel(
      key: 'Cp',
      label: 'C+',
      point: 2.5,
      defaultMin: 65,
      badgeBg: Color(0xFF4F46E5),
      lightText: Color(0xFF4338CA),
      darkText: Color(0xFFA5B4FC),
    ),
    GradeLevel(
      key: 'C',
      label: 'C',
      point: 2.0,
      defaultMin: 60,
      badgeBg: Color(0xFFD97706),
      lightText: Color(0xFFB45309),
      darkText: Color(0xFFFCD34D),
    ),
    GradeLevel(
      key: 'Dp',
      label: 'D+',
      point: 1.5,
      defaultMin: 55,
      badgeBg: Color(0xFFEA580C),
      lightText: Color(0xFFC2410C),
      darkText: Color(0xFFFDBA74),
    ),
    GradeLevel(
      key: 'D',
      label: 'D',
      point: 1.0,
      defaultMin: 50,
      badgeBg: Color(0xFFE11D48),
      lightText: Color(0xFFBE123C),
      darkText: Color(0xFFFDA4AF),
    ),
  ];

  static AppThemeConfig getThemeById(String id) {
    return appThemes.firstWhere(
      (t) => t.id == id,
      orElse: () => appThemes.first,
    );
  }

  static TaskCategory getCategoryById(String id) {
    return taskCategories.firstWhere(
      (c) => c.id == id,
      orElse: () => taskCategories.first,
    );
  }

  static Map<String, double> defaultGradeScale() => {
        'A': 80,
        'Bp': 75,
        'B': 70,
        'Cp': 65,
        'C': 60,
        'Dp': 55,
        'D': 50,
      };
}
