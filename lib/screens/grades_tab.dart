import 'package:flutter/material.dart';
import '../constants/app_constants.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../utils/thai_date_utils.dart';
import '../widgets/app_modals.dart';

class GradesTab extends StatefulWidget {
  final AppState appState;

  const GradesTab({super.key, required this.appState});

  @override
  State<GradesTab> createState() => _GradesTabState();
}

class _GradesTabState extends State<GradesTab> {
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
                  initialValue: credits,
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
    final gpa = app.overallGpa;
    final totalCredits = app.totalGpaCredits;
    final activePlan = app.activeGradePlan;
    final activeEval =
        activePlan != null ? app.evaluatePlanGrade(activePlan) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 4 GPA & Subject Summary Cards (Responsive: 2 cols on mobile, 4 cols on tablet; fixed height)
        LayoutBuilder(
          builder: (context, constraints) {
            final isTablet = constraints.maxWidth >= 600;
            return GridView(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: isTablet ? 4 : 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                mainAxisExtent: isTablet ? 76 : 68,
              ),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _gpaCard('GPA คาดการณ์รวม', gpa.toStringAsFixed(2),
                    const Color(0xFF0F766E), isDark),
                _gpaCard('หน่วยกิตรวม (นับเกรด)',
                    totalCredits.toStringAsFixed(1), const Color(0xFF2563EB), isDark),
                _gpaCard(
                    'คะแนนในมือ (วิชานี้)',
                    activeEval != null
                        ? '${activeEval.actualEarned.toStringAsFixed(1)} / ${activeEval.actualMax.toStringAsFixed(0)}'
                        : '-',
                    const Color(0xFFD97706),
                    isDark),
                _gpaCard(
                    'รวมคาดการณ์ (วิชานี้)',
                    activeEval != null
                        ? '${activeEval.projectedTotal.toStringAsFixed(1)} (${activeEval.letter})'
                        : '-',
                    const Color(0xFF7C3AED),
                    isDark),
              ],
            );
          },
        ),
        const SizedBox(height: 12),

        // Toolbar
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              icon: const Icon(Icons.sync, size: 18),
              label: const Text('ดึงวิชาจากตารางเรียน'),
              onPressed: () async {
                final added = await app.syncCoursesIntoGradesManual();
                if (!mounted) return;
                _toast(added > 0
                    ? 'เพิ่ม $added วิชาจากตารางเรียนแล้ว'
                    : 'รายวิชาตรงกับตารางเรียนล่าสุดแล้ว');
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: const Text('+ เพิ่มวิชาเอง'),
              onPressed: _showAddCustomSubjectDialog,
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Collapsible GPA Summary Drawer
        if (app.gradePlans.isNotEmpty) ...[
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
              title: Text(
                '📊 สรุปเกรด & หน่วยกิตทุกวิชา (${app.gradePlans.length} วิชา)',
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
              children: app.gradePlans.map((p) {
                final ev = app.evaluatePlanGrade(p);
                return ListTile(
                  dense: true,
                  onTap: () => app.selectGradePlan(p.id),
                  title: Text(
                    '[${p.code}] ${ThaiDateUtils.formatEnglishSubjectName(p.name, app.profile.englishSubjectOnly)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${p.credits.toStringAsFixed(1)} หน่วยกิต • ${p.includeInGpa ? 'นับเข้า GPA' : 'ไม่นับ GPA'} • รวม ${ev.projectedTotal.toStringAsFixed(1)}',
                  ),
                  trailing: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: ev.badgeBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      ev.letter,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (app.gradePlans.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                'ยังไม่มีรายวิชา กด "ดึงวิชาจากตารางเรียน" หรือ "+ เพิ่มวิชาเอง"',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          )
        else ...[
          // Subject Selector Pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: app.gradePlans.map((p) {
                final selected = activePlan?.id == p.id;
                final ev = app.evaluatePlanGrade(p);
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      '${ThaiDateUtils.formatEnglishSubjectName(p.name, app.profile.englishSubjectOnly)} (${ev.letter})',
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: selected,
                    onSelected: (_) => app.selectGradePlan(p.id),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),

          if (activePlan != null) _buildActivePlanCard(activePlan, app, isDark),
        ],
      ],
    );
  }

  Widget _gpaCard(String label, String val, Color accent, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color:
                isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(val,
              style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w800, color: accent)),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildActivePlanCard(GradePlan plan, AppState app, bool isDark) {
    final ev = app.evaluatePlanGrade(plan);
    final weightRatio = (ev.totalWeight / 100.0).clamp(0.0, 1.0);
    final missingWeight = (100.0 - ev.totalWeight);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color:
                isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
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
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: ev.badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${ev.letter} (${ev.projectedTotal.toStringAsFixed(1)})',
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15),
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
                    .map((c) =>
                        DropdownMenuItem(value: c, child: Text('$c หน่วยกิต')))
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
                icon: const Icon(Icons.delete_outline, color: Color(0xFF8B1230)),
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

          // Weight Progress Bar + Presets (40/30/30, 50/20/30, 60/40)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'สัดส่วนคะแนนรวม: ${ev.totalWeight.toStringAsFixed(0)} / 100',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                  color: ev.totalWeight == 100
                      ? const Color(0xFF0F766E)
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
              backgroundColor:
                  isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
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
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F766E)),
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

          // Component Rows (with ValueKey(comp.id) to prevent stale state reuse)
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
          TextButton.icon(
            icon: const Icon(Icons.add_circle_outline),
            label: const Text('+ เพิ่มช่องคะแนน'),
            onPressed: () async {
              plan.components.add(GradeComponent(
                id: 'gc-${DateTime.now().millisecondsSinceEpoch}',
                name: 'คะแนนเพิ่มเติม',
                max: 10,
                score: 0,
                isActual: false,
              ));
              await app.updateActiveGradePlan();
            },
          ),
          const Divider(height: 20),

          // Target Grades Grid
          const Text(
            '🎯 เป้าหมายคะแนนที่ต้องทำเพิ่มในส่วนที่เหลือ',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final cols = w >= 660 ? 7 : (w >= 400 ? 4 : 3);
              return GridView(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  mainAxisExtent: 68,
                ),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: AppConstants.gradeLevels.map((lvl) {
              final targetMin = plan.scale[lvl.key] ?? lvl.defaultMin;
              final need = (targetMin - ev.actualEarned).clamp(0.0, 999.0);
              final possible = need <= ev.remainingMax;
              return Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: possible
                          ? lvl.badgeBg.withValues(alpha: 0.4)
                          : Colors.grey.withValues(alpha: 0.25)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(lvl.label,
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: isDark ? lvl.darkText : lvl.lightText)),
                    Text(
                      ev.actualEarned >= targetMin
                          ? 'ถึงแล้ว ✓'
                          : possible
                              ? 'อีก ${need.toStringAsFixed(1)}'
                              : 'ไม่พอ',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: ev.actualEarned >= targetMin
                            ? const Color(0xFF0F766E)
                            : possible
                                ? null
                                : Colors.grey,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
              );
            },
          ),
        ],
      ),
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
    final isTablet = MediaQuery.of(context).size.width >= 600;
    final nameField = TextField(
      controller: _nameCtrl,
      style: const TextStyle(fontSize: 13),
      decoration: const InputDecoration(
        labelText: 'ชื่อส่วนคะแนน',
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        border: OutlineInputBorder(),
      ),
      onChanged: (v) {
        widget.comp.name = v;
        widget.onChanged();
      },
    );
    final scoreField = TextField(
      controller: _scoreCtrl,
      style: const TextStyle(fontSize: 13),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(
        labelText: 'ที่ได้ / คาด',
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        border: OutlineInputBorder(),
      ),
      onChanged: (v) {
        widget.comp.score = double.tryParse(v) ?? 0;
        widget.onChanged();
      },
    );
    final maxField = TextField(
      controller: _maxCtrl,
      style: const TextStyle(fontSize: 13),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(
        labelText: 'เต็ม',
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        border: OutlineInputBorder(),
      ),
      onChanged: (v) {
        widget.comp.max = double.tryParse(v) ?? 0;
        widget.onChanged();
      },
    );
    final statusChip = ChoiceChip(
      label: Text(widget.comp.isActual ? 'ได้จริง' : 'คาดการณ์',
          style: const TextStyle(fontSize: 11)),
      visualDensity: VisualDensity.compact,
      selected: widget.comp.isActual,
      onSelected: (v) {
        setState(() => widget.comp.isActual = v);
        widget.onChanged();
      },
    );
    final deleteBtn = IconButton(
      icon: const Icon(Icons.close, size: 18),
      visualDensity: VisualDensity.compact,
      onPressed: widget.onDelete,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: isTablet
            ? Row(
                children: [
                  Expanded(flex: 4, child: nameField),
                  const SizedBox(width: 8),
                  Expanded(flex: 2, child: scoreField),
                  const SizedBox(width: 8),
                  Expanded(flex: 2, child: maxField),
                  const SizedBox(width: 8),
                  statusChip,
                  deleteBtn,
                ],
              )
            : Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: nameField),
                      deleteBtn,
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(child: scoreField),
                      const SizedBox(width: 6),
                      Expanded(child: maxField),
                      const SizedBox(width: 6),
                      statusChip,
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}
