import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/app_constants.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../utils/thai_date_utils.dart';
import '../widgets/app_modals.dart';

class TasksTab extends StatefulWidget {
  final AppState appState;

  const TasksTab({super.key, required this.appState});

  @override
  State<TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<TasksTab> {
  final _hwImportCtrl = TextEditingController();
  bool _historyExpanded = false;
  bool _sharingHw = false;
  bool _importingHw = false;
  String? _generatedHwCode;

  @override
  void dispose() {
    _hwImportCtrl.dispose();
    super.dispose();
  }

  Future<void> _shareHomeworkPreset() async {
    final app = widget.appState;
    final nonOverdue = app.activeItems.where((t) {
      final d = ThaiDateUtils.diffDaysFromToday(t.due);
      return d == null || d >= 0;
    }).toList();

    if (nonOverdue.isEmpty) {
      _toast('ไม่มีงานที่ยังไม่เลยกำหนดสำหรับแชร์');
      return;
    }

    setState(() => _sharingHw = true);
    try {
      final rnd = Random.secure();
      String code = '';
      for (var attempt = 0; attempt < 6; attempt++) {
        final num5 = 10000 + rnd.nextInt(90000);
        code = 'HW$num5';
        final exists = await app.syncService.checkHwPresetExists(code);
        if (!exists) break;
      }
      await app.syncService.saveHwPreset(
        code,
        nonOverdue.map((e) => e.toJson()).toList(),
      );
      await Clipboard.setData(ClipboardData(text: code));
      if (!mounted) return;
      setState(() => _generatedHwCode = code);
      _toast('สร้างรหัสแชร์งาน "$code" (${nonOverdue.length} งาน) และคัดลอกแล้ว!');
    } catch (e) {
      if (!mounted) return;
      _toast('แชร์ไม่สำเร็จ: $e');
    } finally {
      if (mounted) setState(() => _sharingHw = false);
    }
  }

  Future<void> _importHomeworkPreset() async {
    if (_importingHw) return;
    final code = _hwImportCtrl.text.trim();
    if (code.length < 5) {
      _toast('กรุณากรอกรหัสแชร์ (เช่น HW12345)');
      return;
    }
    setState(() => _importingHw = true);
    try {
      final rawItems = await widget.appState.syncService.loadHwPreset(code);
      if (!mounted) return;
      if (rawItems == null || rawItems.isEmpty) {
        _toast('ไม่พบรหัสแชร์งาน "$code"');
        return;
      }

      final mode = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('นำเข้างานจากเพื่อน',
              style: TextStyle(fontWeight: FontWeight.w800)),
          content: Text(
              'พบงาน ${rawItems.length} รายการจากรหัส "$code"\nต้องการนำเข้าแบบใด?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('ยกเลิก'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx, 'replace'),
              child: const Text('แทนที่งานค้างทั้งหมด'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'append'),
              child: const Text('+ เพิ่มเฉพาะงานใหม่'),
            ),
          ],
        ),
      );
      if (!mounted || mode == null) return;

      final now = DateTime.now().millisecondsSinceEpoch;
      final parsed = rawItems.asMap().entries.map((e) {
        final t = TaskItem.fromJson(e.value);
        return t.copyWith(id: 'hwimp-$now-${e.key}', readyToSubmit: false);
      }).toList();

