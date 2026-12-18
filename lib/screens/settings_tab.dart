import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/app_constants.dart';
import '../services/export_service.dart';
import '../services/notification_service.dart';
import '../state/app_state.dart';

class SettingsTab extends StatefulWidget {
  final AppState appState;

  const SettingsTab({super.key, required this.appState});

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  late final TextEditingController _geminiCtrl;
  bool _obscureGeminiKey = true;

  @override
  void initState() {
    super.initState();
    _geminiCtrl = TextEditingController(text: widget.appState.geminiApiKey);
  }

  @override
  void dispose() {
    _geminiCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickTime({required bool isMorning}) async {
    final current = isMorning
        ? widget.appState.profile.morningTime
        : widget.appState.profile.nightTime;
    final parts = current.split(':');
    final initTime = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? (isMorning ? 8 : 21),
      minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initTime);
    if (picked == null) return;
    final hhmm =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    if (isMorning) {
      await widget.appState
          .setNotificationTimes(hhmm, widget.appState.profile.nightTime);
    } else {
      await widget.appState
          .setNotificationTimes(widget.appState.profile.morningTime, hhmm);
    }
    _toast('บันทึกเวลาแจ้งเตือนเป็น $hhmm น. แล้ว');
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final isDark = app.isDark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Display Settings Card
        _card(
          isDark: isDark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('🎨 การแสดงผลและธีมสี',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('โหมดกลางคืน (Dark Mode)',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                value: app.profile.darkMode,
                onChanged: (v) => app.setDarkMode(v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('แสดงเฉพาะชื่อวิชาภาษาอังกฤษ',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text(
                    'ตัดคำภาษาไทยออกจากชื่อวิชาที่มีทั้งไทยและอังกฤษ',
                    style: TextStyle(fontSize: 12)),
                value: app.profile.englishSubjectOnly,
                onChanged: (v) => app.setEnglishSubjectOnly(v),
              ),
              const SizedBox(height: 8),
              const Text('เลือกธีมพาสเทล (10 ธีม)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AppConstants.appThemes.map((t) {
                  final selected = app.profile.themeId == t.id;
                  return InkWell(
                    onTap: () => app.setTheme(t.id),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: t.soft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? t.text : t.primary,
                          width: selected ? 2.5 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: t.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            t.name,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: t.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Notification Settings Card
        _card(
          isDark: isDark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('🔔 การแจ้งเตือนระบบ Android (ทำงานแม้ปิดแอป)',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('เปิดแจ้งเตือนอัตโนมัติรายวัน',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                value: app.notifPrefs.autoPopup,
                onChanged: (v) => app.setNotifPrefs(autoPopup: v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('เสียงแจ้งเตือน',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                value: app.notifPrefs.sound,
                onChanged: (v) => app.setNotifPrefs(sound: v),
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.wb_sunny_outlined, size: 18),
                      label: Text('รอบเช้า: ${app.profile.morningTime}'),
                      onPressed: () => _pickTime(isMorning: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.nightlight_outlined, size: 18),
                      label: Text('รอบค่ำ: ${app.profile.nightTime}'),
                      onPressed: () => _pickTime(isMorning: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  icon: const Icon(Icons.notifications_active_rounded),
                  label: const Text('ทดสอบส่งแจ้งเตือนเดี๋ยวนี้'),
                  onPressed: () async {
                    await NotificationService.showTestNotification(
                      activeItems: app.activeItems,
                      playSound: app.notifPrefs.sound,
                    );
                    _toast('ส่งการแจ้งเตือนทดสอบแล้ว!');
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Gemini API Key Card
        _card(
          isDark: isDark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('✨ Gemini API Key (สำหรับสแกนรูป AI)',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: app.geminiApiKey.isNotEmpty
                          ? const Color(0xFFDCFCE7)
                          : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      app.geminiApiKey.isNotEmpty ? 'ตั้งค่าแล้ว ✓' : 'ยังไม่ใส่',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: app.geminiApiKey.isNotEmpty
                            ? const Color(0xFF166534)
                            : const Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _geminiCtrl,
                obscureText: _obscureGeminiKey,
                decoration: InputDecoration(
                  hintText: 'วาง AIzaSy... ที่นี่',
                  isDense: true,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  suffixIcon: IconButton(
                    icon: Icon(_obscureGeminiKey
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                    onPressed: () =>
                        setState(() => _obscureGeminiKey = !_obscureGeminiKey),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () async {
                        await app.setGeminiApiKey(_geminiCtrl.text);
                        _toast('บันทึก Gemini API Key แล้ว');
                      },
                      child: const Text('บันทึก Key'),
                    ),
                  ),
                  if (app.geminiApiKey.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () async {
                        _geminiCtrl.clear();
                        await app.setGeminiApiKey('');
                        _toast('ลบ Gemini API Key แล้ว');
                      },
                      child: const Text('ลบ Key'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Calendar Export + Admin Report
        _card(
          isDark: isDark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('📅 ปฏิทิน & ช่วยเหลือ',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_month),
                  label: const Text('ส่งออกตารางเรียนและการบ้าน (.ics)'),
                  onPressed: () async {
                    if (app.courses.isEmpty && app.activeItems.isEmpty) {
                      _toast('ยังไม่มีข้อมูลสำหรับส่งออก');
                      return;
                    }
                    final ics = ExportService.buildICSContent(
                      courses: app.courses,
                      activeItems: app.activeItems,
                    );
                    await ExportService.shareTextFile(
                      filename: 'Homework-List-Calendar.ics',
                      content: ics,
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.support_agent_rounded),
                  label: const Text('แจ้งปัญหา Admin (คัดลอกข้อมูลเครื่อง + LINE)'),
                  onPressed: () async {
                    final report =
                        'Homework List Android Report\n'
                        'Sync ID: ${app.syncService.syncId}\n'
                        'Cloud: ${app.syncService.statusMessage}\n'
                        'Courses: ${app.courses.length}, Tasks: ${app.activeItems.length}';
                    await Clipboard.setData(ClipboardData(text: report));
                    _toast('คัดลอกข้อมูลวินิจฉัยแล้ว กำลังเปิดแชท Admin...');
                    final uri = Uri.parse(AppConstants.adminChatUrl);
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri,
                          mode: LaunchMode.externalApplication);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _card({required bool isDark, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color:
                isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: child,
    );
  }
}
