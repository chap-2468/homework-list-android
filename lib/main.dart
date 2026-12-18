import 'dart:ui';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'constants/app_constants.dart';
import 'screens/grades_tab.dart';
import 'screens/schedule_tab.dart';
import 'screens/settings_tab.dart';
import 'screens/sync_tab.dart';
import 'screens/tasks_tab.dart';
import 'services/notification_service.dart';
import 'state/app_state.dart';
import 'widgets/app_modals.dart';
import 'widgets/header_and_summary.dart';
import 'widgets/liquid_glass.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: AppConstants.firebaseOptions,
  );
  await NotificationService.init();

  final appState = AppState();
  await appState.init();

  runApp(HomeworkListApp(appState: appState));
}

class HomeworkListApp extends StatelessWidget {
  final AppState appState;

  const HomeworkListApp({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final themeCfg = appState.activeTheme;
        final isDark = appState.isDark;

        final colorScheme = ColorScheme.fromSeed(
          seedColor: themeCfg.primary,
          brightness: isDark ? Brightness.dark : Brightness.light,
        );

        return MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: colorScheme,
            scaffoldBackgroundColor:
                isDark ? const Color(0xFF0F172A) : themeCfg.soft,
            cardTheme: CardThemeData(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              elevation: 0,
            ),
          ),
          home: MainShell(appState: appState),
        );
      },
    );
  }
}

class MainShell extends StatelessWidget {
  final AppState appState;

  const MainShell({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    final isDark = appState.isDark;
    final theme = appState.activeTheme;
    final pendingCount = appState.totalActiveCount;

    Widget currentTab;
    switch (appState.currentTabIndex) {
      case 0:
        currentTab = TasksTab(appState: appState);
        break;
      case 1:
        currentTab = ScheduleTab(appState: appState);
        break;
      case 2:
        currentTab = GradesTab(appState: appState);
        break;
      case 3:
        currentTab = SyncTab(appState: appState);
        break;
      case 4:
        currentTab = SettingsTab(appState: appState);
        break;
      default:
        currentTab = TasksTab(appState: appState);
    }

    return Scaffold(
      extendBody: true,
      body: LiquidBackground(
        theme: theme,
        isDark: isDark,
        child: RefreshIndicator(
          onRefresh: () => appState.syncService.connectAndSync(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(
              bottom: appState.currentTabIndex == 0 ? 132 : 108,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HeaderAndSummary(
                  appState: appState,
                  showSummaryCards: appState.currentTabIndex == 0,
                  onSyncPillTap: () => appState.setTab(3),
                  onOnlinePillTap: () =>
                      showOnlineUsersModal(context, appState),
                  onBellTap: () =>
                      showNotificationSettingsModal(context, appState),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: currentTab,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: appState.currentTabIndex == 0
          ? Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F766E).withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: FloatingActionButton.extended(
                onPressed: () => showAddEditTaskModal(context, appState),
                backgroundColor: const Color(0xFF0F766E),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                label: const Text(
                  '+ เพิ่มงาน',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
            )
          : null,
      bottomNavigationBar: _LiquidGlassBottomNav(
        currentIndex: appState.currentTabIndex,
        onTap: appState.setTab,
        pendingCount: pendingCount,
        themePrimary: theme.primary,
        themeSoft: theme.soft,
        themeText: theme.text,
        isDark: isDark,
      ),
    );
  }
}

class _LiquidGlassBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final int pendingCount;
  final Color themePrimary;
  final Color themeSoft;
  final Color themeText;
  final bool isDark;

  const _LiquidGlassBottomNav({
    required this.currentIndex,
    required this.onTap,
    required this.pendingCount,
    required this.themePrimary,
    required this.themeSoft,
    required this.themeText,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    const items = [
      ('📋', 'รายการงาน'),
      ('📅', 'ตารางเรียน'),
      ('🎓', 'คำนวณเกรด'),
      ('☁️', 'ซิงก์ข้อมูล'),
      ('⚙️', 'ตั้งค่า'),
    ];

    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: EdgeInsets.fromLTRB(6, 6, 6, bottomInset + 6),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF0F172A).withValues(alpha: 0.85)
                : Colors.white.withValues(alpha: 0.82),
            border: Border(
              top: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.white.withValues(alpha: 0.95),
                width: 1.2,
              ),
            ),
          ),
          child: Row(
            children: List.generate(items.length, (i) {
              final active = currentIndex == i;
              final (emoji, label) = items[i];
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: active
                        ? BoxDecoration(
                            color: isDark
                                ? themePrimary.withValues(alpha: 0.22)
                                : themeSoft.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: themePrimary.withValues(alpha: 0.35),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: themePrimary.withValues(alpha: 0.12),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          )
                        : null,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Text(emoji, style: const TextStyle(fontSize: 18)),
                            if (i == 0 && pendingCount > 0)
                              Positioned(
                                right: -12,
                                top: -4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF8B1230),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '$pendingCount',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight:
                                active ? FontWeight.w800 : FontWeight.w600,
                            color: active
                                ? (isDark ? Colors.white : themeText)
                                : (isDark
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF475569)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
