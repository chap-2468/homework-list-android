import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../constants/app_constants.dart';
import '../models/app_models.dart';
import '../utils/thai_date_utils.dart';

class ExportService {
  static String? _cachedGeminiModel;

  static String escapeICS(String str) {
    return str
        .replaceAll('\\', '\\\\')
        .replaceAll(';', '\\;')
        .replaceAll(',', '\\,')
        .replaceAll(RegExp(r'\r?\n'), '\\n');
  }

  static String buildICSContent({
    required List<Course> courses,
    required List<TaskItem> activeItems,
  }) {
    const icsDays = ['SU', 'MO', 'TU', 'WE', 'TH', 'FR', 'SA'];
    final nowStamp =
        '${DateTime.now().toUtc().toIso8601String().replaceAll(RegExp(r'[-:]'), '').split('.').first}Z';

    final lines = <String>[
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Homework List//TH',
      'CALSCALE:GREGORIAN',
      'METHOD:PUBLISH',
      'X-WR-CALNAME:Homework List — ตารางเรียนและกำหนดส่งงาน',
      'X-WR-TIMEZONE:Asia/Bangkok',
    ];

    final today = ThaiDateUtils.getTodayDate();
    final todayDow = today.weekday % 7;

    for (var i = 0; i < courses.length; i++) {
      final c = courses[i];
      final range = ThaiDateUtils.parseHourRange(c.time);
      if (range == null) continue;
      final diff = (c.dow - todayDow + 7) % 7;
      final firstDate = today.add(Duration(days: diff));
      final ymd = ThaiDateUtils.toYMD(firstDate).replaceAll('-', '');

      lines.addAll([
        'BEGIN:VEVENT',
        'UID:course-${c.id}-$i@homeworklist',
        'DTSTAMP:$nowStamp',
        'DTSTART;TZID=Asia/Bangkok:${ymd}T${range.startHHMMSS}',
        'DTEND;TZID=Asia/Bangkok:${ymd}T${range.endHHMMSS}',
        'RRULE:FREQ=WEEKLY;COUNT=16;BYDAY=${icsDays[c.dow.clamp(0, 6)]}',
        'SUMMARY:${escapeICS('[${c.code}] ${c.name}')}',
        'LOCATION:${escapeICS(c.room.isNotEmpty ? c.room : 'ห้อง N/A')}',
        'DESCRIPTION:${escapeICS(c.info.isNotEmpty ? 'ช่องทางส่งงาน: ${c.info}' : 'ตารางเรียนจาก Homework List')}',
        'BEGIN:VALARM',
        'TRIGGER:-PT30M',
        'ACTION:DISPLAY',
        'DESCRIPTION:ใกล้ถึงเวลาเรียน ${escapeICS(c.name)}',
        'END:VALARM',
        'END:VEVENT',
      ]);
    }

    final dueTasks = activeItems.where((t) => t.due.trim().isNotEmpty).toList();
    for (var i = 0; i < dueTasks.length; i++) {
      final it = dueTasks[i];
      final course = courses.firstWhere(
        (c) => c.name == it.subject,
        orElse: () => Course(
          id: '',
          code: 'TASK',
          name: it.subject,
          dow: 1,
          time: '',
          room: '',
          bg: '#D5F0EC',
          fg: '#0B4F48',
          dot: '#0F766E',
        ),
      );
      final cat = AppConstants.getCategoryById(it.category);
      final ymd = it.due.replaceAll('-', '');
      final loc = course.info.isNotEmpty ? course.info : course.room;

      lines.addAll([
        'BEGIN:VEVENT',
        'UID:hw-${it.id}-$i@homeworklist',
        'DTSTAMP:$nowStamp',
        'DTSTART;TZID=Asia/Bangkok:${ymd}T083000',
        'DTEND;TZID=Asia/Bangkok:${ymd}T093000',
        'SUMMARY:${escapeICS('[${cat.label}] [${course.code}] ${it.subject}')}',
        'DESCRIPTION:${escapeICS(it.task)}',
        'LOCATION:${escapeICS(loc)}',
        'BEGIN:VALARM',
        'TRIGGER:-P1D',
        'ACTION:DISPLAY',
        'DESCRIPTION:พรุ่งนี้ส่งงาน ${escapeICS(it.subject)}',
        'END:VALARM',
        'END:VEVENT',
      ]);
    }

    lines.add('END:VCALENDAR');
    return lines.join('\r\n');
  }

  static Future<void> shareTextFile({
    required String filename,
    required String content,
    String? subject,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsString(content, encoding: utf8);
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: subject ?? filename,
    );
  }

  static String encodeHWSyncCode(Map<String, dynamic> payload) {
    final jsonStr = jsonEncode(payload);
    final b64 = base64Encode(utf8.encode(jsonStr));
    return 'HWSYNC:$b64';
  }