      if (mode == 'replace') {
        await widget.appState.replaceActiveTasksFromTxt(parsed);
        if (!mounted) return;
        _toast('แทนที่งานค้างด้วย ${parsed.length} รายการเรียบร้อย!');
      } else {
        final existingKeys = widget.appState.activeItems
            .map((t) => '${t.subject}::${t.task}::${t.due}')
            .toSet();
        final onlyNew = parsed
            .where((t) =>
                !existingKeys.contains('${t.subject}::${t.task}::${t.due}'))
            .toList();
        await widget.appState.addMultipleTasks(onlyNew);
        if (!mounted) return;
        _toast('เพิ่มงานใหม่ ${onlyNew.length} รายการเรียบร้อย!');
      }
      _hwImportCtrl.clear();
    } catch (e) {
      if (!mounted) return;
      _toast('นำเข้าไม่สำเร็จ: $e');
    } finally {
      if (mounted) setState(() => _importingHw = false);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final isDark = app.isDark;
    final theme = app.activeTheme;
    final uniqueCourses = app.getUniqueCoursesByName();
    final tasks = app.filteredSortedTasks;

    final overdue = <TaskItem>[];
    final urgent = <TaskItem>[];
    final later = <TaskItem>[];
    final noDue = <TaskItem>[];

    for (final t in tasks) {
      final d = ThaiDateUtils.diffDaysFromToday(t.due);
      if (d == null) {
        noDue.add(t);
      } else if (d < 0) {
        overdue.add(t);
      } else if (d <= 7) {
        urgent.add(t);
      } else {
        later.add(t);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Undo Banner
        if (app.undoMessage != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    app.undoMessage!,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
                TextButton(
                  onPressed: () => app.undoLastTaskAction(),
                  child: const Text('เลิกทำ',
                      style: TextStyle(
                          color: Color(0xFF38BDF8),
                          fontWeight: FontWeight.w800)),
                ),
                IconButton(
                  icon:
                      const Icon(Icons.close, color: Colors.white54, size: 18),
                  onPressed: () => app.clearUndo(),
                ),
              ],
            ),
          ),

        // Top Action Buttons
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: theme.secondary,
                  foregroundColor: theme.text,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.add_task_rounded),
                label: const Text('+ เพิ่มงาน',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                onPressed: () => showAddEditTaskModal(context, app),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('AI สแกนรูป',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                onPressed: () => showAiHomeworkScannerModal(context, app),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Subject Filter Bar (+ จัดการรายวิชา shortcut)
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _filterChip('ALL', 'ทั้งหมด (${app.activeItems.length})'),
            ...(app.isSubjectFilterExpanded
                    ? uniqueCourses
                    : uniqueCourses.take(4))
                .map((c) => _filterChip(
                      c.name,
                      ThaiDateUtils.formatEnglishSubjectName(
                          c.name, app.profile.englishSubjectOnly),
                    )),
            if (uniqueCourses.length > 4)
              ActionChip(
                label: Text(app.isSubjectFilterExpanded
                    ? 'ย่อรายการ'
                    : '+${uniqueCourses.length - 4} วิชา'),
                onPressed: () => app.toggleSubjectFilterExpanded(),
              ),
            ActionChip(
              avatar: const Icon(Icons.edit_calendar_rounded, size: 15),
              label: const Text('+ จัดการรายวิชา',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              onPressed: () => app.setTab(1),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Grouped Task Sections
        if (tasks.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFE2E8F0)),
            ),
            child: const Column(
              children: [
                Text('🎉', style: TextStyle(fontSize: 36)),
                SizedBox(height: 8),
                Text(
                  'ไม่มีงานค้างในหมวดนี้',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 4),
                Text(
                  'กด "+ เพิ่มงาน" หรือ "AI สแกนรูป" เพื่อเพิ่มรายการใหม่',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          )
        else ...[
          if (overdue.isNotEmpty)
            _buildTaskGroup(
              title: '🚨 งานเลยกำหนดส่ง',
              count: overdue.length,
              color: const Color(0xFF8B1230),
              items: overdue,
              app: app,
            ),
          if (urgent.isNotEmpty)
            _buildTaskGroup(
              title: '⏳ งานด่วน (วันนี้ – 7 วัน)',
              count: urgent.length,
              color: const Color(0xFFD97706),
              items: urgent,
              app: app,
            ),
          if (later.isNotEmpty)
            _buildTaskGroup(
              title: '📅 งานถัดไป (> 7 วัน)',
              count: later.length,
              color: const Color(0xFF2563EB),
              items: later,
              app: app,
            ),
          if (noDue.isNotEmpty)
            _buildTaskGroup(
              title: '📌 ไม่กำหนดวัน',
              count: noDue.length,
              color: const Color(0xFF64748B),
              items: noDue,
              app: app,
            ),
        ],

        const SizedBox(height: 16),

        // HW Share / Import Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: isDark
                    ? const Color(0xFF334155)
                    : const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '🤝 แชร์ / นำเข้างานกับเพื่อน (รหัส HWxxxxx)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: Text(_sharingHw
                          ? 'กำลังสร้าง...'
                          : _generatedHwCode != null
                              ? 'รหัส: $_generatedHwCode'
                              : 'สร้างรหัสแชร์งาน (HW...)'),
                      onPressed: _sharingHw ? null : _shareHomeworkPreset,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _hwImportCtrl,
                      decoration: InputDecoration(
                        hintText: 'กรอกรหัส เช่น HW12345',
                        isDense: true,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _importingHw ? null : _importHomeworkPreset,
                    child: Text(_importingHw ? 'กำลังดึง...' : 'ดึงงาน'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Completed History Drawer
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: isDark
                    ? const Color(0xFF334155)
                    : const Color(0xFFE2E8F0)),
          ),
          child: ExpansionTile(
            initiallyExpanded: _historyExpanded,
            onExpansionChanged: (v) => setState(() => _historyExpanded = v),
            title: Text(
              '✅ ประวัติงานที่ส่งแล้ว (${app.historyItems.length})',
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            children: [
              if (app.historyItems.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('ยังไม่มีประวัติงานที่ส่งแล้ว',
                      style: TextStyle(color: Colors.grey)),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      icon: const Icon(Icons.delete_sweep, size: 18),
                      label: const Text('ล้างประวัติทั้งหมด'),
                      style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF8B1230)),
                      onPressed: () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: 'ล้างประวัติ',
                          message:
                              'ต้องการลบประวัติงานที่ส่งแล้วทั้งหมดหรือไม่?',
                          isDestructive: true,
                        );
                        if (!mounted || !ok) return;
                        await app.clearHistory();
                      },
                    ),
                  ),
                ),
                ...app.historyItems.take(30).map((h) {
                  String completedDateBadge = 'ส่งแล้ว';
                  if (h.completedAt != null && h.completedAt!.isNotEmpty) {
                    final dt = DateTime.tryParse(h.completedAt!);
                    if (dt != null) {
                      completedDateBadge =
                          'ส่ง ${ThaiDateUtils.formatThaiShortDate(ThaiDateUtils.toYMD(dt))}';
                    }
                  }
                  return ListTile(
                    dense: true,
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            ThaiDateUtils.formatEnglishSubjectName(
                                h.subject, app.profile.englishSubjectOnly),
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.lineThrough),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD1FAE5),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            completedDateBadge,
                            style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF065F46)),
                          ),
                        ),
                      ],
                    ),
                    subtitle: Text(h.task),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () => app.restoreFromHistory(h.id),
                          child: const Text('กู้คืน'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline,
                              size: 18, color: Color(0xFF8B1230)),
                          onPressed: () => app.deleteHistoryItem(h.id),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTaskGroup({
    required String title,
    required int count,
    required Color color,
    required List<TaskItem> items,
    required AppState app,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...items.map((t) => _TaskCard(
                task: t,
                appState: app,
                onEdit: () => showAddEditTaskModal(context, app, editTask: t),
              )),
        ],
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final selected = widget.appState.selectedSubjectFilter == key;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      onSelected: (_) => widget.appState.setSubjectFilter(key),
    );
  }
}

