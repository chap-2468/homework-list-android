import 'package:flutter/material.dart';
import '../services/firebase_sync_service.dart';
import '../state/app_state.dart';
import '../utils/thai_date_utils.dart';

class HeaderAndSummary extends StatelessWidget {
  final AppState appState;
  final bool showSummaryCards;
  final VoidCallback onSyncPillTap;
  final VoidCallback onOnlinePillTap;
  final VoidCallback onBellTap;

  const HeaderAndSummary({
    super.key,
    required this.appState,
    this.showSummaryCards = true,
    required this.onSyncPillTap,
    required this.onOnlinePillTap,
    required this.onBellTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = appState.activeTheme;
    final isDark = appState.isDark;
    final todayStr = ThaiDateUtils.formatThaiHeaderDate(DateTime.now());
    final urgentBadge = appState.overdueOrSoonCount;

    return Column(
      children: [
        // Pastel Gradient Header
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [
                      theme.secondary.withValues(alpha: 0.35),
                      theme.primary.withValues(alpha: 0.22),
                    ]
                  : [theme.primary, theme.secondary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: theme.primary.withValues(alpha: isDark ? 0.15 : 0.32),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/icon/icon-192.png',
                      width: 34,
                      height: 34,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.assignment_turned_in_rounded,
                        size: 32,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Homework List',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : theme.text,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          todayStr,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.white70
                                : theme.subtext.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Bell Notification Settings Button
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Material(
                        color: Colors.white.withValues(alpha: isDark ? 0.15 : 0.85),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onBellTap,
                          child: Padding(
                            padding: const EdgeInsets.all(9),
                            child: Icon(
                              Icons.notifications_active_rounded,
                              size: 20,
                              color: isDark ? Colors.white : theme.text,
                            ),
                          ),
                        ),
                      ),
                      if (urgentBadge > 0)
                        Positioned(
                          right: -2,
                          top: -2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFF8B1230),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.white, width: 1.5),
                            ),
                            child: Text(
                              '$urgentBadge',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Status Pills Row
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _buildSyncPill(context),
                  _buildOnlinePill(context),
                ],
              ),
            ],
          ),
        ),
        if (showSummaryCards) ...[
          const SizedBox(height: 12),
          // 4 Summary Cards (Shown ONLY on Tab 1: รายการงาน; fixed compact height)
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
              _SummaryCard(
                label: 'งานค้างทั้งหมด',
                value: '${appState.totalActiveCount}',
                icon: '📚',
                accentColor: const Color(0xFF2563EB),
                isDark: isDark,
              ),
              _SummaryCard(
                label: 'งานด่วน (ใน 7 วัน)',
                value: '${appState.urgent7DaysCount}',
                icon: '⏳',
                accentColor: const Color(0xFFD97706),
                isDark: isDark,
              ),
              _SummaryCard(
                label: 'เลยกำหนด / วันนี้-พรุ่งนี้',
                value: '${appState.overdueOrSoonCount}',
                icon: '🔥',
                accentColor: const Color(0xFF8B1230),
                isDark: isDark,
              ),
                _SummaryCard(
                  label: 'ส่งเสร็จแล้ว',
                  value: '${appState.completedCount}',
                  icon: '✅',
                  accentColor: const Color(0xFF0F766E),
                  isDark: isDark,
                ),
              ],
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildSyncPill(BuildContext context) {
    final sync = appState.syncService;
    String icon;
    String label;
    Color textColor;
    switch (sync.state) {
      case CloudSyncState.synced:
        icon = '☁️';
        label = 'ซิงก์แล้ว (${sync.syncId})';
        textColor = const Color(0xFF115E59);
        break;
      case CloudSyncState.syncing:
        icon = '⏳';
        label = 'กำลังซิงก์...';
        textColor = const Color(0xFF92400E);
        break;
      case CloudSyncState.error:
        icon = '⚠️';
        label = sync.statusMessage;
        textColor = const Color(0xFF8B1230);
        break;
    }

    return InkWell(
      onTap: onSyncPillTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 4,
            )
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(icon, style: const TextStyle(fontSize: 12)),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOnlinePill(BuildContext context) {
    final total = appState.syncService.presenceCounts.total;
    return InkWell(
      onTap: onOnlinePillTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 4,
            )
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: Color(0xFF10B981),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              'ออนไลน์ $total คน',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF065F46),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final String icon;
  final Color accentColor;
  final bool isDark;

  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? const Color(0xFF334155)
              : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: isDark ? 0.2 : 0.1),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(icon, style: const TextStyle(fontSize: 18)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? const Color(0xFF94A3B8)
                          : const Color(0xFF64748B),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
