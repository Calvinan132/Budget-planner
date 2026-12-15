import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';

import 'core/services/notification_service.dart';
import 'core/services/offline_cache_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_drawer.dart';
import 'features/auth/controllers/auth_controller.dart';
import 'features/auth/screens/auth_gate_screen.dart';
import 'features/auth/screens/welcome_screen.dart';
import 'features/auth/screens/sign_in_screen.dart';
import 'features/auth/screens/sign_up_screen.dart';
import 'features/budget_setup/screens/master_plan_input_screen.dart';
import 'features/budget_setup/controllers/budget_plan_controller.dart';
import 'features/budget_setup/screens/plan_overview_screen.dart';
import 'features/daily_checkin/screens/daily_home_screen.dart';
import 'features/daily_checkin/controllers/daily_checkin_controller.dart';
import 'features/daily_checkin/controllers/savings_goals_controller.dart';
import 'features/reports/controllers/report_controller.dart';
import 'features/reports/screens/monthly_report_screen.dart';
import 'features/profile/screens/profile_screen.dart';

import 'core/theme/theme_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Set system UI style (transparent status bar with dark icons)
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  // Initialize Firebase before runApp so AuthGateScreen never races with Firebase.apps
  try {
    await Firebase.initializeApp().timeout(const Duration(seconds: 3));
  } catch (e) {
    debugPrint('Firebase initialization skipped/failed: $e');
  }

  runApp(
    const ProviderScope(
      child: BudgetPlannerApp(),
    ),
  );

  // Initialize notifications asynchronously in the background
  Future.microtask(() async {
    try {
      if (Firebase.apps.isNotEmpty) {
        await NotificationService()
            .initialize()
            .timeout(const Duration(seconds: 3));
      }
    } catch (e) {
      debugPrint('Notification background initialization skipped/failed: $e');
    }
  });
}

class BudgetPlannerApp extends ConsumerStatefulWidget {
  const BudgetPlannerApp({super.key});

  @override
  ConsumerState<BudgetPlannerApp> createState() => _BudgetPlannerAppState();
}

class _BudgetPlannerAppState extends ConsumerState<BudgetPlannerApp> {
  final _navigator = GlobalKey<NavigatorState>();
  final _financialChanges = OfflineCacheService().financialChanges;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _wasOffline = false;

  @override
  void initState() {
    super.initState();
    _financialChanges.addListener(_reloadFinancialScreens);
    _startConnectivityAutoSync();
  }

  void _startConnectivityAutoSync() {
    try {
      _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
        final isOnline =
            results.any((r) => r != ConnectivityResult.none);
        if (!isOnline) {
          _wasOffline = true;
          return;
        }
        if (_wasOffline && mounted && ref.read(authControllerProvider).isAuthenticated) {
          _wasOffline = false;
          ref
              .read(dailyCheckInControllerProvider.notifier)
              .loadTodayData(silent: true);
        }
      });
    } catch (e) {
      debugPrint('[BudgetPlannerApp] Connectivity listener skipped: $e');
    }
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    _financialChanges.removeListener(_reloadFinancialScreens);
    super.dispose();
  }

  void _reloadFinancialScreens() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.invalidate(dioClientProvider);
      ref.invalidate(budgetPlanControllerProvider);
      ref.invalidate(dailyCheckInControllerProvider);
      ref.invalidate(savingsGoalsControllerProvider);
      ref.invalidate(monthlyReportControllerProvider);
      ref.invalidate(historyTimelineControllerProvider);
      ref.read(mainNavIndexProvider.notifier).state = 0;
      _navigator.currentState?.pushNamedAndRemoveUntil('/', (_) => false);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      navigatorKey: _navigator,
      title: 'Budget Planner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      initialRoute: '/',
      routes: {
        '/': (context) => const AuthGateScreen(),
        '/welcome': (context) => const WelcomeScreen(),
        '/signin': (context) => const SignInScreen(),
        '/signup': (context) => const SignUpScreen(),
        '/setup': (context) => const MasterPlanInputScreen(),
        '/home': (context) => const MainShellScreen(),
        '/overview': (context) => const PlanOverviewScreen(),
        '/report': (context) => const MonthlyReportScreen(),
        '/profile': (context) => const ProfileScreen(),
      },
    );
  }
}
