import 'package:budget_planner_app/core/network/dio_client.dart';
import 'package:budget_planner_app/core/services/offline_cache_service.dart';
import 'package:budget_planner_app/features/auth/controllers/auth_controller.dart';
import 'package:budget_planner_app/features/auth/services/auth_service.dart';
import 'package:budget_planner_app/features/budget_setup/controllers/budget_plan_controller.dart';
import 'package:budget_planner_app/features/budget_setup/screens/master_plan_input_screen.dart';
import 'package:budget_planner_app/features/budget_setup/services/budget_plan_service.dart';
import 'package:budget_planner_app/models/budget_plan_model.dart';
import 'package:budget_planner_app/models/user_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SwitchablePlanService extends BudgetPlanService {
  _SwitchablePlanService(super.dioClient);

  BudgetPlanModel? currentPlan;

  @override
  Future<BudgetPlanModel?> getCurrentPlan() async => currentPlan;
}

class _FakeAuthService extends AuthService {
  _FakeAuthService(super.dioClient);

  UserModel? nextUser;

  @override
  Future<UserModel> signInWithPassword(
      String identifier, String password) async {
    return nextUser!;
  }

  @override
  Future<void> signOut() async {
    await OfflineCacheService().clearSessionCache();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('BudgetPlanController clears previous plan when server returns null',
      () async {
    final service = _SwitchablePlanService(DioClient());
    service.currentPlan = BudgetPlanModel(
      id: 'user_a_2026_12',
      initialBudget: 5000000,
      dailyRoutines: [RoutineItem(id: 'd1', name: 'Cà phê', amount: 30000)],
      weeklyRoutines: [],
      monthlyFixed: [],
    );

    final controller = BudgetPlanController(service);
    await controller.fetchCurrentPlan();
    expect(controller.state.plan?.id, 'user_a_2026_12');

    service.currentPlan = null;
    await controller.fetchCurrentPlan();
    expect(controller.state.plan, isNull);
    controller.dispose();
  });

  test('clearSessionCache wipes financial cache, rejects stale writes, and keeps theme',
      () async {
    SharedPreferences.setMockInitialValues({
      'offline_current_plan': '{"id":"user_a_2026_12"}',
      'offline_daily_expenses': '[]',
      'offline_piggy_savings': 50000.0,
      OfflineCacheService.savingsGoalsKey: '[]',
      'offline_pending_actions': '[{"type":"check_in"}]',
      'app_theme_mode': 'dark',
      'financial_version_user_a': 'v2',
    });

    final cache = OfflineCacheService();
    final staleGen = cache.cacheGeneration;

    await cache.clearSessionCache();

    // A stale in-flight write from the signed-out account must be rejected.
    await cache.cacheCurrentPlan(
      BudgetPlanModel(
        id: 'user_a_2026_12',
        dailyRoutines: [],
        weeklyRoutines: [],
        monthlyFixed: [],
      ),
      generation: staleGen,
    );

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('offline_current_plan'), isNull);
    expect(prefs.getString('offline_daily_expenses'), isNull);
    expect(prefs.getDouble('offline_piggy_savings'), isNull);
    expect(prefs.getString(OfflineCacheService.savingsGoalsKey), isNull);
    expect(prefs.getString('offline_pending_actions'), isNull);
    expect(prefs.getString('app_theme_mode'), 'dark');
    expect(prefs.getString('financial_version_user_a'), 'v2');
  });

  test('ensureCacheOwner clears cached plan when switching to a different account',
      () async {
    final cache = OfflineCacheService();
    await cache.ensureCacheOwner('user_a');
    await cache.cacheCurrentPlan(
      BudgetPlanModel(
        id: 'user_a_2026_12',
        initialBudget: 8000000,
        dailyRoutines: [],
        weeklyRoutines: [],
        monthlyFixed: [],
      ),
    );
    expect((await cache.getCachedCurrentPlan())?.id, 'user_a_2026_12');

    // Same user keeps cache.
    await cache.ensureCacheOwner('user_a');
    expect((await cache.getCachedCurrentPlan())?.id, 'user_a_2026_12');

    // Different user clears cache.
    await cache.ensureCacheOwner('user_b');
    expect(await cache.getCachedCurrentPlan(), isNull);
  });

  test('Switching user uid in AuthController rebuilds dioClientProvider',
      () async {
    final fakeAuth = _FakeAuthService(DioClient());
    final container = ProviderContainer(
      overrides: [authServiceProvider.overrideWithValue(fakeAuth)],
    );
    addTearDown(container.dispose);

    fakeAuth.nextUser = UserModel(
      uid: 'user_a',
      email: 'a@example.com',
      displayName: 'User A',
    );
    await container
        .read(authControllerProvider.notifier)
        .signInWithPassword('a@example.com', 'secret123');
    final clientA = container.read(dioClientProvider);

    await container.read(authControllerProvider.notifier).signOut();
    final clientSignedOut = container.read(dioClientProvider);
    expect(identical(clientA, clientSignedOut), isFalse);

    fakeAuth.nextUser = UserModel(
      uid: 'user_b',
      email: 'b@example.com',
      displayName: 'User B',
    );
    await container
        .read(authControllerProvider.notifier)
        .signInWithPassword('b@example.com', 'secret123');
    final clientB = container.read(dioClientProvider);
    expect(identical(clientSignedOut, clientB), isFalse);
  });

  testWidgets(
      'MasterPlanInputScreen does not populate another account plan',
      (tester) async {
    final service = _SwitchablePlanService(DioClient());
    service.currentPlan = BudgetPlanModel(
      id: 'user_a_2026_12',
      initialBudget: 9999000,
      dailyRoutines: [
        RoutineItem(id: 'd1', name: 'Khoản của acc cũ', amount: 50000),
      ],
      weeklyRoutines: [],
      monthlyFixed: [],
    );

    final fakeAuth = _FakeAuthService(DioClient())
      ..nextUser = UserModel(
        uid: 'user_b',
        email: 'b@example.com',
        displayName: 'User B',
      );
    final authController = AuthController(fakeAuth);
    await tester.runAsync(
      () => authController.signInWithPassword('b@example.com', 'secret123'),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith((_) => authController),
          budgetPlanServiceProvider.overrideWithValue(service),
        ],
        child: const MaterialApp(
          home: MasterPlanInputScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Khoản của acc cũ'), findsNothing);
    expect(find.text('9999000'), findsNothing);
  });
}
