import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../constants/app_constants.dart';
import '../services/export_service.dart';
import '../services/firebase_sync_service.dart';
import '../state/app_state.dart';
import '../utils/thai_date_utils.dart';
import '../widgets/app_modals.dart';
import '../widgets/liquid_glass.dart';

class SyncTab extends StatefulWidget {
  final AppState appState;

  const SyncTab({super.key, required this.appState});

  @override
  State<SyncTab> createState() => _SyncTabState();
}

class _SyncTabState extends State<SyncTab> {
  final _customSyncCtrl = TextEditingController();
  final _hwsyncCtrl = TextEditingController();
  final _txtCtrl = TextEditingController();
  bool _isSyncBusy = false;

  @override
  void dispose() {
    _customSyncCtrl.dispose();
    _hwsyncCtrl.dispose();
    _txtCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _exportJsonBackup() async {
    final payload = widget.appState.buildFullBackupPayload();
    final jsonStr = const JsonEncoder.withIndent('  ').convert(payload);
    final dateStr = ThaiDateUtils.toYMD(ThaiDateUtils.getTodayDate());
    await ExportService.shareTextFile(
      filename: 'homework-backup-$dateStr.json',
      content: jsonStr,
      subject: 'Homework List Backup (.json)',
    );
  }

  Future<void> _importJsonBackup() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (!mounted || result == null || result.files.single.path == null) return;
    try {
      final content = await File(result.files.single.path!).readAsString();
      final parsed = jsonDecode(content);
      if (!mounted) return;
      if (parsed is! Map<String, dynamic> ||
          parsed['app'] != AppConstants.backupAppId) {
        _toast('ไฟล์สำรองข้อมูล (.json) ไม่ถูกต้อง');
        return;
      }
      final ok = await showConfirmDialog(
        context,
        title: 'ยืนยันการกู้คืนข้อมูล',
        message: 'การกู้คืนจะเขียนทับข้อมูลปัจจุบันในเครื่องนี้ ยืนยันหรือไม่?',
      );
      if (!mounted || !ok) return;
      await widget.appState.applyStructuredBackupObject(parsed);
      if (!mounted) return;
      _toast('กู้คืนข้อมูลสำเร็จเรียบร้อย!');
    } catch (e) {
      if (!mounted) return;
      _toast('อ่านไฟล์ไม่สำเร็จ: $e');
    }
  }