  static Map<String, dynamic> decodeHWSyncCode(String raw) {
    final trimmed = raw.trim();
    final clean = trimmed.startsWith('HWSYNC:')
        ? trimmed.substring(7).trim()
        : trimmed;
    final decodedBytes = base64Decode(clean);
    final jsonStr = utf8.decode(decodedBytes);
    final parsed = jsonDecode(jsonStr);
    if (parsed is! Map<String, dynamic> ||
        parsed['app'] != AppConstants.backupAppId) {
      throw Exception('รหัสย้ายเครื่องไม่ถูกต้อง');
    }
    return parsed;
  }

  static String generateHomeworkTxt(List<TaskItem> activeItems) {
    final lines = <String>[
      '# รูปแบบ 1 บรรทัดต่อ 1 งาน: วันที่ส่ง (หรือ ไม่กำหนดวัน) | วิชา | การบ้าน',
    ];
    for (final it in activeItems) {
      final dt = ThaiDateUtils.parseYMD(it.due);
      final dmy = dt != null ? ThaiDateUtils.toDMY(dt) : 'ไม่กำหนดวัน';
      final prefix = it.readyToSubmit ? '[รอส่ง] ' : '';
      final cleanTask = it.task.replaceAll(RegExp(r'\r?\n'), r'\n');
      lines.add('$dmy | ${it.subject} | $prefix$cleanTask');
    }
    return lines.join('\n');
  }

  static List<TaskItem> parseHomeworkTxt(String rawText) {
    final lines = rawText.split(RegExp(r'\r?\n'));
    final parsed = <TaskItem>[];
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    for (var i = 0; i < lines.length; i++) {
      final l = lines[i].trim();
      if (l.isEmpty || l.startsWith('#')) continue;
      final parts = l.split('|');
      if (parts.length < 3) continue;

      final dateStr = parts[0].trim();
      final subj = parts[1].trim();
      var taskRaw = parts.sublist(2).join('|').trim().replaceAll(r'\n', '\n');
      var isReady = false;
      if (taskRaw.startsWith('[รอส่ง]')) {
        isReady = true;
        taskRaw = taskRaw.replaceFirst(RegExp(r'^\[รอส่ง\]\s*'), '');
      }

      var dueVal = '';
      if (!RegExp(r'^(ไม่กำหนดวัน|รอส่ง|ไม่กำหนด|-|none)$', caseSensitive: false)
          .hasMatch(dateStr)) {
        int? y, m, d;
        if (RegExp(r'^\d{4}-\d{1,2}-\d{1,2}$').hasMatch(dateStr)) {
          final segs = dateStr.split('-').map(int.parse).toList();
          y = segs[0];
          m = segs[1];
          d = segs[2];
        } else if (RegExp(r'^\d{1,2}[\/-]\d{1,2}[\/-]\d{4}$').hasMatch(dateStr)) {
          final segs = dateStr.split(RegExp(r'[\/-]')).map(int.parse).toList();
          d = segs[0];
          m = segs[1];
          y = segs[2];
        } else {
          continue;
        }
        if (y > 2400) y -= 543;
        final dt = DateTime(y, m, d);
        dueVal = ThaiDateUtils.toYMD(dt);
      }

      parsed.add(TaskItem(
        id: 'imp-$nowMs-$i',
        due: dueVal,
        subject: subj,
        task: taskRaw,
        category: 'homework',
        readyToSubmit: isReady,
      ));
    }
    return parsed;
  }

