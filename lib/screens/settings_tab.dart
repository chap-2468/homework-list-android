import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/app_constants.dart';
import '../services/export_service.dart';
import '../services/notification_service.dart';
import '../state/app_state.dart';
import '../widgets/liquid_glass.dart';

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
    final picked =
        await showTimePicker(context: context, initialTime: initTime);
    if (!mounted || picked == null) return;
    final hhmm =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    if (isMorning) {
      await widget.appState
          .setNotificationTimes(hhmm, widget.appState.profile.nightTime);
    } else {
      await widget.appState
          .setNotificationTimes(widget.appState.profile.morningTime, hhmm);
    }
    if (!mounted) return;
    _toast('บันทึกเวลาแจ้งเตือนเป็น $hhmm น. แล้ว');
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final isDark = app.isDark;
    final activeTheme = app.activeTheme;
    final isTablet = MediaQuery.of(context).size.width > 640;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Title + Subtitle
        Text(
          'ตั้งค่าระบบ การแจ้งเตือน & ธีมสี',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : const Color(0xFF14213D),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'ปรับโหมดมืด เลือกสีธีม ตั้งเวลาแจ้งเตือน และดูวิธีติดตั้งแอปลงมือถือ',
          style: TextStyle(
            fontSize: 12,
            color: isDark ? Colors.white70 : const Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 12),

        // Card 1: โหมดแสดงผล & สีธีม (Matching Screenshot 2)
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '🎨 โหมดแสดงผล & สีธีม',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: activeTheme.soft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: activeTheme.primary.withValues(alpha: 0.6)),
                    ),
                    child: Text(
                      activeTheme.name,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: activeTheme.text,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Inner Box 1: Dark Mode
              GlassInnerBox(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    const Text('🌙', style: TextStyle(fontSize: 18)),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('โหมดมืด (Dark Mode)',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 13.5)),
                          Text('ถนอมสายตาในที่มืด ปรับพื้นหลังเป็นสีเข้ม',
                              style:
                                  TextStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: app.profile.darkMode,
                      onChanged: (v) => app.setDarkMode(v),
                    ),
                  ],
                ),
              ),

              // Inner Box 2: English-only Subject
              GlassInnerBox(
                margin: const EdgeInsets.only(bottom: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2FE),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'abc',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0369A1),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('ย่อชื่อวิชาแสดงเฉพาะภาษาอังกฤษ',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 13.5)),
                          Text('ตัดคำภาษาไทยออกจากชื่อวิชาที่มีทั้งไทยและอังกฤษ',
                              style:
                                  TextStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: app.profile.englishSubjectOnly,
                      onChanged: (v) => app.setEnglishSubjectOnly(v),
                    ),
                  ],
                ),
              ),

              const Text(
                'เลือกสีธีมหลักของแอป (โทน Pastel):',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 10),
              GridView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: isTablet ? 5 : 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  mainAxisExtent: 88,
                ),
                children: AppConstants.appThemes.map((t) {
                  final selected = app.profile.themeId == t.id;
                  return GestureDetector(
                    onTap: () => app.setTheme(t.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 10),
                      decoration: BoxDecoration(
                        color: selected
                            ? t.soft
                            : (isDark
                                ? const Color(0xFF0F172A).withValues(alpha: 0.5)
                                : Colors.white.withValues(alpha: 0.8)),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? (isDark ? Colors.white : const Color(0xFF14213D))
                              : (isDark
                                  ? Colors.white12
                                  : Colors.white.withValues(alpha: 0.95)),
                          width: selected ? 2.0 : 1.0,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: t.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: Colors.white, width: 2),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            t.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: selected
                                  ? t.text
                                  : (isDark
                                      ? Colors.white70
                                      : const Color(0xFF334155)),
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

        // Card 2: Gemini API Key (Matching Screenshot 1)
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      '✨ สแกนการบ้านด้วย AI (Gemini Key)',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                    ),
                  ),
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
                      app.geminiApiKey.isNotEmpty
                          ? 'ใส่ Key แล้ว ✓'
                          : 'ยังไม่ใส่ Key',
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
              const SizedBox(height: 10),
              GlassInnerBox(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '📌 วิธีขอรับ Gemini API Key ฟรี',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                    ),
                    const SizedBox(height: 4),
                    GestureDetector(
                      onTap: () async {
                        final uri =
                            Uri.parse('https://aistudio.google.com/apikey');
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri,
                              mode: LaunchMode.externalApplication);
                        }
                      },
                      child: Text(
                        '1. เปิด Google AI Studio (aistudio.google.com/apikey)',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF2563EB),
                          decoration: TextDecoration.underline,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      '2. กดปุ่ม Create API key แล้วคัดลอกรหัสที่ขึ้นต้นด้วย AIza...',
                      style: TextStyle(fontSize: 12),
                    ),
                    const Text(
                      '3. นำมาวางในช่องด้านล่าง แล้วกดปุ่ม "บันทึก Key"',
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '🚀 วิธีใช้งานเมื่อใส่ Key แล้ว',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      '• กด "+ เพิ่มงาน" → "✨ สแกนจากรูป (AI)" เพื่ออ่านรูปการบ้าน\n• ไปแท็บ "ตารางเรียน" → "✨ สแกนตารางเรียนจากรูป (AI)"',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _geminiCtrl,
                obscureText: _obscureGeminiKey,
                decoration: InputDecoration(
                  hintText: 'วาง AIzaSy... ที่นี่',
                  filled: true,
                  fillColor: isDark
                      ? const Color(0xFF0F172A).withValues(alpha: 0.7)
                      : Colors.white,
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
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF6D28D9),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () async {
                        await app.setGeminiApiKey(_geminiCtrl.text);
                        if (!mounted) return;
                        _toast('บันทึก Gemini API Key แล้ว');
                      },
                      child: const Text('บันทึก Key',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                  if (app.geminiApiKey.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () async {
                        _geminiCtrl.clear();
                        await app.setGeminiApiKey('');
                        if (!mounted) return;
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

        // Card 3: การแจ้งเตือนกำหนดส่งงาน
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      '🔔 การแจ้งเตือนกำหนดส่งงาน',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Android Alarm พร้อม ✓',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF166534),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GlassInnerBox(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('เปิดแจ้งเตือนอัตโนมัติรายวัน',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    Switch.adaptive(
                      value: app.notifPrefs.autoPopup,
                      onChanged: (v) => app.setNotifPrefs(autoPopup: v),
                    ),
                  ],
                ),
              ),
              GlassInnerBox(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('เสียงแจ้งเตือน',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    Switch.adaptive(
                      value: app.notifPrefs.sound,
                      onChanged: (v) => app.setNotifPrefs(sound: v),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.wb_sunny_outlined, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('รอบเช้า: ${app.profile.morningTime}',
                            maxLines: 1),
                      ),
                      onPressed: () => _pickTime(isMorning: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.nightlight_outlined, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('รอบค่ำ: ${app.profile.nightTime}',
                            maxLines: 1),
                      ),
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
                  label: const Text('ทดสอบส่งแจ้งเตือน OS เดี๋ยวนี้'),
                  onPressed: () async {
                    await NotificationService.showTestNotification(
                      activeItems: app.activeItems,
                      playSound: app.notifPrefs.sound,
                    );
                    if (!mounted) return;
                    _toast('ส่งการแจ้งเตือนทดสอบแล้ว!');
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Card 4: Calendar Export + Admin Report
        GlassCard(
          padding: const EdgeInsets.all(16),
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
                  label:
                      const Text('แจ้งปัญหา Admin (คัดลอกข้อมูลเครื่อง + LINE)'),
                  onPressed: () async {
                    final report =
                        'Homework List Android Report\n'
                        'Sync ID: ${app.syncService.syncId}\n'
                        'Cloud: ${app.syncService.statusMessage}\n'
                        'Courses: ${app.courses.length}, Tasks: ${app.activeItems.length}';
                    await Clipboard.setData(ClipboardData(text: report));
                    if (!mounted) return;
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
}