  Future<void> _importHWSync() async {
    final raw = _hwsyncCtrl.text.trim();
    if (raw.isEmpty) {
      _toast('กรุณาวางรหัส HWSYNC:... ก่อน');
      return;
    }
    try {
      final parsed = ExportService.decodeHWSyncCode(raw);
      final ok = await showConfirmDialog(
        context,
        title: 'ยืนยันนำเข้า HWSYNC',
        message: 'ระบบจะเขียนทับข้อมูลปัจจุบันในเครื่องนี้ ยืนยันหรือไม่?',
      );
      if (!mounted || !ok) return;
      await widget.appState.applyStructuredBackupObject(parsed);
      if (!mounted) return;
      _hwsyncCtrl.clear();
      _toast('ย้ายข้อมูลจาก HWSYNC สำเร็จ!');
    } catch (e) {
      if (!mounted) return;
      _toast('รหัส HWSYNC ไม่ถูกต้อง');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final sync = app.syncService;
    final isDark = app.isDark;
    final theme = app.activeTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sync ID Glass Card
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '☁️ รหัสซิงก์คลาวด์ของคุณ (Sync ID)',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: _cloudBadge(sync.state, sync.statusMessage),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GlassInnerBox(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        sync.syncId,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy_rounded),
                      onPressed: () async {
                        await Clipboard.setData(
                            ClipboardData(text: sync.syncId));
                        if (!mounted) return;
                        _toast('คัดลอกรหัสซิงก์แล้ว!');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: isDark
                        ? Colors.white10
                        : Colors.white.withValues(alpha: 0.78),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(
                      _isSyncBusy ? 'กำลังซิงก์...' : 'ซิงก์ข้อมูลใหม่เดี๋ยวนี้'),
                  onPressed: _isSyncBusy
                      ? null
                      : () async {
                          setState(() => _isSyncBusy = true);
                          try {
                            await sync.connectAndSync();
                          } finally {
                            if (mounted) setState(() => _isSyncBusy = false);
                          }
                        },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Custom Sync ID Connect Glass Card
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '🔗 เชื่อมต่อรหัสซิงก์จากเครื่องอื่น (Web / iOS)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customSyncCtrl,
                      decoration: InputDecoration(
                        hintText: 'วาง Sync ID (อย่างน้อย 6 ตัว)',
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
                    onPressed: _isSyncBusy
                        ? null
                        : () async {
                            setState(() => _isSyncBusy = true);
                            try {
                              final err = await sync
                                  .switchSyncId(_customSyncCtrl.text);
                              if (!mounted) return;
                              if (err != null) {
                                _toast(err);
                              } else {
                                _customSyncCtrl.clear();
                                _toast('เชื่อมต่อรหัส "${sync.syncId}" สำเร็จ!');
                              }
                            } finally {
                              if (mounted) setState(() => _isSyncBusy = false);
                            }
                          },
                    child: Text(_isSyncBusy ? 'รอ...' : 'เชื่อมต่อ',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // JSON Backup Glass Card
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: ExpansionTile(
            title: const Text('💾 สำรอง / กู้คืนข้อมูล (.json)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
            children: [
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('ส่งออก .json'),
                      onPressed: _exportJsonBackup,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.upload_file_rounded),
                      label: const Text('นำเข้า .json'),
                      onPressed: _importJsonBackup,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Advanced Drawer (HWSYNC & .txt)
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: ExpansionTile(
            title: const Text('🛠️ ขั้นสูง (รหัส HWSYNC & ไฟล์ .txt)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
            children: [
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: () async {
                        final code = ExportService.encodeHWSyncCode(
                            app.buildFullBackupPayload());
                        await Clipboard.setData(ClipboardData(text: code));
                        if (!mounted) return;
                        _toast('คัดลอกรหัส HWSYNC แล้ว!');
                      },
                      child: const Text('คัดลอก HWSYNC'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        final code = ExportService.encodeHWSyncCode(
                            app.buildFullBackupPayload());
                        Share.share(code);
                      },
                      child: const Text('แชร์ HWSYNC'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _hwsyncCtrl,
                      decoration: InputDecoration(
                        hintText: 'วางรหัส HWSYNC:...',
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
                    onPressed: _importHWSync,
                    child: const Text('นำเข้า'),
                  ),
                ],
              ),
              const Divider(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final txt =
                            ExportService.generateHomeworkTxt(app.activeItems);
                        await ExportService.shareTextFile(
                          filename: 'homework.txt',
                          content: txt,
                        );
                      },
                      child: const Text('⬇️ ส่งออก .txt'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final result = await FilePicker.platform.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: ['txt'],
                        );
                        if (!mounted ||
                            result == null ||
                            result.files.single.path == null) {
                          return;
                        }
                        try {
                          final raw = await File(result.files.single.path!)
                              .readAsString();
                          final parsed = ExportService.parseHomeworkTxt(raw);
                          if (!mounted) return;
                          if (parsed.isEmpty) {
                            _toast('ไม่พบรายการที่ถูกต้องในไฟล์ .txt');
                            return;
                          }
                          final ok = await showConfirmDialog(
                            context,
                            title: 'ยืนยันการนำเข้าไฟล์ .txt',
                            message:
                                'พบงาน ${parsed.length} รายการ ระบบจะเขียนทับรายการงานค้างปัจจุบัน ยืนยันหรือไม่?',
                            isDestructive: true,
                          );
                          if (!mounted || !ok) return;
                          await app.replaceActiveTasksFromTxt(parsed);
                          if (!mounted) return;
                          _toast(
                              'นำเข้าไฟล์ .txt สำเร็จ ${parsed.length} รายการ!');
                        } catch (e) {
                          if (!mounted) return;
                          _toast('อ่านไฟล์ .txt ไม่สำเร็จ: $e');
                        }
                      },
                      child: const Text('⬆️ นำเข้าไฟล์ .txt'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    _txtCtrl.text =
                        ExportService.generateHomeworkTxt(app.activeItems);
                  },
                  child: const Text('แสดงข้อความ .txt ในกล่องด้านล่าง'),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _txtCtrl,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'วางข้อความรูปแบบ homework.txt ที่นี่',
                  filled: true,
                  fillColor: isDark
                      ? const Color(0xFF0F172A).withValues(alpha: 0.7)
                      : Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    final parsed = ExportService.parseHomeworkTxt(_txtCtrl.text);
                    if (parsed.isEmpty) {
                      _toast('ไม่พบรายการที่ถูกต้องในข้อความ');
                      return;
                    }
                    final ok = await showConfirmDialog(
                      context,
                      title: 'ยืนยันการนำเข้าข้อความ .txt',
                      message:
                          'พบงาน ${parsed.length} รายการ ระบบจะเขียนทับรายการงานค้างปัจจุบัน ยืนยันหรือไม่?',
                      isDestructive: true,
                    );
                    if (!mounted || !ok) return;
                    await app.replaceActiveTasksFromTxt(parsed);
                    if (!mounted) return;
                    _toast('นำเข้า ${parsed.length} รายการจาก .txt สำเร็จ!');
                  },
                  child: const Text('นำเข้าจากข้อความ .txt'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cloudBadge(CloudSyncState state, String msg) {
    Color bg;
    Color fg;
    switch (state) {
      case CloudSyncState.synced:
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF166534);
        break;
      case CloudSyncState.syncing:
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFF92400E);
        break;
      case CloudSyncState.error:
        bg = const Color(0xFFFBE4E8);
        fg = const Color(0xFF8B1230);
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(
        msg,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }
}