class _TaskCard extends StatelessWidget {
  final TaskItem task;
  final AppState appState;
  final VoidCallback onEdit;

  const _TaskCard({
    required this.task,
    required this.appState,
    required this.onEdit,
  });

  Future<void> _openGoogleCalendar(BuildContext context, Course course) async {
    final dueYmd = task.due.isNotEmpty
        ? task.due.replaceAll('-', '')
        : ThaiDateUtils.toYMD(ThaiDateUtils.getTodayDate()).replaceAll('-', '');
    final title = Uri.encodeComponent('[${course.code}] ${task.subject}');
    final details = Uri.encodeComponent(task.task);
    final loc = Uri.encodeComponent(
        course.info.isNotEmpty ? course.info : course.room);
    final url =
        'https://calendar.google.com/calendar/render?action=TEMPLATE&text=$title&dates=${dueYmd}T083000/${dueYmd}T093000&details=$details&location=$loc';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = appState.isDark;
    final course = appState.getCourseByName(task.subject);
    final cat = AppConstants.getCategoryById(task.category);
    final diff = ThaiDateUtils.diffDaysFromToday(task.due);

    String countdownTitle;
    Color tileBg;
    Color tileFg;
    if (diff == null) {
      countdownTitle = 'รอส่ง';
      tileBg = isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9);
      tileFg = isDark ? Colors.white70 : const Color(0xFF475569);
    } else if (diff < 0) {
      countdownTitle = 'เลย ${diff.abs()} วัน';
      tileBg = const Color(0xFFFFE4E6);
      tileFg = const Color(0xFF8B1230);
    } else if (diff == 0) {
      countdownTitle = 'วันนี้!';
      tileBg = const Color(0xFFFEF3C7);
      tileFg = const Color(0xFF92400E);
    } else if (diff == 1) {
      countdownTitle = 'พรุ่งนี้';
      tileBg = const Color(0xFFDBEAFE);
      tileFg = const Color(0xFF1E40AF);
    } else {
      countdownTitle = 'อีก $diff วัน';
      tileBg = isDark
          ? const Color(0xFF1E3A8A).withValues(alpha: 0.4)
          : const Color(0xFFE0F2FE);
      tileFg = isDark ? const Color(0xFF93C5FD) : const Color(0xFF0369A1);
    }