  static Future<dynamic> _callGeminiVisionJson({
    required String apiKey,
    required String promptText,
    required Uint8List imageBytes,
    required String mimeType,
    required Map<String, dynamic> responseSchema,
  }) async {
    final b64 = base64Encode(imageBytes);
    final requestBody = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': promptText},
            {
              'inline_data': {'mime_type': mimeType, 'data': b64}
            }
          ]
        }
      ],
      'generationConfig': {
        'temperature': 0.1,
        'responseMimeType': 'application/json',
        'responseSchema': responseSchema,
      }
    });

    final candidates = <String>[];
    if (_cachedGeminiModel != null) {
      candidates.add(_cachedGeminiModel!);
    }

    try {
      final listRes = await http
          .get(Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models?key=${Uri.encodeComponent(apiKey)}'))
          .timeout(const Duration(seconds: 12));
      if (listRes.statusCode == 200) {
        final listJson = jsonDecode(listRes.body) as Map<String, dynamic>;
        final models = (listJson['models'] as List?) ?? [];
        final validFlash = models
            .whereType<Map>()
            .where((m) =>
                (m['supportedGenerationMethods'] as List?)
                    ?.contains('generateContent') ==
                true)
            .map((m) => (m['name'] ?? '').toString().replaceFirst('models/', ''))
            .where((name) =>
                RegExp(r'^gemini-', caseSensitive: false).hasMatch(name) &&
                RegExp(r'flash', caseSensitive: false).hasMatch(name) &&
                !RegExp(r'omni|2\.0-flash|1\.5-flash|1\.0|image|tts|audio|live',
                        caseSensitive: false)
                    .hasMatch(name))
            .toList();
        validFlash.sort((a, b) => b.compareTo(a));
        candidates.addAll(validFlash);
      }
    } catch (_) {}

    candidates.addAll([
      'gemini-2.5-flash',
      'gemini-2.5-flash-lite',
      'gemini-flash-latest',
    ]);

    final tried = <String>{};
    String lastError = 'ไม่สามารถเชื่อมต่อ Gemini API ได้';

    for (final candidate in candidates) {
      final clean = candidate.replaceFirst('models/', '');
      if (clean.isEmpty || tried.contains(clean)) continue;
      tried.add(clean);

      try {
        final res = await http
            .post(
              Uri.parse(
                  'https://generativelanguage.googleapis.com/v1beta/models/$clean:generateContent?key=${Uri.encodeComponent(apiKey)}'),
              headers: {'Content-Type': 'application/json'},
              body: requestBody,
            )
            .timeout(const Duration(seconds: 30));

        final json = jsonDecode(res.body);
        if (res.statusCode >= 200 && res.statusCode < 300) {
          _cachedGeminiModel = clean;
          final rawText =
              json['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? '[]';
          final cleanedJson = rawText
              .toString()
              .replaceFirst(RegExp(r'^```json\s*', caseSensitive: false), '')
              .replaceFirst(RegExp(r'```\s*$'), '')
              .trim();
          return jsonDecode(cleanedJson);
        } else {
          lastError = json['error']?['message']?.toString() ??
              'HTTP ${res.statusCode}';
          if (res.statusCode == 400 ||
              res.statusCode == 401 ||
              res.statusCode == 403) {
            if (lastError.toLowerCase().contains('api key')) {
              _cachedGeminiModel = null;
              break;
            }
          }
        }
      } catch (e) {
        lastError = e.toString();
      }
    }

    throw Exception(lastError);
  }

  static Future<List<AiExtractedTask>> scanHomeworkImage({
    required String apiKey,
    required Uint8List imageBytes,
    required String mimeType,
    required List<Course> uniqueCourses,
    required List<Course> allCourses,
  }) async {
    final today = ThaiDateUtils.getTodayDate();
    final upcoming = List.generate(14, (i) {
      final d = today.add(Duration(days: i));
      return '${ThaiDateUtils.toYMD(d)} (วัน${AppConstants.thaiDow[d.weekday % 7]})';
    }).join(', ');

    final catalog = uniqueCourses.map((c) {
      final slots = allCourses
          .where((s) => s.name == c.name)
          .map((s) => 'วัน${AppConstants.thaiDow[s.dow % 7]} ${s.time}')
          .join(', ');
      return '- "${c.name}" (รหัส: ${c.code}, เรียน: ${slots.isNotEmpty ? slots : 'ไม่ระบุ'})';
    }).join('\n');

    final promptText = '''
วิเคราะห์รูปภาพนี้เพื่อดึงรายการการบ้าน งานที่ได้รับมอบหมาย แล็บ โปรเจกต์ หรือกำหนดสอบ
ข้อมูลอ้างอิงวันที่ปัจจุบัน: ${ThaiDateUtils.toYMD(today)} (วัน${AppConstants.thaiDow[today.weekday % 7]})
ปฏิทิน 14 วันข้างหน้า: $upcoming

รายวิชาที่มีในระบบของผู้ใช้ (ให้เลือกใช้ชื่อวิชาในเครื่องหมายคำพูดให้ตรงกันมากที่สุด):
${catalog.isNotEmpty ? catalog : '- ยังไม่มีรายวิชาในระบบ (ให้ตั้งชื่อวิชาตามที่ปรากฏในรูป)'}

กติกาการตอบกลับ (ตอบเป็น JSON Array เท่านั้น):
1. "subject": ต้องตรงกับชื่อวิชาในรายการด้านบนเป๊ะๆ หากในรูปเป็นชื่อย่อหรือภาษาไทยให้จับคู่กับรายวิชาที่ตรงกัน
2. "due": วันที่ส่งรูปแบบ "YYYY-MM-DD" (เช่น "2026-12-05") หากในรูปไม่ได้ระบุวันส่งเลยให้ใส่ "" (ค่าว่าง)
3. "category": เลือกได้ 5 ค่าเท่านั้น คือ "homework", "exam", "lab", "project", "report"
4. "task": สรุปรายละเอียดงาน ขอบเขต หรือหน้า/ข้อที่ต้องทำให้อ่านง่ายและครบถ้วน''';

    final parsed = await _callGeminiVisionJson(
      apiKey: apiKey,
      promptText: promptText,
      imageBytes: imageBytes,
      mimeType: mimeType,
      responseSchema: {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'properties': {
            'subject': {'type': 'STRING'},
            'due': {'type': 'STRING'},
            'category': {'type': 'STRING'},
            'task': {'type': 'STRING'},
          },
          'required': ['subject', 'due', 'category', 'task'],
        }
      },
    );

    if (parsed is! List || parsed.isEmpty) {
      throw Exception('AI ไม่พบรายการการบ้านในรูปภาพนี้');
    }

    final validNames = uniqueCourses.map((c) => c.name).toList();
    const validCats = {'homework', 'exam', 'lab', 'project', 'report'};

    return parsed.whereType<Map>().map((item) {
      var subj = (item['subject'] ?? '').toString().trim();
      if (validNames.isNotEmpty && !validNames.contains(subj)) {
        final lower = subj.toLowerCase();
        subj = validNames.firstWhere(
          (vn) => vn.toLowerCase().contains(lower) || lower.contains(vn.toLowerCase()),
          orElse: () => validNames.first,
        );
      }
      final cat = validCats.contains(item['category'])
          ? item['category'].toString()
          : 'homework';
      final dueRaw = (item['due'] ?? '').toString().trim();
      final dueClean = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dueRaw)
          ? dueRaw
          : '';
      return AiExtractedTask(
        subject: subj.isNotEmpty ? subj : 'ทั่วไป',
        due: dueClean,
        category: cat,
        task: (item['task'] ?? '').toString().trim(),
      );
    }).where((t) => t.task.isNotEmpty).toList();
  }

  static Future<List<AiExtractedCourseSlot>> scanScheduleImage({
    required String apiKey,
    required Uint8List imageBytes,
    required String mimeType,
  }) async {
    const promptText = '''
วิเคราะห์รูปภาพตารางเรียนนี้และดึงข้อมูลทุกคาบเรียนออกมาให้ครบถ้วน
กติกาการตอบกลับ (ตอบเป็น JSON Array เท่านั้น):
1. "code": รหัสวิชา (เช่น "04313201" หากในรูปไม่มีให้ใส่ "COURSE")
2. "name": ชื่อวิชาเต็มตามที่ปรากฏในรูป
3. "dow": วันเรียนเป็นตัวเลข 0-6 เท่านั้น โดย 0=อาทิตย์, 1=จันทร์, 2=อังคาร, 3=พุธ, 4=พฤหัสบดี, 5=ศุกร์, 6=เสาร์
4. "time": เวลาเรียนรูปแบบ 24 ชั่วโมง คั่นด้วยขีดกลาง (เช่น "09:00-12:00")
5. "room": ห้องเรียนหรืออาคารเรียน (หากไม่ระบุให้ใส่ "ห้อง N/A")''';

    final parsed = await _callGeminiVisionJson(
      apiKey: apiKey,
      promptText: promptText,
      imageBytes: imageBytes,
      mimeType: mimeType,
      responseSchema: {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'properties': {
            'code': {'type': 'STRING'},
            'name': {'type': 'STRING'},
            'dow': {'type': 'INTEGER'},
            'time': {'type': 'STRING'},
            'room': {'type': 'STRING'},
          },
          'required': ['code', 'name', 'dow', 'time', 'room'],
        }
      },
    );

    if (parsed is! List || parsed.isEmpty) {
      throw Exception('AI ไม่พบข้อมูลรายวิชาในรูปภาพตารางเรียนนี้');
    }

    return parsed.whereType<Map>().map((item) {
      final dowRaw = int.tryParse(item['dow']?.toString() ?? '') ?? 1;
      final dow = dowRaw.clamp(0, 6);
      final timeClean = (item['time'] ?? '09:00–12:00')
          .toString()
          .trim()
          .replaceAll('.', ':')
          .replaceAll(RegExp(r'\s*[-–—]\s*'), '–');
      final roomClean = (item['room'] ?? '').toString().trim();
      return AiExtractedCourseSlot(
        code: (item['code'] ?? 'COURSE').toString().trim().isNotEmpty
            ? item['code'].toString().trim()
            : 'COURSE',
        name: (item['name'] ?? '').toString().trim(),
        dow: dow,
        time: timeClean.isNotEmpty ? timeClean : '09:00–12:00',
        room: roomClean.isNotEmpty ? roomClean : 'ห้อง N/A',
      );
    }).where((s) => s.name.isNotEmpty).toList();
  }
}
