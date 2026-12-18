import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../constants/app_constants.dart';
import '../models/app_models.dart';
import '../services/export_service.dart';
import '../services/notification_service.dart';
import '../state/app_state.dart';
import '../utils/thai_date_utils.dart';

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'ยืนยัน',
  bool isDestructive = false,
}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('ยกเลิก'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: isDestructive ? const Color(0xFF8B1230) : null,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return res == true;
}

void showOnlineUsersModal(BuildContext context, AppState appState) {
  final counts = appState.syncService.presenceCounts;
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Row(
        children: [
          Icon(Icons.circle, color: Color(0xFF10B981), size: 12),
          SizedBox(width: 8),
          Text('ผู้ใช้งานออนไลน์ขณะนี้',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _onlineRow('🌐 ออนไลน์ทั้งหมด', '${counts.total} คน', bold: true),
          const Divider(height: 18),
          _onlineRow('💻 คอมพิวเตอร์ / โน้ตบุ๊ก', '${counts.pc} คน'),
          const SizedBox(height: 8),
          _onlineRow('📱 มือถือ (อุปกรณ์นี้)', '${counts.mobile} คน'),
          const SizedBox(height: 8),
          _onlineRow('📲 แท็บเล็ต / iPad', '${counts.tablet} คน'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('ปิด'),
        ),
      ],
    ),
  );
}

Widget _onlineRow(String label, String val, {bool bold = false}) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label,
          style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              fontSize: 14)),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          val,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xFF065F46),
            fontSize: 13,
          ),
        ),
      ),
    ],
  );
}

Future<void> showNotificationSettingsModal(
    BuildContext context, AppState appState) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => AnimatedBuilder(
      animation: appState,
      builder: (ctx, _) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              '🔔 ตั้งค่าแจ้งเตือน & ทดสอบ',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('เปิดแจ้งเตือนอัตโนมัติรายวัน',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              value: appState.notifPrefs.autoPopup,
              onChanged: (v) => appState.setNotifPrefs(autoPopup: v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('เสียงแจ้งเตือน',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              value: appState.notifPrefs.sound,
              onChanged: (v) => appState.setNotifPrefs(sound: v),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.wb_sunny_outlined, size: 18),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('รอบเช้า: ${appState.profile.morningTime}',
                          maxLines: 1),
                    ),
                    onPressed: () async {
                      final parts = appState.profile.morningTime.split(':');
                      final picked = await showTimePicker(
                        context: ctx,
                        initialTime: TimeOfDay(
                          hour: int.tryParse(parts[0]) ?? 8,
                          minute:
                              parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
                        ),
                      );
                      if (!ctx.mounted || picked == null) return;
                      final hhmm =
                          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                      await appState.setNotificationTimes(
                          hhmm, appState.profile.nightTime);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.nightlight_outlined, size: 18),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('รอบค่ำ: ${appState.profile.nightTime}',
                          maxLines: 1),
                    ),
                    onPressed: () async {
                      final parts = appState.profile.nightTime.split(':');
                      final picked = await showTimePicker(
                        context: ctx,
                        initialTime: TimeOfDay(
                          hour: int.tryParse(parts[0]) ?? 21,
                          minute:
                              parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
                        ),
                      );
                      if (!ctx.mounted || picked == null) return;
                      final hhmm =
                          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                      await appState.setNotificationTimes(
                          appState.profile.morningTime, hhmm);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.list_alt_rounded, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('ดูสรุปงานด่วน', maxLines: 1),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      showNotificationCenterModal(context, appState);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.notifications_active, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('ทดสอบแจ้งเตือน OS', maxLines: 1),
                    ),
                    onPressed: () async {
                      await NotificationService.showTestNotification(
                        activeItems: appState.activeItems,
                        playSound: appState.notifPrefs.sound,
                      );
                      if (!ctx.mounted) return;
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                            content: Text('ส่งการแจ้งเตือนทดสอบแล้ว!')),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

void showNotificationCenterModal(BuildContext context, AppState appState) {
  final overdue = <TaskItem>[];
  final today = <TaskItem>[];
  final tomorrow = <TaskItem>[];
  final upcoming = <TaskItem>[];

  for (final t in appState.filteredSortedTasks) {
    final d = ThaiDateUtils.diffDaysFromToday(t.due);
    if (d == null) continue;
    if (d < 0) {
      overdue.add(t);
    } else if (d == 0) {
      today.add(t);
    } else if (d == 1) {
      tomorrow.add(t);
    } else if (d <= 7) {
      upcoming.add(t);
    }
  }

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      maxChildSize: 0.9,
      builder: (_, scrollCtrl) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        child: ListView(
          controller: scrollCtrl,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              '🔔 สรุปแจ้งเตือนกำหนดส่งงาน',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (overdue.isEmpty &&
                today.isEmpty &&
                tomorrow.isEmpty &&
                upcoming.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text(
                    'ไม่มีงานด่วนใน 7 วันข้างหน้า 🎉',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            if (overdue.isNotEmpty)
              _notifSection('🔥 เลยกำหนดส่ง (${overdue.length})', overdue,
                  const Color(0xFF8B1230), appState, ctx),
            if (today.isNotEmpty)
              _notifSection('⏰ ส่งวันนี้ (${today.length})', today,
                  const Color(0xFFD97706), appState, ctx),
            if (tomorrow.isNotEmpty)
              _notifSection('📅 ส่งพรุ่งนี้ (${tomorrow.length})', tomorrow,
                  const Color(0xFF2563EB), appState, ctx),
            if (upcoming.isNotEmpty)
              _notifSection('📌 ภายใน 7 วัน (${upcoming.length})', upcoming,
                  const Color(0xFF0F766E), appState, ctx),
          ],
        ),
      ),
    ),
  );
}

