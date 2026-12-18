import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/app_constants.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../utils/thai_date_utils.dart';
import '../widgets/app_modals.dart';
import '../widgets/liquid_glass.dart';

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
    final countByCourse = <String, int>{};
    for (final c in uniqueCourses) {
      countByCourse[c.name] =
          app.activeItems.where((t) => t.subject == c.name).length;
    }
    final sortedCourses = List<Course>.from(uniqueCourses)
      ..sort((a, b) =>
          (countByCourse[b.name] ?? 0).compareTo(countByCourse[a.name] ?? 0));
    final tasks = app.filteredSortedTasks;

    final nonOverdueCount = app.activeItems.where((t) {
      final d = ThaiDateUtils.diffDaysFromToday(t.due);
      return d == null || d >= 0;
    }).length;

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

    final visibleCourses = app.isSubjectFilterExpanded
        ? sortedCourses
        : sortedCourses.take(3).toList();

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

        // Subject Filter Glass Card
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '🗂️ กรองดูตามรายวิชา:',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : const Color(0xFF14213D),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => app.setTab(1),
                    child: Text(
                      '+ จัดการรายวิชา',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? const Color(0xFF5EEAD4)
                            : const Color(0xFF0F766E),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  // "ทั้งหมด" pill
                  _SubjectFilterPill(
                    label: 'ทั้งหมด',
                    count: app.activeItems.length,
                    selected: app.selectedSubjectFilter == 'ALL',
                    bg: theme.primary,
                    fg: theme.text,
                    dotColor: null,
                    isDark: isDark,
                    onTap: () => app.setSubjectFilter('ALL'),
                  ),
                  // Individual colored pastel course pills
                  ...visibleCourses.map((c) {
                    final count = countByCourse[c.name] ?? 0;
                    return _SubjectFilterPill(
                      label: ThaiDateUtils.formatEnglishSubjectName(
                          c.name, app.profile.englishSubjectOnly),
                      count: count,
                      selected: app.selectedSubjectFilter == c.name,
                      bg: ThaiDateUtils.hexToColor(c.bg),
                      fg: ThaiDateUtils.hexToColor(c.fg),
                      dotColor: ThaiDateUtils.hexToColor(c.dot),
                      isDark: isDark,
                      onTap: () => app.setSubjectFilter(c.name),
                    );
                  }),
                  if (sortedCourses.length > 3)
                    GestureDetector(
                      onTap: () => app.toggleSubjectFilterExpanded(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 6),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.1)
                              : Colors.white.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isDark
                                ? Colors.white24
                                : const Color(0xFFCBD5E1),
                          ),
                        ),
                        child: Text(
                          app.isSubjectFilterExpanded ? '−' : '+',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF14213D),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Grouped Task Sections
        if (tasks.isEmpty)
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 16),
            child: const Center(
              child: Column(
                children: [
                  Text('🎉', style: TextStyle(fontSize: 36)),
                  SizedBox(height: 8),
                  Text(
                    'ไม่มีงานค้างในหมวดนี้',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'กดปุ่ม "+ เพิ่มงาน" ด้านล่างขวาเพื่อเพิ่มรายการใหม่',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          )
        else ...[
          if (overdue.isNotEmpty)
            _buildTaskGroup(
              title: 'งานเลยกำหนดส่ง',
              count: overdue.length,
              dotColor: const Color(0xFF8B1230),
              badgeBg: const Color(0xFFFBE4E8),
              badgeFg: const Color(0xFF8B1230),
              items: overdue,
              app: app,
            ),
          if (urgent.isNotEmpty)
            _buildTaskGroup(
              title: 'งานด่วน (วันนี้ – 7 วัน)',
              count: urgent.length,
              dotColor: const Color(0xFFD97706),
              badgeBg: const Color(0xFFFEF3C7),
              badgeFg: const Color(0xFF92400E),
              items: urgent,
              app: app,
            ),
          if (later.isNotEmpty)
            _buildTaskGroup(
              title: 'งานถัดไป (> 7 วัน)',
              count: later.length,
              dotColor: const Color(0xFF2563EB),
              badgeBg: const Color(0xFFDBEAFE),
              badgeFg: const Color(0xFF1E40AF),
              items: later,
              app: app,
            ),
          if (noDue.isNotEmpty)
            _buildTaskGroup(
              title: 'ไม่กำหนดวัน',
              count: noDue.length,
              dotColor: const Color(0xFF6D28D9),
              badgeBg: const Color(0xFFEDE9FE),
              badgeFg: const Color(0xFF5B21B6),
              items: noDue,
              app: app,
            ),
        ],

        const SizedBox(height: 14),

        // Share / Import HW Glass Card
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '📤 แชร์ / นำเข้าการบ้าน (รหัส HW + ตัวเลข 5 หลัก)',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'พร้อมส่งออก $nonOverdueCount รายการ',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF166534),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  Text(
                    'สร้างรหัสแชร์งานค้างที่ยังไม่เลยกำหนดให้เพื่อน เช่น',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isDark ? Colors.white70 : const Color(0xFF475569),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white12
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'HWxxxxx',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'monospace'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: isDark
                        ? const Color(0xFF0F766E).withValues(alpha: 0.18)
                        : const Color(0xFFF0FDFA),
                    foregroundColor: isDark
                        ? const Color(0xFF5EEAD4)
                        : const Color(0xFF0F766E),
                    side: const BorderSide(color: Color(0xFF5EEAD4)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _sharingHw ? null : _shareHomeworkPreset,
                  child: Text(
                    _sharingHw
                        ? 'กำลังสร้างรหัส...'
                        : _generatedHwCode != null
                            ? '✓ คัดลอกรหัสแล้ว: $_generatedHwCode'
                            : '📤 สร้างและคัดลอกรหัสการบ้าน (HW + 5 หลัก)',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 12.5),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _hwImportCtrl,
                      decoration: InputDecoration(
                        hintText: 'วางรหัสการบ้าน เช่น HW12345',
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF0F172A).withValues(alpha: 0.7)
                            : Colors.white,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: isDark
                                  ? Colors.white24
                                  : const Color(0xFFCBD5E1),
                            )),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: theme.text,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: _importingHw ? null : _importHomeworkPreset,
                    child: Text(
                      _importingHw ? 'รอ...' : 'นำเข้า',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Completed History Glass Bar
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            children: [
              InkWell(
                onTap: () =>
                    setState(() => _historyExpanded = !_historyExpanded),
                child: Row(
                  children: [
                    const Flexible(
                      child: Text(
                        '🕒 ประวัติงานที่ส่งเสร็จแล้ว',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${app.historyItems.length}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F766E),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Spacer(),
                    Text(
                      _historyExpanded ? 'ซ่อน ▲' : 'แสดง ▼',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? const Color(0xFF5EEAD4)
                            : const Color(0xFF0F766E),
                      ),
                    ),
                  ],
                ),
              ),
              if (_historyExpanded) ...[
                const Divider(height: 18),
                if (app.historyItems.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('ยังไม่มีประวัติงานที่ส่งแล้ว',
                        style: TextStyle(color: Colors.grey)),
                  )
                else ...[
                  Align(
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
                  ...app.historyItems.take(30).map((h) {
                    String completedDateBadge = 'ส่งแล้ว';
                    if (h.completedAt != null && h.completedAt!.isNotEmpty) {
                      final dt = DateTime.tryParse(h.completedAt!);
                      if (dt != null) {
                        completedDateBadge =
                            'ส่ง ${ThaiDateUtils.formatThaiShortDate(ThaiDateUtils.toYMD(dt))}';
                      }
                    }
                    return GlassInnerBox(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        ThaiDateUtils.formatEnglishSubjectName(
                                            h.subject,
                                            app.profile.englishSubjectOnly),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            decoration:
                                                TextDecoration.lineThrough),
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
                                const SizedBox(height: 2),
                                Text(h.task,
                                    style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                          ),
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
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTaskGroup({
    required String title,
    required int count,
    required Color dotColor,
    required Color badgeBg,
    required Color badgeFg,
    required List<TaskItem> items,
    required AppState app,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: app.isDark ? Colors.white : const Color(0xFF14213D),
                  ),
                ),
                const SizedBox(width: 7),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count งาน',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: badgeFg,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...items.map((t) => RepaintBoundary(
                child: _TaskCard(
                  task: t,
                  appState: app,
                  onEdit: () => showAddEditTaskModal(context, app, editTask: t),
                ),
              )),
        ],
      ),
    );
  }
}

class _SubjectFilterPill extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final Color bg;
  final Color fg;
  final Color? dotColor;
  final bool isDark;
  final VoidCallback onTap;

  const _SubjectFilterPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.bg,
    required this.fg,
    required this.dotColor,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? (isDark ? Colors.white : const Color(0xFF14213D))
                : fg.withValues(alpha: 0.15),
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null) ...[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 230),
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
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
    String countdownSub;
    Color tileBg;
    Color tileFg;
    if (diff == null) {
      countdownTitle = 'ไม่กำหนดวัน';
      countdownSub = '';
      tileBg = const Color(0xFFEDE9FE);
      tileFg = const Color(0xFF5B21B6);
    } else if (diff < 0) {
      countdownTitle = 'เลย ${diff.abs()} วัน';
      countdownSub = ThaiDateUtils.formatThaiShortDate(task.due);
      tileBg = const Color(0xFFFBE4E8);
      tileFg = const Color(0xFF8B1230);
    } else if (diff == 0) {
      countdownTitle = 'วันนี้!';
      countdownSub = ThaiDateUtils.formatThaiShortDate(task.due);
      tileBg = const Color(0xFFFBE4E8);
      tileFg = const Color(0xFF8B1230);
    } else if (diff <= 7) {
      countdownTitle = diff == 1 ? 'พรุ่งนี้' : 'อีก $diff วัน';
      countdownSub = ThaiDateUtils.formatThaiShortDate(task.due);
      tileBg = const Color(0xFFFEF3C7);
      tileFg = const Color(0xFF92400E);
    } else {
      countdownTitle = 'อีก $diff วัน';
      countdownSub = ThaiDateUtils.formatThaiShortDate(task.due);
      tileBg = isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9);
      tileFg = isDark ? Colors.white : const Color(0xFF14213D);
    }

    final courseBg = ThaiDateUtils.hexToColor(course.bg);
    final courseFg = ThaiDateUtils.hexToColor(course.fg);
    final courseDot = ThaiDateUtils.hexToColor(course.dot);

    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      borderColor: task.readyToSubmit
          ? const Color(0xFF0F766E)
          : null,
      borderWidth: task.readyToSubmit ? 1.6 : 1.2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left Countdown Tile
              Container(
                width: 88,
                constraints: const BoxConstraints(minHeight: 54),
                padding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                decoration: BoxDecoration(
                  color: tileBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      countdownTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: countdownSub.isEmpty ? 11.5 : 12,
                        fontWeight: FontWeight.w800,
                        color: tileFg,
                      ),
                    ),
                    if (countdownSub.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        countdownSub,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: tileFg.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 11),

              // Right Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: isDark ? cat.darkBg : cat.lightBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color:
                                    isDark ? cat.darkBorder : cat.lightBorder),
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
                          fontSize: 14.5, fontWeight: FontWeight.w800),
                    ),
                    if (course.info.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        '📍 ${course.info}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Text(
                      task.task,
                      style: TextStyle(
                        fontSize: 13,
                        color:
                            isDark ? Colors.white70 : const Color(0xFF334155),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Bottom-Right Action Row: 📦 รอส่ง, ✓ เสร็จแล้ว, ⋮
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              InkWell(
                onTap: () => appState.toggleTaskReady(task.id),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: task.readyToSubmit
                        ? const Color(0xFFD1FAE5)
                        : (isDark
                            ? const Color(0xFF78350F).withValues(alpha: 0.35)
                            : const Color(0xFFFFFBEB)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: task.readyToSubmit
                          ? const Color(0xFF0F766E)
                          : const Color(0xFFFCD34D),
                    ),
                  ),
                  child: Text(
                    task.readyToSubmit ? '✓ รอส่ง' : '📦 รอส่ง',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: task.readyToSubmit
                          ? const Color(0xFF065F46)
                          : (isDark
                              ? const Color(0xFFFCD34D)
                              : const Color(0xFF92400E)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: () => appState.completeTask(task.id),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF134E4A) : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF0F766E)),
                  ),
                  child: Text(
                    '✓ เสร็จแล้ว',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: isDark
                          ? const Color(0xFF5EEAD4)
                          : const Color(0xFF0F766E),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.1)
                      : Colors.white.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isDark ? Colors.white24 : const Color(0xFFE2E8F0),
                  ),
                ),
                child: PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.more_vert, size: 18),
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
              ),
            ],
          ),
        ],
      ),
    );
  }
}