    final courseBg = ThaiDateUtils.hexToColor(course.bg);
    final courseFg = ThaiDateUtils.hexToColor(course.fg);
    final courseDot = ThaiDateUtils.hexToColor(course.dot);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: task.readyToSubmit
              ? const Color(0xFF0F766E)
              : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          width: task.readyToSubmit ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Countdown Tile
          Container(
            width: 64,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              color: tileBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  countdownTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: tileFg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  task.due.isEmpty
                      ? '-'
                      : ThaiDateUtils.formatThaiShortDate(task.due),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: tileFg.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Task Body
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Category Badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: isDark ? cat.darkBg : cat.lightBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: isDark ? cat.darkBorder : cat.lightBorder),
                      ),
                      child: Text(
                        '${cat.icon} ${cat.label}',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? cat.darkText : cat.lightText,
                        ),
                      ),
                    ),
                    // Course Code Pill with Colored Dot
                    if (course.code != 'TASK')
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: courseBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: courseDot,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              course.code,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: courseFg,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  ThaiDateUtils.formatEnglishSubjectName(
                      task.subject, appState.profile.englishSubjectOnly),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  task.task,
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.white70 : const Color(0xFF334155),
                  ),
                ),
                if (course.info.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '📍 ${course.info}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0284C7),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    InkWell(
                      onTap: () => appState.toggleTaskReady(task.id),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: task.readyToSubmit
                              ? const Color(0xFFD1FAE5)
                              : (isDark
                                  ? const Color(0xFF334155)
                                  : const Color(0xFFF1F5F9)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          task.readyToSubmit ? '✓ รอส่ง' : '📦 รอส่ง',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: task.readyToSubmit
                                ? const Color(0xFF065F46)
                                : (isDark
                                    ? Colors.white60
                                    : const Color(0xFF64748B)),
                          ),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => appState.completeTask(task.id),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFCCFBF1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '✓ เสร็จแล้ว',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F766E),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Overflow Menu (Edit, Google Calendar, Delete)
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 20),
            onSelected: (val) async {
              if (val == 'edit') {
                onEdit();
              } else if (val == 'calendar') {
                await _openGoogleCalendar(context, course);
              } else if (val == 'delete') {
                final ok = await showConfirmDialog(
                  context,
                  title: 'ลบงาน',
                  message: 'ต้องการลบงาน "${task.subject}" หรือไม่?',
                  isDestructive: true,
                );
                if (ok) await appState.deleteTask(task.id);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('✏️ แก้ไข')),
              PopupMenuItem(value: 'calendar', child: Text('📅 ปฏิทิน')),
              PopupMenuItem(value: 'delete', child: Text('🗑️ ลบ')),
            ],
          ),
        ],
      ),
    );
  }
}