Widget _notifSection(
  String title,
  List<TaskItem> items,
  Color color,
  AppState appState,
  BuildContext ctx,
) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w800, color: color),
        ),
        const SizedBox(height: 6),
        ...items.map((t) => Card(
              margin: const EdgeInsets.only(bottom: 6),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              child: ListTile(
                dense: true,
                title: Text(
                  ThaiDateUtils.formatEnglishSubjectName(
                      t.subject, appState.profile.englishSubjectOnly),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                    '${t.task} (${ThaiDateUtils.formatThaiShortDate(t.due)})'),
                trailing: IconButton(
                  icon: const Icon(Icons.check_circle_outline,
                      color: Color(0xFF0F766E)),
                  onPressed: () {
                    appState.completeTask(t.id);
                    Navigator.pop(ctx);
                  },
                ),
              ),
            )),
      ],
    ),
  );
}

Future<void> showAddEditTaskModal(
  BuildContext context,
  AppState appState, {
  TaskItem? editTask,
}) async {
  final uniqueCourses = appState.getUniqueCoursesByName();
  final subjectNames = uniqueCourses.map((c) => c.name).toList();
  if (editTask != null &&
      editTask.subject.isNotEmpty &&
      !subjectNames.contains(editTask.subject)) {
    subjectNames.add(editTask.subject);
  }

  String selectedSubject = editTask?.subject ??
      (subjectNames.isNotEmpty ? subjectNames.first : '');
  bool useCustomSubject = subjectNames.isEmpty;
  final customSubjectCtrl = TextEditingController(
      text: useCustomSubject ? (editTask?.subject ?? '') : '');
  String selectedCat = editTask?.category ?? 'homework';
  String dueYMD = editTask?.due ??
      (editTask == null && selectedSubject.isNotEmpty
          ? appState.getNextClassDateYMD(selectedSubject)
          : '');
  final taskCtrl = TextEditingController(text: editTask?.task ?? '');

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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        editTask == null
                            ? '➕ เพิ่มงานใหม่'
                            : '✏️ แก้ไขรายละเอียดงาน',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (editTask == null)
                      FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFEDE9FE),
                          foregroundColor: const Color(0xFF5B21B6),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          showAiHomeworkScannerModal(context, appState);
                        },
                        child: const Text(
                          '✨ สแกนจากรูป (AI)',
                          style: TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Subject Selector
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('รายวิชา',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13)),
                    if (subjectNames.isNotEmpty)
                      TextButton(
                        onPressed: () => setModalState(
                            () => useCustomSubject = !useCustomSubject),
                        child: Text(
                          useCustomSubject
                              ? 'เลือกจากตารางเรียน'
                              : '+ พิมพ์ชื่อวิชาเอง',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
                if (!useCustomSubject && subjectNames.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: subjectNames.contains(selectedSubject)
                        ? selectedSubject
                        : subjectNames.first,
                    isExpanded: true,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                    ),
                    items: subjectNames
                        .map((name) => DropdownMenuItem(
                              value: name,
                              child: Text(
                                ThaiDateUtils.formatEnglishSubjectName(
                                    name, appState.profile.englishSubjectOnly),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setModalState(() {
                          selectedSubject = val;
                          if (editTask == null) {
                            final nextDue = appState.getNextClassDateYMD(val);
                            if (nextDue.isNotEmpty) dueYMD = nextDue;
                          }
                        });
                      }
                    },
                  )
                else
                  TextField(
                    controller: customSubjectCtrl,
                    decoration: InputDecoration(
                      hintText: 'เช่น Calculus 1 หรือ วิชาทั่วไป',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),

                const SizedBox(height: 12),
                const Text('ประเภทงาน',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: AppConstants.taskCategories.map((cat) {
                    final active = selectedCat == cat.id;
                    return ChoiceChip(
                      label: Text('${cat.icon} ${cat.label}'),
                      selected: active,
                      onSelected: (_) =>
                          setModalState(() => selectedCat = cat.id),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 12),
                const Text('กำหนดส่ง',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(
                          dueYMD.isEmpty
                              ? 'ยังไม่กำหนดวันส่ง'
                              : ThaiDateUtils.formatThaiShortDate(dueYMD),
                        ),
                        onPressed: () async {
                          final initDate =
                              ThaiDateUtils.parseYMD(dueYMD) ?? DateTime.now();
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: initDate,
                            firstDate: DateTime(2024),
                            lastDate: DateTime(2032),
                          );
                          if (!ctx.mounted || picked == null) return;
                          setModalState(
                              () => dueYMD = ThaiDateUtils.toYMD(picked));
                        },
                      ),
                    ),
                    if (dueYMD.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => setModalState(() => dueYMD = ''),
                        child: const Text('ไม่กำหนดวัน'),
                      ),
                    ],
                  ],
                ),

                const SizedBox(height: 12),
                TextField(
                  controller: taskCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'รายละเอียดงาน / การบ้าน',
                    hintText: 'เช่น ทำแบบฝึกหัดบทที่ 3 หน้า 45',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: () async {
                      final subj = useCustomSubject
                          ? customSubjectCtrl.text.trim()
                          : selectedSubject.trim();
                      final desc = taskCtrl.text.trim();
                      if (subj.isEmpty || desc.isEmpty) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                              content:
                                  Text('กรุณากรอกชื่อวิชาและรายละเอียดงาน')),
                        );
                        return;
                      }
                      await appState.addOrUpdateTask(
                        id: editTask?.id,
                        subject: subj,
                        due: dueYMD,
                        task: desc,
                        category: selectedCat,
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                    },
                    child: Text(editTask == null ? 'บันทึกงาน' : 'อัปเดตงาน'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  } finally {
    customSubjectCtrl.dispose();
    taskCtrl.dispose();
  }
}

