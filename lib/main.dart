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
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => appState.syncService.connectAndSync(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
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
                    const SizedBox(height: 16),
                    currentTab,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: appState.currentTabIndex,
        onDestinationSelected: appState.setTab,
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        indicatorColor: theme.primary.withValues(alpha: 0.35),
        destinations: [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pendingCount > 0,
              backgroundColor: const Color(0xFF8B1230),
              label: Text(
                '$pendingCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Icon(Icons.checklist_rounded),
            ),
            label: 'รายการงาน',
          ),
          const NavigationDestination(
            icon: Icon(Icons.calendar_view_week_rounded),
            label: 'ตารางเรียน',
          ),
          const NavigationDestination(
            icon: Icon(Icons.school_rounded),
            label: 'คำนวณเกรด',
          ),
          const NavigationDestination(
            icon: Icon(Icons.cloud_sync_rounded),
            label: 'ซิงก์ข้อมูล',
          ),
          const NavigationDestination(
            icon: Icon(Icons.settings_rounded),
            label: 'ตั้งค่า',
          ),
        ],
      ),
    );
  }
}
