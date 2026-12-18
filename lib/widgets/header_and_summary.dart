import 'dart:ui';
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
    final notifOn = appState.notifPrefs.autoPopup;
    final isTablet = MediaQuery.of(context).size.width > 640;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Seamless Top Gradient Header (fades smoothly into canvas)
        Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.of(context).padding.top + 10,
            16,
            12,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? [
                      theme.primary.withValues(alpha: 0.25),
                      Colors.transparent,
                    ]
                  : [
                      theme.primary.withValues(alpha: 0.65),
                      theme.primary.withValues(alpha: 0.0),
                    ],
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Row 1: Homework List + Sync Pill
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        'Homework List',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF14213D),
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(child: _buildSyncPill()),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Row 2: Online Pill
                  _buildOnlinePill(),
                  const SizedBox(height: 6),

                  // Row 3: Thai Buddhist Date
                  Text(
                    todayStr,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? Colors.white70
                          : theme.subtext.withValues(alpha: 0.92),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Row 4: Notification Settings Pill Button
                  _FrostedHeaderPill(
                    onTap: onBellTap,
                    isDark: isDark,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          notifOn
                              ? '🔔 แจ้งเตือนเปิดอยู่'
                              : '🔔 ตั้งค่าแจ้งเตือน',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF14213D),
                          ),
                        ),
                        if (urgentBadge > 0) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFF8B1230),
                              borderRadius: BorderRadius.circular(10),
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
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // 2x2 Frosted Summary Cards (ONLY on Tab 1: รายการงาน)
        if (showSummaryCards)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: GridView(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: isTablet ? 4 : 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    mainAxisExtent: isTablet ? 84 : 82,
                  ),
                  children: [
                    _FrostedSummaryCard(
                      label: 'งานค้างทั้งหมด',
                      value: '${appState.totalActiveCount}',
                      icon: '📚',
                      valueColor:
                          isDark ? Colors.white : const Color(0xFF14213D),
                      iconBg: isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.white.withValues(alpha: 0.92),
                      tint: isDark
                          ? const Color(0xFF1E293B).withValues(alpha: 0.65)
                          : theme.soft.withValues(alpha: 0.58),
                      isDark: isDark,
                    ),
                    _FrostedSummaryCard(
                      label: 'งานด่วน (ใน 7 วัน)',
                      value: '${appState.urgent7DaysCount}',
                      icon: '⏳',
                      valueColor: isDark
                          ? const Color(0xFFFCD34D)
                          : const Color(0xFF92400E),
                      iconBg: isDark
                          ? const Color(0xFF78350F).withValues(alpha: 0.55)
                          : const Color(0xFFFEF3C7),
                      tint: isDark
                          ? const Color(0xFF1E293B).withValues(alpha: 0.65)
                          : theme.soft.withValues(alpha: 0.58),
                      isDark: isDark,
                    ),
                    _FrostedSummaryCard(
                      label: 'เลยกำหนด / วันนี้-พรุ่งนี้',
                      value: '${appState.overdueOrSoonCount}',
                      icon: '🔥',
                      valueColor: isDark
                          ? const Color(0xFFFDA4AF)
                          : const Color(0xFF8B1230),
                      iconBg: isDark
                          ? const Color(0xFF881337).withValues(alpha: 0.55)
                          : const Color(0xFFFBE4E8),
                      tint: isDark
                          ? const Color(0xFF1E293B).withValues(alpha: 0.65)
                          : theme.soft.withValues(alpha: 0.58),
                      isDark: isDark,
                    ),
                    _FrostedSummaryCard(
                      label: 'ส่งเสร็จแล้ว',
                      value: '${appState.completedCount}',
                      icon: '✅',
                      valueColor: isDark
                          ? const Color(0xFF5EEAD4)
                          : const Color(0xFF0F766E),
                      iconBg: isDark
                          ? const Color(0xFF134E4A).withValues(alpha: 0.55)
                          : const Color(0xFFDCFCE7),
                      tint: isDark
                          ? const Color(0xFF1E293B).withValues(alpha: 0.65)
                          : theme.soft.withValues(alpha: 0.58),
                      isDark: isDark,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSyncPill() {
    final sync = appState.syncService;
    final isDark = appState.isDark;
    String icon;
    String label;
    Color textColor;
    switch (sync.state) {
      case CloudSyncState.synced:
        icon = '☁️';
        label = 'ซิงก์แล้ว (${sync.syncId})';
        textColor = isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E);
        break;
      case CloudSyncState.syncing:
        icon = '⏳';
        label = 'กำลังซิงก์...';
        textColor = isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E);
        break;
      case CloudSyncState.error:
        icon = '⚠️';
        label = sync.statusMessage;
        textColor = isDark ? const Color(0xFFFDA4AF) : const Color(0xFF8B1230);
        break;
    }

    return _FrostedHeaderPill(
      onTap: onSyncPillTap,
      isDark: isDark,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(icon, style: const TextStyle(fontSize: 11.5)),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOnlinePill() {
    final total = appState.syncService.presenceCounts.total;
    final isDark = appState.isDark;
    return _FrostedHeaderPill(
      onTap: onOnlinePillTap,
      isDark: isDark,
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
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46),
            ),
          ),
        ],
      ),
    );
  }
}

class _FrostedHeaderPill extends StatelessWidget {
  final VoidCallback onTap;
  final bool isDark;
  final Widget child;

  const _FrostedHeaderPill({
    required this.onTap,
    required this.isDark,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: isDark
              ? const Color(0xFF1E293B).withValues(alpha: 0.72)
              : Colors.white.withValues(alpha: 0.82),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.white.withValues(alpha: 0.95),
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _FrostedSummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final String icon;
  final Color valueColor;
  final Color iconBg;
  final Color tint;
  final bool isDark;

  const _FrostedSummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.valueColor,
    required this.iconBg,
    required this.tint,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.white.withValues(alpha: 0.85),
                width: 1.2,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Left: Label TOP-LEFT, Big Number BOTTOM-LEFT
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFFCBD5E1)
                              : const Color(0xFF334155),
                        ),
                      ),
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: valueColor,
                          height: 1.05,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Right-Center: 36x36 Rounded Square Icon Box
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(icon, style: const TextStyle(fontSize: 18)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