Future<void> showAiHomeworkScannerModal(
    BuildContext context, AppState appState) async {
  if (appState.geminiApiKey.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('กรุณาใส่ Gemini API Key ในแท็บ "ตั้งค่า" ก่อนใช้งาน')),
    );
    return;
  }

  Uint8List? imageBytes;
  String mimeType = 'image/jpeg';
  bool loading = false;
  String? errorMsg;
  List<AiExtractedTask> extracted = [];

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        builder: (_, scrollCtrl) => Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          child: ListView(
            controller: scrollCtrl,
            children: [
              const Text(
                '✨ AI สแกนรูปการบ้าน (Gemini Vision)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.photo_library_rounded),
                      label: const Text('เลือกรูปจากเครื่อง'),
                      onPressed: () async {
                        final picker = ImagePicker();
                        final file =
                            await picker.pickImage(source: ImageSource.gallery);
                        if (!ctx.mounted || file == null) return;
                        final bytes = await file.readAsBytes();
                        if (!ctx.mounted) return;
                        setModalState(() {
                          imageBytes = bytes;
                          mimeType = file.path.toLowerCase().endsWith('.png')
                              ? 'image/png'
                              : 'image/jpeg';
                          errorMsg = null;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.camera_alt_rounded),
                      label: const Text('ถ่ายรูป'),
                      onPressed: () async {
                        final picker = ImagePicker();
                        final file =
                            await picker.pickImage(source: ImageSource.camera);
                        if (!ctx.mounted || file == null) return;
                        final bytes = await file.readAsBytes();
                        if (!ctx.mounted) return;
                        setModalState(() {
                          imageBytes = bytes;
                          mimeType = 'image/jpeg';
                          errorMsg = null;
                        });
                      },
                    ),
                  ),
                ],
              ),
              if (imageBytes != null) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child:
                      Image.memory(imageBytes!, height: 160, fit: BoxFit.cover),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  icon: const Icon(Icons.auto_awesome),
                  label:
                      Text(loading ? 'กำลังวิเคราะห์...' : 'ให้ AI อ่านการบ้าน'),
                  onPressed: loading
                      ? null
                      : () async {
                          setModalState(() {
                            loading = true;
                            errorMsg = null;
                          });
                          try {
                            final res = await ExportService.scanHomeworkImage(
                              apiKey: appState.geminiApiKey,
                              imageBytes: imageBytes!,
                              mimeType: mimeType,
                              uniqueCourses: appState.getUniqueCoursesByName(),
                              allCourses: appState.courses,
                            );
                            if (!ctx.mounted) return;
                            setModalState(() => extracted = res);
                          } catch (e) {
                            if (!ctx.mounted) return;
                            setModalState(() => errorMsg = e.toString());
                          } finally {
                            if (ctx.mounted) {
                              setModalState(() => loading = false);
                            }
                          }
                        },
                ),
              ],
              if (errorMsg != null) ...[
                const SizedBox(height: 10),
                Text('⚠️ $errorMsg',
                    style: const TextStyle(
                        color: Color(0xFF8B1230), fontWeight: FontWeight.w700)),
              ],
              if (extracted.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('พบ ${extracted.length} รายการ:',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                ...extracted.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final t = entry.value;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${t.subject} • ${t.category}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800)),
                              IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () => setModalState(
                                    () => extracted.removeAt(idx)),
                              ),
                            ],
                          ),
                          Text(t.task),
                          Text(
                            t.due.isEmpty
                                ? 'ยังไม่กำหนดวัน'
                                : 'ส่ง ${ThaiDateUtils.formatThaiShortDate(t.due)}',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () async {
                    final now = DateTime.now().millisecondsSinceEpoch;
                    final items = extracted
                        .asMap()
                        .entries
                        .map((e) => TaskItem(
                              id: 'ai-$now-${e.key}',
                              due: e.value.due,
                              subject: e.value.subject,
                              task: e.value.task,
                              category: e.value.category,
                            ))
                        .toList();
                    await appState.addMultipleTasks(items);
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                  },
                  child: Text('✓ เพิ่มทั้งหมด (${extracted.length} รายการ)'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
