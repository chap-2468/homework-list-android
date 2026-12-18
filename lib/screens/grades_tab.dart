import 'package:flutter/material.dart';
import '../constants/app_constants.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../utils/thai_date_utils.dart';
import '../widgets/app_modals.dart';
import '../widgets/liquid_glass.dart';

class GradesTab extends StatefulWidget {
  final AppState appState;

  const GradesTab({super.key, required this.appState});

  @override
  State<GradesTab> createState() => _GradesTabState();
}

class _GradesTabState extends State<GradesTab> {
  bool _summaryExpanded = false;

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _showAddCustomSubjectDialog() async {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    double credits = 3;

    try {
      await showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDState) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('➕ เพิ่มวิชาคำนวณเกรด',
                style: TextStyle(fontWeight: FontWeight.w800)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  decoration:
                      const InputDecoration(labelText: 'รหัสวิชา (เช่น ENG101)'),
                ),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'ชื่อวิชา'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<double>(
                  value: credits,
                  decoration: const InputDecoration(labelText: 'หน่วยกิต'),
                  items: [1.0, 1.5, 2.0, 3.0, 4.0, 5.0]
                      .map((c) => DropdownMenuItem(
                          value: c, child: Text('$c หน่วยกิต')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDState(() => credits = v);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('ยกเลิก')),
              FilledButton(
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  await widget.appState.addCustomGradePlan(
                      codeCtrl.text, nameCtrl.text, credits);
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                },
                child: const Text('เพิ่มวิชา'),
              ),
            ],
          ),
        ),
      );
    } finally {
      codeCtrl.dispose();
      nameCtrl.dispose();
    }
  }

  Future<void> _showGradingScaleModal(GradePlan plan) async {
    final ctrls = <String, TextEditingController>{};
    for (final lvl in AppConstants.gradeLevels) {
      ctrls[lvl.key] = TextEditingController(
        text: (plan.scale[lvl.key] ?? lvl.defaultMin).toStringAsFixed(0),
      );
    }

    try {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('⚙️ เกณฑ์ตัดเกรด (คะแนนขั้นต่ำ)',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    ActionChip(
                      label: const Text('มาตรฐาน 80/50',
                          style: TextStyle(fontSize: 11)),
                      onPressed: () {
                        const vals = [80, 75, 70, 65, 60, 55, 50];
                        for (var i = 0;
                            i < AppConstants.gradeLevels.length;
                            i++) {
                          ctrls[AppConstants.gradeLevels[i].key]!.text =
                              '${vals[i]}';
                        }
                      },
                    ),
                    ActionChip(
                      label: const Text('เข้ม 85/55',
                          style: TextStyle(fontSize: 11)),
                      onPressed: () {
                        const vals = [85, 80, 75, 70, 65, 60, 55];
                        for (var i = 0;
                            i < AppConstants.gradeLevels.length;
                            i++) {
                          ctrls[AppConstants.gradeLevels[i].key]!.text =
                              '${vals[i]}';
                        }
                      },
                    ),
                    ActionChip(
                      label: const Text('ผ่อนปรน 75/45',
                          style: TextStyle(fontSize: 11)),
                      onPressed: () {
                        const vals = [75, 70, 65, 60, 55, 50, 45];
                        for (var i = 0;
                            i < AppConstants.gradeLevels.length;
                            i++) {
                          ctrls[AppConstants.gradeLevels[i].key]!.text =
                              '${vals[i]}';
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...AppConstants.gradeLevels.map((lvl) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            child: Text(lvl.label,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 15)),
                          ),
                          Expanded(
                            child: TextField(
                              controller: ctrls[lvl.key],
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                isDense: true,
                                border: OutlineInputBorder(),
                                suffixText: 'คะแนน',
                              ),
                            ),
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('ยกเลิก')),
            FilledButton(
              onPressed: () async {
                for (final lvl in AppConstants.gradeLevels) {
                  plan.scale[lvl.key] =
                      double.tryParse(ctrls[lvl.key]!.text) ?? lvl.defaultMin;
                }
                await widget.appState.updateActiveGradePlan();
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
              },
              child: const Text('บันทึกเกณฑ์'),
            ),
          ],
        ),
      );
    } finally {
      for (final c in ctrls.values) {
        c.dispose();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final isDark = app.isDark;
    final theme = app.activeTheme;
    final gpa = app.overallGpa;
    final totalCredits = app.totalGpaCredits;
    final gpaSubjectsCount =
        app.gradePlans.where((p) => p.includeInGpa && p.credits > 0).length;
    final activePlan = app.activeGradePlan;
    final activeEval =
        activePlan != null ? app.evaluatePlanGrade(activePlan) : null;
    final isTablet = MediaQuery.of(context).size.width > 640;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Header
        Text(
          '🎓 คำนวณเกรด & วางแผนคะแนน',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : const Color(0xFF14213D),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'แยกคะแนนที่ได้จริงกับคาดการณ์ คำนวณคะแนนขั้นต่ำที่ต้องทำเพิ่ม และคาดการณ์ GPA รวม',
          style: TextStyle(
            fontSize: 12,
            color: isDark ? Colors.white70 : const Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 12),

        // Action Buttons Row
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: isDark
                    ? Colors.white.withValues(alpha: 0.1)
                    : Colors.white.withValues(alpha: 0.85),
                foregroundColor: isDark ? Colors.white : const Color(0xFF14213D),
                side: BorderSide(
                  color: isDark ? Colors.white24 : Colors.white,
                ),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24)),
              ),
              icon: const Text('🔄', style: TextStyle(fontSize: 14)),
              label: const Text('ดึงวิชาจากตารางเรียน',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
              onPressed: () async {
                final added = await app.syncCoursesIntoGradesManual();
                if (!mounted) return;
                _toast(added > 0
                    ? 'เพิ่ม $added วิชาจากตารางเรียนแล้ว'
                    : 'รายวิชาตรงกับตารางเรียนล่าสุดแล้ว');
              },
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0F766E),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24)),
              ),
              onPressed: _showAddCustomSubjectDialog,
              child: const Text('+ เพิ่มวิชาคำนวณเอง',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 4 Summary Cards inside GlassCard
        GlassCard(
          padding: const EdgeInsets.all(10),
          child: GridView(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isTablet ? 4 : 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              mainAxisExtent: 98,
            ),
            children: [
              _gradeSummaryCard(
                label: 'GPA คาดการณ์รวม',
                value: gpa.toStringAsFixed(2),
                subtitle: 'คำนวณจาก $gpaSubjectsCount วิชา',
                tint: isDark
                    ? theme.primary.withValues(alpha: 0.16)
                    : theme.soft.withValues(alpha: 0.85),
                valueColor: isDark ? Colors.white : const Color(0xFF14213D),
                isDark: isDark,
              ),
              _gradeSummaryCard(
                label: 'หน่วยกิตรวม (นับเกรด)',
                value: totalCredits % 1 == 0
                    ? totalCredits.toStringAsFixed(0)
                    : totalCredits.toStringAsFixed(1),
                subtitle: 'หน่วยกิต',
                tint: isDark
                    ? const Color(0xFF0F172A).withValues(alpha: 0.6)
                    : Colors.white.withValues(alpha: 0.85),
                valueColor: isDark ? Colors.white : const Color(0xFF14213D),
                isDark: isDark,
              ),
              _gradeSummaryCard(
                label: 'คะแนนในมือ (วิชานี้)',
                value: activeEval != null
                    ? activeEval.actualEarned.toStringAsFixed(
                        activeEval.actualEarned % 1 == 0 ? 0 : 1)
                    : '-',
                subtitle: activeEval != null
                    ? 'จากเต็ม ${activeEval.actualMax.toStringAsFixed(0)} คะแนนที่ออกแล้ว'
                    : '-',
                tint: isDark
                    ? const Color(0xFF064E3B).withValues(alpha: 0.35)
                    : const Color(0xFFDCFCE7).withValues(alpha: 0.85),
                valueColor: isDark
                    ? const Color(0xFF5EEAD4)
                    : const Color(0xFF0F766E),
                isDark: isDark,
              ),
              _gradeSummaryCard(
                label: 'รวมคาดการณ์ (วิชานี้)',
                value: activeEval != null
                    ? activeEval.projectedTotal.toStringAsFixed(
                        activeEval.projectedTotal % 1 == 0 ? 0 : 1)
                    : '-',
                gradeBadge: activeEval?.letter,
                gradeBadgeBg: activeEval?.badgeBg,
                subtitle: activeEval != null
                    ? 'จากสัดส่วนรวม ${activeEval.totalWeight.toStringAsFixed(0)} คะแนน'
                    : '-',
                tint: isDark
                    ? const Color(0xFF312E81).withValues(alpha: 0.35)
                    : const Color(0xFFEEF2FF).withValues(alpha: 0.88),
                valueColor: isDark
                    ? const Color(0xFFA5B4FC)
                    : const Color(0xFF3730A3),
                isDark: isDark,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (app.gradePlans.isEmpty)
          const GlassCard(
            padding: EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Center(
              child: Text(
                'ยังไม่มีรายวิชา กด "ดึงวิชาจากตารางเรียน" หรือ "+ เพิ่มวิชาคำนวณเอง"',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          )
        else ...[
          // Subject Selector & GPA Summary Card (Matching Screenshot 8)
          GlassCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      const Text(
                        'เลือกรายวิชาที่ต้องการคำนวณ:',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                      GestureDetector(
                        onTap: () => setState(
                            () => _summaryExpanded = !_summaryExpanded),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEDE9FE),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            '📊 สรุปเกรด & หน่วยกิตทุกวิชา ${_summaryExpanded ? '▲' : '▼'}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF5B21B6),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_summaryExpanded) ...[
                  const SizedBox(height: 10),
                  ...app.gradePlans.map((p) {
                    final ev = app.evaluatePlanGrade(p);
                    return GlassInnerBox(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '[${p.code}] ${ThaiDateUtils.formatEnglishSubjectName(p.name, app.profile.englishSubjectOnly)} (${p.credits.toStringAsFixed(0)} นก.)',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 12),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: ev.badgeBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${ev.letter} (${ev.projectedTotal.toStringAsFixed(0)})',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 10),
                // Stacked Vertical Course Cards
                ...app.gradePlans.map((p) {
                  final selected = activePlan?.id == p.id;
                  final ev = app.evaluatePlanGrade(p);
                  final bg = ThaiDateUtils.hexToColor(p.bg);
                  final fg = ThaiDateUtils.hexToColor(p.fg);

                  return GestureDetector(
                    onTap: () => app.selectGradePlan(p.id),
                    child: GlassInnerBox(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(11),
                      borderColor: selected
                          ? (isDark ? Colors.white : const Color(0xFF14213D))
                          : null,
                      borderWidth: selected ? 2.0 : 1.0,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: bg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    p.code,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: fg,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  ThaiDateUtils.formatEnglishSubjectName(
                                      p.name, app.profile.englishSubjectOnly),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'ได้จริง ${ev.actualEarned.toStringAsFixed(0)} · คาดการณ์รวม ${ev.projectedTotal.toStringAsFixed(0)} / ${ev.totalWeight.toStringAsFixed(0)} คะแนน',
                                  style: const TextStyle(
                                      fontSize: 11.5, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${p.credits.toStringAsFixed(p.credits % 1 == 0 ? 0 : 1)} นก.',
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: ev.badgeBg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  ev.letter,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (activePlan != null) _buildActivePlanCard(activePlan, app, isDark, isTablet),
        ],
      ],
    );
  }

  Widget _gradeSummaryCard({
    required String label,
    required String value,
    required String subtitle,
    required Color tint,
    required Color valueColor,
    required bool isDark,
    String? gradeBadge,
    Color? gradeBadgeBg,
  }) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.1)
              : Colors.white.withValues(alpha: 0.9),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white70 : const Color(0xFF475569),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: valueColor,
                  height: 1.05,
                ),
              ),
              if (gradeBadge != null && gradeBadgeBg != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: gradeBadgeBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    gradeBadge,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ],
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: isDark ? Colors.white60 : const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivePlanCard(
      GradePlan plan, AppState app, bool isDark, bool isTablet) {
    final ev = app.evaluatePlanGrade(plan);
    final weightRatio = (ev.totalWeight / 100.0).clamp(0.0, 1.0);
    final missingWeight = (100.0 - ev.totalWeight);

    return Column(
      children: [
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(plan.code,
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Colors.grey)),
                        Text(
                          ThaiDateUtils.formatEnglishSubjectName(
                              plan.name, app.profile.englishSubjectOnly),
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: ev.badgeBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${ev.letter} (${ev.projectedTotal.toStringAsFixed(1)})',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Credits, GPA toggle, Scale, Delete
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DropdownButton<double>(
                    value: [1.0, 1.5, 2.0, 3.0, 4.0, 5.0].contains(plan.credits)
                        ? plan.credits
                        : 3.0,
                    items: [1.0, 1.5, 2.0, 3.0, 4.0, 5.0]
                        .map((c) => DropdownMenuItem(
                            value: c, child: Text('$c หน่วยกิต')))
                        .toList(),
                    onChanged: (v) async {
                      if (v != null) {
                        plan.credits = v;
                        await app.updateActiveGradePlan();
                      }
                    },
                  ),
                  FilterChip(
                    label: const Text('นับเข้า GPA'),
                    selected: plan.includeInGpa,
                    onSelected: (v) async {
                      plan.includeInGpa = v;
                      await app.updateActiveGradePlan();
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.tune, size: 16),
                    label: const Text('เกณฑ์ตัดเกรด'),
                    onPressed: () => _showGradingScaleModal(plan),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: Color(0xFF8B1230)),
                    onPressed: () async {
                      final ok = await showConfirmDialog(
                        context,
                        title: 'ลบวิชาคำนวณเกรด',
                        message: 'ต้องการลบ "${plan.name}" หรือไม่?',
                        isDestructive: true,
                      );
                      if (!mounted || !ok) return;
                      await app.deleteActiveGradePlan();
                    },
                  ),
                ],
              ),
              const Divider(height: 20),

              // Weight Progress Bar + Presets
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'สัดส่วนคะแนนรวม: ${ev.totalWeight.toStringAsFixed(0)} / 100',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: ev.totalWeight == 100
                          ? (isDark
                              ? const Color(0xFF5EEAD4)
                              : const Color(0xFF0F766E))
                          : const Color(0xFFD97706),
                    ),
                  ),
                  Text(
                    'ได้แล้ว ${ev.actualEarned.toStringAsFixed(1)} / ${ev.actualMax.toStringAsFixed(0)}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: weightRatio,
                  minHeight: 8,
                  backgroundColor: isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _presetBtn('40 / 30 / 30', [40, 30, 30], plan, app),
                  _presetBtn('50 / 20 / 30', [50, 20, 30], plan, app),
                  _presetBtn('60 / 40', [60, 40], plan, app),
                  if (missingWeight > 0)
                    ActionChip(
                      label: Text(
                        '+ เพิ่มส่วนที่เหลือให้ครบ 100 (+${missingWeight.toStringAsFixed(0)})',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? const Color(0xFF5EEAD4)
                                : const Color(0xFF0F766E)),
                      ),
                      onPressed: () async {
                        plan.components.add(GradeComponent(
                          id: 'gc-${DateTime.now().millisecondsSinceEpoch}',
                          name: 'สอบปลายภาค / ส่วนที่เหลือ',
                          max: missingWeight,
                          score: 0,
                          isActual: false,
                        ));
                        await app.updateActiveGradePlan();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // Component Rows
              ...plan.components.asMap().entries.map((entry) {
                final idx = entry.key;
                final comp = entry.value;
                return _ComponentRow(
                  key: ValueKey(comp.id),
                  comp: comp,
                  onChanged: () => app.updateActiveGradePlan(),
                  onDelete: () async {
                    plan.components.removeAt(idx);
                    await app.updateActiveGradePlan();
                  },
                );
              }),
              const SizedBox(height: 4),
              // Dashed Mint Add Component Button
              CustomPaint(
                painter: _DashedRRectPainter(
                  color: isDark
                      ? const Color(0xFF5EEAD4)
                      : const Color(0xFF0F766E),
                  radius: 14,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: Material(
                    color: isDark
                        ? const Color(0xFF0F766E).withValues(alpha: 0.16)
                        : const Color(0xFFF0FDFA),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        plan.components.add(GradeComponent(
                          id: 'gc-${DateTime.now().millisecondsSinceEpoch}',
                          name: 'คะแนนเพิ่มเติม',
                          max: 10,
                          score: 0,
                          isActual: false,
                        ));
                        await app.updateActiveGradePlan();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Center(
                          child: Text(
                            '+ เพิ่มหมวดคะแนนใหม่',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? const Color(0xFF5EEAD4)
                                  : const Color(0xFF0F766E),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Target Grades Glass Card (Matching Screenshot 7)
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '🎯 เป้าหมายเกรด & คะแนนที่ต้องทำเพิ่ม',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
              ),
              const SizedBox(height: 4),
              Text(
                'คำนวณจากคะแนนที่ได้จริงแล้วเทียบกับคะแนนเต็มของส่วนที่ยังไม่ได้สอบ',
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? Colors.white60 : const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDE9FE),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'เหลือให้เก็บอีก ${ev.remainingMax.toStringAsFixed(0)} คะแนน (จากช่องคาดการณ์)',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF5B21B6),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              GridView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: isTablet ? 4 : 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  mainAxisExtent: 70,
                ),
                children: AppConstants.gradeLevels.map((lvl) {
                  final targetMin = plan.scale[lvl.key] ?? lvl.defaultMin;
                  final need = (targetMin - ev.actualEarned).clamp(0.0, 999.0);
                  final possible = need <= ev.remainingMax;
                  return GlassInnerBox(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 8),
                    borderColor: possible
                        ? lvl.badgeBg.withValues(alpha: 0.45)
                        : Colors.grey.withValues(alpha: 0.25),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${lvl.label} (≥${targetMin.toStringAsFixed(0)})',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: isDark ? lvl.darkText : lvl.lightText),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ev.actualEarned >= targetMin
                              ? 'ถึงแล้ว ✓'
                              : possible
                                  ? 'อีก ${need.toStringAsFixed(need % 1 == 0 ? 0 : 1)} คะแนน'
                                  : 'คะแนนเหลือไม่พอ',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: ev.actualEarned >= targetMin
                                ? (isDark
                                    ? const Color(0xFF5EEAD4)
                                    : const Color(0xFF0F766E))
                                : possible
                                    ? null
                                    : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _presetBtn(
      String label, List<double> weights, GradePlan plan, AppState app) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      onPressed: () async {
        final now = DateTime.now().millisecondsSinceEpoch;
        if (weights.length == 2) {
          plan.components = [
            GradeComponent(
                id: 'gc-$now-1',
                name: 'คะแนนเก็บ / กลางภาค',
                max: weights[0],
                score: 0,
                isActual: true),
            GradeComponent(
                id: 'gc-$now-2',
                name: 'สอบปลายภาค (Final)',
                max: weights[1],
                score: 0,
                isActual: false),
          ];
        } else {
          plan.components = [
            GradeComponent(
                id: 'gc-$now-1',
                name: 'คะแนนเก็บ / การบ้าน',
                max: weights[0],
                score: 0,
                isActual: true),
            GradeComponent(
                id: 'gc-$now-2',
                name: 'สอบกลางภาค (Midterm)',
                max: weights[1],
                score: 0,
                isActual: true),
            GradeComponent(
                id: 'gc-$now-3',
                name: 'สอบปลายภาค (Final)',
                max: weights[2],
                score: 0,
                isActual: false),
          ];
        }
        await app.updateActiveGradePlan();
      },
    );
  }
}

class _ComponentRow extends StatefulWidget {
  final GradeComponent comp;
  final VoidCallback onChanged;
  final VoidCallback onDelete;

  const _ComponentRow({
    super.key,
    required this.comp,
    required this.onChanged,
    required this.onDelete,
  });

  @override
  State<_ComponentRow> createState() => _ComponentRowState();
}

class _ComponentRowState extends State<_ComponentRow> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _maxCtrl;
  late final TextEditingController _scoreCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.comp.name);
    _maxCtrl = TextEditingController(text: widget.comp.max.toStringAsFixed(0));
    _scoreCtrl =
        TextEditingController(text: widget.comp.score.toStringAsFixed(1));
  }

  @override
  void didUpdateWidget(covariant _ComponentRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.comp.id != widget.comp.id) {
      _nameCtrl.text = widget.comp.name;
      _maxCtrl.text = widget.comp.max.toStringAsFixed(0);
      _scoreCtrl.text = widget.comp.score.toStringAsFixed(1);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _maxCtrl.dispose();
    _scoreCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isActual = widget.comp.isActual;
    return GlassInnerBox(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'ชื่อส่วนคะแนน',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (v) {
              widget.comp.name = v;
              widget.onChanged();
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _scoreCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'ได้คะแนน',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) {
                    widget.comp.score = double.tryParse(v) ?? 0;
                    widget.onChanged();
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _maxCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'เต็ม',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) {
                    widget.comp.max = double.tryParse(v) ?? 0;
                    widget.onChanged();
                  },
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () {
                  setState(() => widget.comp.isActual = !isActual);
                  widget.onChanged();
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  decoration: BoxDecoration(
                    color: isActual
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFEDE9FE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isActual ? '✅ ได้จริง' : '🔮 คาดการณ์',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: isActual
                          ? const Color(0xFF166534)
                          : const Color(0xFF5B21B6),
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: widget.onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double radius;

  const _DashedRRectPainter({
    required this.color,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    const dashWidth = 6.0;
    const dashSpace = 4.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = (distance + dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
