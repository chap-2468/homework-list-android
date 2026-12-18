import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../constants/app_constants.dart';
import '../models/app_models.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../utils/thai_date_utils.dart';
import '../widgets/app_modals.dart';
import '../widgets/liquid_glass.dart';

class ScheduleTab extends StatefulWidget {
  final AppState appState;

  const ScheduleTab({super.key, required this.appState});

  @override
  State<ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends State<ScheduleTab> {
  static const MethodChannel _mediaChannel =
      MethodChannel('app.web.homework_list_sync/media');

  final _shareCodeImportCtrl = TextEditingController();
  final _fallbackJsonCtrl = TextEditingController();
  final GlobalKey _timetableKey = GlobalKey();
  bool _sharingCourses = false;
  bool _importingCourses = false;
  bool _aiSectionExpanded = false;
  String? _generatedCourseCode;

  // AI Schedule Scanner state
  Uint8List? _aiImageBytes;
  String _aiMime = 'image/jpeg';
  bool _aiLoading = false;
  String? _aiError;
  List<AiExtractedCourseSlot> _aiSlots = [];

  static const String _fallbackSchedulePrompt = '''
วิเคราะห์รูปภาพตารางเรียนนี้และดึงข้อมูลทุกคาบเรียนออกมาให้ครบถ้วน ตอบเป็น JSON Array เท่านั้น:
[{"code":"รหัสวิชา","name":"ชื่อวิชา","dow":1,"time":"09:00-12:00","room":"ห้องเรียน"}]
โดย dow คือ 0=อาทิตย์, 1=จันทร์, 2=อังคาร, 3=พุธ, 4=พฤหัสบดี, 5=ศุกร์, 6=เสาร์''';

  @override
  void dispose() {
    _shareCodeImportCtrl.dispose();
    _fallbackJsonCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _exportICS() async {
    final app = widget.appState;
    if (app.courses.isEmpty && app.activeItems.isEmpty) {
      _toast('ยังไม่มีข้อมูลตารางเรียนหรือการบ้านสำหรับส่งออก');
      return;
    }
    final ics = ExportService.buildICSContent(
      courses: app.courses,
      activeItems: app.activeItems,
    );
    await ExportService.shareTextFile(
      filename: 'Homework-List-Calendar.ics',
      content: ics,
      subject: 'Homework List Calendar (.ics)',
    );
  }

  Future<void> _exportTimetablePng() async {
    if (widget.appState.courses.isEmpty) {
      _toast('ยังไม่มีรายวิชาในตารางเรียน');
      return;
    }
    try {
      final boundary = _timetableKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        _toast('ไม่สามารถจับภาพตารางเรียนได้');
        return;
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();
      final fileName =
          'Homework-List-Schedule-${DateTime.now().millisecondsSinceEpoch}.png';
      final savedPath = await _mediaChannel.invokeMethod<String>(
        'saveImageToGallery',
        {'bytes': bytes, 'fileName': fileName},
      );
      if (!mounted) return;
      if (savedPath != null && savedPath.isNotEmpty) {
        _toast('บันทึกรูปตารางเรียนลงคลังภาพ (Pictures/HomeworkList) แล้ว ✓');
      } else {
        _toast('ไม่สามารถบันทึกรูปภาพได้');
      }
    } catch (e) {
      if (!mounted) return;
      _toast('ดาวน์โหลดรูปภาพไม่สำเร็จ: $e');
    }
  }

  Future<void> _shareCoursePreset() async {
    final app = widget.appState;
    if (app.courses.isEmpty) {
      _toast('ยังไม่มีรายวิชาในตารางเรียน');
      return;
    }
    setState(() => _sharingCourses = true);
    try {
      final rnd = Random.secure();
      String code = '';
      for (var i = 0; i < 6; i++) {
        final num5 = 10000 + rnd.nextInt(90000);
        code = 'cld$num5';
        final exists = await app.syncService.checkPresetExists(code);
        if (!exists) break;
      }
      await app.syncService.savePreset(
        code,
        app.courses.map((c) => c.toJson()).toList(),
      );
      await Clipboard.setData(ClipboardData(text: code));
      if (!mounted) return;
      setState(() => _generatedCourseCode = code);
      _toast('สร้างรหัสแชร์ตารางเรียน "$code" และคัดลอกแล้ว!');
    } catch (e) {
      if (!mounted) return;
      _toast('แชร์ไม่สำเร็จ: $e');
    } finally {
      if (mounted) setState(() => _sharingCourses = false);
    }
  }

  Future<void> _importCoursePreset() async {
    if (_importingCourses) return;
    final code = _shareCodeImportCtrl.text.trim();
    if (code.length < 5) {
      _toast('กรุณากรอกรหัสแชร์ (เช่น cld12345)');
      return;
    }
    setState(() => _importingCourses = true);
    try {
      final rawCourses = await widget.appState.syncService.loadPreset(code);
      if (!mounted) return;
      if (rawCourses == null || rawCourses.isEmpty) {
        _toast('ไม่พบรหัสตารางเรียน "$code"');
        return;
      }
      final ok = await showConfirmDialog(
        context,
        title: 'นำเข้าตารางเรียน',
        message:
            'พบคาบเรียน ${rawCourses.length} คาบ ต้องการแทนที่ตารางเรียนปัจจุบันหรือไม่?',
      );
      if (!mounted || !ok) return;
      final now = DateTime.now().millisecondsSinceEpoch;
      final imported = rawCourses.asMap().entries.map((e) {
        final c = Course.fromJson(e.value);
        c.id = 'cimp-$now-${e.key}';
        return c;
      }).toList();
      await widget.appState.importCoursesFromSlots(imported, replaceAll: true);
      if (!mounted) return;
      _shareCodeImportCtrl.clear();
      _toast('นำเข้าตารางเรียน ${imported.length} คาบเรียบร้อย!');
    } catch (e) {
      if (!mounted) return;
      _toast('นำเข้าไม่สำเร็จ: $e');
    } finally {
      if (mounted) setState(() => _importingCourses = false);
    }
  }

  Future<void> _importFallbackPromptJson({required bool replaceAll}) async {
    final raw = _fallbackJsonCtrl.text
        .trim()
        .replaceFirst(RegExp(r'^```json\s*', caseSensitive: false), '')
        .replaceFirst(RegExp(r'```\s*$'), '')
        .trim();
    if (raw.isEmpty) {
      _toast('กรุณาวาง JSON จาก AI ก่อน');
      return;
    }
    try {
      final list = jsonDecode(raw);
      if (list is! List || list.isEmpty) throw Exception('ไม่ใช่ JSON Array');
      final slots = list.whereType<Map>().map((m) {
        final dow = (int.tryParse(m['dow']?.toString() ?? '') ?? 1).clamp(0, 6);
        final time = (m['time'] ?? '09:00–12:00')
            .toString()
            .replaceAll('.', ':')
            .replaceAll(RegExp(r'\s*[-–—]\s*'), '–');
        return AiExtractedCourseSlot(
          code: (m['code'] ?? 'COURSE').toString().trim(),
          name: (m['name'] ?? '').toString().trim(),
          dow: dow,
          time: time,
          room: (m['room'] ?? 'ห้อง N/A').toString().trim(),
        );
      }).where((s) => s.name.isNotEmpty).toList();
      if (slots.isEmpty) throw Exception('ไม่พบรายวิชา');
      _aiSlots = slots;
      await _importAiSlots(replaceAll: replaceAll);
      if (!mounted) return;
      _fallbackJsonCtrl.clear();
    } catch (e) {
      _toast('รูปแบบ JSON ไม่ถูกต้อง: $e');
    }
  }

  Future<void> _showCourseModal({Course? editCourse}) async {
    final codeCtrl = TextEditingController(text: editCourse?.code ?? '');
    final nameCtrl = TextEditingController(text: editCourse?.name ?? '');
    final timeCtrl =
        TextEditingController(text: editCourse?.time ?? '09:00–12:00');
    final roomCtrl = TextEditingController(text: editCourse?.room ?? '');
    final infoCtrl = TextEditingController(text: editCourse?.info ?? '');
    int dow = editCourse?.dow ?? 1;
    int colorIndex = 0;
    if (editCourse != null) {
      final foundIdx = AppConstants.pastelThemes.indexWhere(
          (p) => p.bgHex.toLowerCase() == editCourse.bg.toLowerCase());
      if (foundIdx != -1) colorIndex = foundIdx;
    } else {
      colorIndex = widget.appState.getUniqueCoursesByName().length %
          AppConstants.pastelThemes.length;
    }

    try {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setModalState) => Padding(
            padding: EdgeInsets.fromLTRB(
                18, 16, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    editCourse == null ? '➕ เพิ่มรายวิชา' : '✏️ แก้ไขรายวิชา',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: codeCtrl,
                          decoration: InputDecoration(
                            labelText: 'รหัสวิชา',
                            hintText: 'เช่น 04313201',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: DropdownButtonFormField<int>(
                          value: dow,
                          decoration: InputDecoration(
                            labelText: 'วันเรียน',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          items: List.generate(
                            7,
                            (i) => DropdownMenuItem(
                              value: i,
                              child: Text('วัน${AppConstants.thaiDow[i]}'),
                            ),
                          ),
                          onChanged: (v) {
                            if (v != null) setModalState(() => dow = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'ชื่อวิชา',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: timeCtrl,
                          decoration: InputDecoration(
                            labelText: 'เวลา (เช่น 09:00–12:00)',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: roomCtrl,
                          decoration: InputDecoration(
                            labelText: 'ห้องเรียน',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: infoCtrl,
                    decoration: InputDecoration(
                      labelText:
                          'ช่องทางส่งงาน (LINE / Teams / Google Classroom)',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text('สีประจำวิชา',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children:
                        AppConstants.pastelThemes.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final preset = entry.value;
                      final selected = colorIndex == idx;
                      return GestureDetector(
                        onTap: () => setModalState(() => colorIndex = idx),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: ThaiDateUtils.hexToColor(preset.bgHex),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selected
                                  ? ThaiDateUtils.hexToColor(preset.dotHex)
                                  : Colors.grey.shade400,
                              width: selected ? 3 : 1,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      onPressed: () async {
                        if (nameCtrl.text.trim().isEmpty) {
                          _toast('กรุณากรอกชื่อวิชา');
                          return;
                        }
                        await widget.appState.addOrUpdateCourse(
                          id: editCourse?.id,
                          code: codeCtrl.text,
                          name: nameCtrl.text,
                          dow: dow,
                          time: timeCtrl.text,
                          room: roomCtrl.text,
                          info: infoCtrl.text,
                          colorIndex: colorIndex,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                      },
                      child: Text(editCourse == null
                          ? 'เพิ่มรายวิชา'
                          : 'บันทึกการแก้ไข'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } finally {
      codeCtrl.dispose();
      nameCtrl.dispose();
      timeCtrl.dispose();
      roomCtrl.dispose();
      infoCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final isDark = app.isDark;
    final theme = app.activeTheme;
    final hasKey = app.geminiApiKey.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Action Buttons
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: theme.secondary,
                foregroundColor: theme.text,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text('+ เพิ่มรายวิชา',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              onPressed: () => _showCourseModal(),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: isDark
                    ? Colors.white10
                    : Colors.white.withValues(alpha: 0.78),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('ดาวน์โหลด (.PNG)',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              onPressed: _exportTimetablePng,
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: isDark
                    ? Colors.white10
                    : Colors.white.withValues(alpha: 0.78),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.calendar_month_rounded, size: 18),
              label: const Text('ส่งออก .ics',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              onPressed: _exportICS,
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Weekly Timetable Glass Card
        GlassCard(
          padding: const EdgeInsets.all(6),
          child: _WeeklyTimetableGrid(appState: app, repaintKey: _timetableKey),
        ),
        const SizedBox(height: 14),

        // AI Schedule Scanner Glass Card (Matching Screenshot 6)
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Action Row: Purple pill + Clear all button
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFEDE9FE),
                      foregroundColor: const Color(0xFF5B21B6),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => setState(
                        () => _aiSectionExpanded = !_aiSectionExpanded),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _aiSectionExpanded
                            ? '✨ สแกนตารางเรียนจากรูป (AI) ▲'
                            : '✨ สแกนตารางเรียนจากรูป (AI) ▼',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  if (app.courses.isNotEmpty)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark
                            ? const Color(0xFFFDA4AF)
                            : const Color(0xFF8B1230),
                        side: BorderSide(
                          color: isDark
                              ? const Color(0xFFFB7185)
                              : const Color(0xFFFCA5A5),
                        ),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: 'ล้างวิชาทั้งหมด',
                          message:
                              'ต้องการลบรายวิชาทั้งหมดในตารางเรียนหรือไม่?',
                          isDestructive: true,
                        );
                        if (!mounted || !ok) return;
                        await app.clearAllCourses();
                        if (!mounted) return;
                        _toast('ล้างรายวิชาทั้งหมดแล้ว');
                      },
                      child: const Text('🗑️ ล้างวิชาทั้งหมด',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                ],
              ),
              if (_aiSectionExpanded) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '✨ แปลงรูปตารางเรียนด้วย AI อัตโนมัติ',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13.5),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: hasKey
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        hasKey ? 'พร้อมใช้งาน ✓' : 'ยังไม่ใส่ API Key',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: hasKey
                              ? const Color(0xFF166534)
                              : const Color(0xFF92400E),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => setState(() => _aiSectionExpanded = false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white10
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'ย่อ ✕',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? Colors.white70
                                : const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (!hasKey) ...[
                  const SizedBox(height: 8),
                  GlassInnerBox(
                    tintColor: isDark
                        ? const Color(0xFF78350F).withValues(alpha: 0.35)
                        : const Color(0xFFFFFBEB),
                    borderColor: const Color(0xFFFDE68A),
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '🔑 ยังไม่ได้ใส่ Gemini API Key\nใส่ API Key ฟรีในหน้าตั้งค่า หรือใช้ Prompt สำรองด้านล่างได้เลย',
                          style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? const Color(0xFFFCD34D)
                                  : const Color(0xFF92400E),
                              fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFEDE9FE),
                            foregroundColor: const Color(0xFF5B21B6),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => app.setTab(4),
                          child: const Text('ไปหน้าใส่ API Key →',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.image_search_rounded, size: 18),
                        label: const Text('เลือกรูปตารางเรียน'),
                        onPressed: () async {
                          final picker = ImagePicker();
                          final file = await picker.pickImage(
                              source: ImageSource.gallery);
                          if (!mounted || file == null) return;
                          final bytes = await file.readAsBytes();
                          if (!mounted) return;
                          setState(() {
                            _aiImageBytes = bytes;
                            _aiMime = file.path.toLowerCase().endsWith('.png')
                                ? 'image/png'
                                : 'image/jpeg';
                            _aiError = null;
                          });
                        },
                      ),
                    ),
                    if (_aiImageBytes != null) ...[
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _aiLoading
                            ? null
                            : () async {
                                if (!hasKey) {
                                  _toast(
                                      'กรุณาใส่ Gemini API Key ในหน้าตั้งค่าก่อน');
                                  return;
                                }
                                setState(() {
                                  _aiLoading = true;
                                  _aiError = null;
                                });
                                try {
                                  final slots =
                                      await ExportService.scanScheduleImage(
                                    apiKey: app.geminiApiKey,
                                    imageBytes: _aiImageBytes!,
                                    mimeType: _aiMime,
                                  );
                                  if (!mounted) return;
                                  setState(() => _aiSlots = slots);
                                } catch (e) {
                                  if (!mounted) return;
                                  setState(() => _aiError = e.toString());
                                } finally {
                                  if (mounted) {
                                    setState(() => _aiLoading = false);
                                  }
                                }
                              },
                        child: Text(_aiLoading ? 'กำลังอ่าน...' : 'สแกน'),
                      ),
                    ],
                  ],
                ),
                if (_aiError != null) ...[
                  const SizedBox(height: 8),
                  Text('⚠️ $_aiError',
                      style: TextStyle(
                          color: isDark
                              ? const Color(0xFFFDA4AF)
                              : const Color(0xFF8B1230),
                          fontSize: 12)),
                ],
                if (_aiSlots.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('พบ ${_aiSlots.length} คาบเรียน:',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  ..._aiSlots.map((s) => ListTile(
                        dense: true,
                        title: Text('[${s.code}] ${s.name}',
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                            'วัน${AppConstants.thaiDow[s.dow]} ${s.time} • ${s.room}'),
                      )),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _importAiSlots(replaceAll: false),
                          child: const Text('+ เพิ่มต่อจากวิชาเดิม'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: theme.primary,
                            foregroundColor: theme.text,
                          ),
                          onPressed: () => _importAiSlots(replaceAll: true),
                          child: const Text('แทนที่วิชาทั้งหมดด้วยชุดนี้'),
                        ),
                      ),
                    ],
                  ),
                ],
                const Divider(height: 20),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text(
                      '📋 Prompt สำรอง (ใช้กับ ChatGPT / Gemini เว็บ)',
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700)),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF0F766E),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('📋 คัดลอก Prompt'),
                        onPressed: () async {
                          await Clipboard.setData(const ClipboardData(
                              text: _fallbackSchedulePrompt));
                          if (!mounted) return;
                          _toast(
                              'คัดลอก Prompt แล้ว! นำไปวางคู่กับรูปใน ChatGPT/Gemini ได้เลย');
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    GlassInnerBox(
                      padding: const EdgeInsets.all(10),
                      child: const Text(
                        _fallbackSchedulePrompt,
                        style: TextStyle(fontSize: 11, fontFamily: 'monospace'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _fallbackJsonCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'วางผลลัพธ์ JSON Array ที่ได้จาก AI ที่นี่',
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF0F172A).withValues(alpha: 0.7)
                            : Colors.white,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () =>
                                _importFallbackPromptJson(replaceAll: false),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('+ เพิ่มต่อจากวิชาเดิม'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: theme.primary,
                              foregroundColor: theme.text,
                            ),
                            onPressed: () =>
                                _importFallbackPromptJson(replaceAll: true),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('แทนที่วิชาทั้งหมดด้วยชุดนี้'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Share / Import Courses Glass Card (cld + 5 digits)
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '📤 แชร์ / ดึงตารางเรียนเพื่อน (รหัส cldxxxxx)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.share, size: 18),
                label: Text(_sharingCourses
                    ? 'กำลังสร้าง...'
                    : _generatedCourseCode != null
                        ? 'รหัส: $_generatedCourseCode'
                        : 'สร้างรหัสแชร์ตารางเรียน (cld...)'),
                onPressed: _sharingCourses ? null : _shareCoursePreset,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _shareCodeImportCtrl,
                      decoration: InputDecoration(
                        hintText: 'กรอกรหัส เช่น cld12345',
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF0F172A).withValues(alpha: 0.7)
                            : Colors.white,
                        isDense: true,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: theme.text,
                    ),
                    onPressed: _importingCourses ? null : _importCoursePreset,
                    child:
                        Text(_importingCourses ? 'กำลังนำเข้า...' : 'นำเข้า'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Manage Courses List inside GlassCard
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '📚 จัดการรายวิชาทั้งหมด',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (app.courses.isEmpty)
                const Text('ยังไม่มีรายวิชา กด "+ เพิ่มรายวิชา" เพื่อเริ่มต้น',
                    style: TextStyle(color: Colors.grey))
              else
                ...app.courses.map((c) => _ManageCourseCard(
                      key: ValueKey(c.id),
                      course: c,
                      appState: app,
                      onEdit: () => _showCourseModal(editCourse: c),
                      onDelete: () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: 'ลบคาบเรียน',
                          message: 'ต้องการลบ "${c.name}" หรือไม่?',
                          isDestructive: true,
                        );
                        if (!mounted || !ok) return;
                        await app.deleteCourse(c.id);
                      },
                    )),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _importAiSlots({required bool replaceAll}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final themeMap = <String, SubjectColorPreset>{};
    if (!replaceAll) {
      for (final c in widget.appState.courses) {
        themeMap['${c.code}::${c.name}'] = SubjectColorPreset(
          label: '',
          bgHex: c.bg,
          fgHex: c.fg,
          dotHex: c.dot,
        );
      }
    }

    final newCourses = _aiSlots.asMap().entries.map((e) {
      final s = e.value;
      final key = '${s.code}::${s.name}';
      final preset = themeMap.putIfAbsent(
        key,
        () => AppConstants.pastelThemes[
            themeMap.length % AppConstants.pastelThemes.length],
      );
      return Course(
        id: 'cai-$now-${e.key}',
        code: s.code,
        name: s.name,
        dow: s.dow,
        time: s.time,
        room: s.room,
        info: s.info,
        bg: preset.bgHex,
        fg: preset.fgHex,
        dot: preset.dotHex,
      );
    }).toList();

    await widget.appState
        .importCoursesFromSlots(newCourses, replaceAll: replaceAll);
    if (!mounted) return;
    setState(() {
      _aiSlots = [];
      _aiImageBytes = null;
    });
    _toast('นำเข้าตารางเรียน ${newCourses.length} คาบสำเร็จ!');
  }
}

class _ManageCourseCard extends StatefulWidget {
  final Course course;
  final AppState appState;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ManageCourseCard({
    super.key,
    required this.course,
    required this.appState,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_ManageCourseCard> createState() => _ManageCourseCardState();
}

class _ManageCourseCardState extends State<_ManageCourseCard> {
  late final TextEditingController _infoCtrl;
  late final FocusNode _infoFocus;
  Timer? _saveDebounce;

  @override
  void initState() {
    super.initState();
    _infoCtrl = TextEditingController(text: widget.course.info);
    _infoFocus = FocusNode();
    _infoFocus.addListener(() {
      if (!_infoFocus.hasFocus) {
        _saveChannelIfChanged();
      }
    });
  }

  void _saveChannelIfChanged() {
    _saveDebounce?.cancel();
    final trimmed = _infoCtrl.text.trim();
    if (trimmed != widget.course.info) {
      widget.appState.updateCourseInfo(widget.course.id, trimmed);
    }
  }

  @override
  void didUpdateWidget(covariant _ManageCourseCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.course.info != widget.course.info &&
        !_infoFocus.hasFocus &&
        _infoCtrl.text != widget.course.info) {
      _infoCtrl.text = widget.course.info;
    }
  }

  @override
  void dispose() {
    if (_saveDebounce?.isActive ?? false) {
      _saveChannelIfChanged();
    }
    _saveDebounce?.cancel();
    _infoFocus.dispose();
    _infoCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.course;
    return GlassInnerBox(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: ThaiDateUtils.hexToColor(c.bg),
                child: Text(
                  AppConstants.thaiDow[c.dow % 7].substring(0, 1),
                  style: TextStyle(
                    color: ThaiDateUtils.hexToColor(c.fg),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '[${c.code}] ${ThaiDateUtils.formatEnglishSubjectName(c.name, widget.appState.profile.englishSubjectOnly)}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13.5),
                    ),
                    Text(
                      'วัน${AppConstants.thaiDow[c.dow % 7]} ${c.time} • ${c.room}',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: widget.onEdit,
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline,
                    size: 20, color: Color(0xFF8B1230)),
                onPressed: widget.onDelete,
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _infoCtrl,
            focusNode: _infoFocus,
            decoration: InputDecoration(
              prefixText: '📍 ',
              hintText: 'ช่องทางส่งงาน (เช่น กลุ่ม LINE / Teams)',
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onChanged: (_) {
              _saveDebounce?.cancel();
              _saveDebounce = Timer(const Duration(milliseconds: 400), () {
                _saveChannelIfChanged();
              });
            },
            onSubmitted: (_) => _saveChannelIfChanged(),
            onEditingComplete: () {
              _saveChannelIfChanged();
              FocusScope.of(context).unfocus();
            },
          ),
        ],
      ),
    );
  }
}

class _WeeklyTimetableGrid extends StatelessWidget {
  final AppState appState;
  final GlobalKey repaintKey;

  const _WeeklyTimetableGrid({
    required this.appState,
    required this.repaintKey,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = appState.isDark;
    const startHour = 8;
    const endHour = 21;
    const totalHours = endHour - startHour;
    const hourWidth = 64.0;
    const dayColWidth = 76.0;
    const rowHeight = 52.0;
    const dayOrder = [1, 2, 3, 4, 5, 6, 0];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: RepaintBoundary(
        key: repaintKey,
        child: Container(
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF1E293B).withValues(alpha: 0.7)
                : Colors.white.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(14),
          ),
          width: dayColWidth + (totalHours * hourWidth),
          child: Column(
            children: [
              Row(
                children: [
                  const SizedBox(
                    width: dayColWidth,
                    height: 32,
                    child: Center(
                      child: Text('วัน/เวลา',
                          style: TextStyle(
                              fontSize: 10.5, fontWeight: FontWeight.w800)),
                    ),
                  ),
                  ...List.generate(totalHours, (i) {
                    final h = startHour + i;
                    final nextH = h + 1;
                    return SizedBox(
                      width: hourWidth,
                      height: 32,
                      child: Center(
                        child: Text(
                          '${h.toString().padLeft(2, '0')}:00–${nextH.toString().padLeft(2, '0')}:00',
                          style: const TextStyle(
                              fontSize: 8.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    );
                  }),
                ],
              ),
              const Divider(height: 1),
              ...dayOrder.map((dow) {
                final isWeekend = dow == 0 || dow == 6;
                final dayCourses =
                    appState.courses.where((c) => c.dow == dow).toList();
                final rowBg = isWeekend
                    ? (isDark
                        ? const Color(0xFF831843).withValues(alpha: 0.18)
                        : const Color(0xFFFDF2F8).withValues(alpha: 0.85))
                    : Colors.transparent;

                return Container(
                  height: rowHeight,
                  decoration: BoxDecoration(
                    color: rowBg,
                    border: Border(
                      bottom: BorderSide(
                        color: isDark
                            ? const Color(0xFF334155)
                            : const Color(0xFFF1F5F9),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: dayColWidth,
                        child: Center(
                          child: Text(
                            AppConstants.thaiDow[dow],
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color:
                                  isWeekend ? const Color(0xFFBE185D) : null,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Stack(
                          children: [
                            Row(
                              children: List.generate(
                                totalHours,
                                (_) => Container(
                                  width: hourWidth,
                                  decoration: BoxDecoration(
                                    border: Border(
                                      left: BorderSide(
                                        color: isDark
                                            ? const Color(0xFF334155)
                                            : const Color(0xFFF1F5F9),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            ...dayCourses.map((c) {
                              final range =
                                  ThaiDateUtils.parseHourRange(c.time);
                              if (range == null) {
                                return const SizedBox.shrink();
                              }
                              final startMin =
                                  (range.startMinutes - startHour * 60)
                                      .clamp(0, totalHours * 60);
                              final endMin =
                                  (range.endMinutes - startHour * 60)
                                      .clamp(0, totalHours * 60);
                              if (endMin <= startMin) {
                                return const SizedBox.shrink();
                              }
                              final left = (startMin / 60.0) * hourWidth;
                              final width =
                                  ((endMin - startMin) / 60.0) * hourWidth;

                              return Positioned(
                                left: left + 1,
                                top: 3,
                                bottom: 3,
                                width: (width - 2).clamp(24.0, 1000.0),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: ThaiDateUtils.hexToColor(c.bg),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: ThaiDateUtils.hexToColor(c.dot)
                                          .withValues(alpha: 0.5),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        ThaiDateUtils.formatEnglishSubjectName(
                                            c.name,
                                            appState
                                                .profile.englishSubjectOnly),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color:
                                              ThaiDateUtils.hexToColor(c.fg),
                                        ),
                                      ),
                                      Text(
                                        c.room,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w600,
                                          color: ThaiDateUtils.hexToColor(c.fg)
                                              .withValues(alpha: 0.8),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
