import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_planner_app/core/network/dio_client.dart';
import 'package:budget_planner_app/core/theme/app_theme.dart';
import 'package:budget_planner_app/features/budget_setup/controllers/budget_plan_controller.dart';
import 'package:budget_planner_app/features/budget_setup/screens/master_plan_input_screen.dart';
import 'package:budget_planner_app/features/budget_setup/services/budget_plan_service.dart';
import 'package:budget_planner_app/features/daily_checkin/controllers/savings_goals_controller.dart';
import 'package:budget_planner_app/features/daily_checkin/widgets/piggy_bank_card.dart';
import 'package:budget_planner_app/features/reports/controllers/report_controller.dart';
import 'package:budget_planner_app/features/reports/screens/monthly_report_screen.dart';
import 'package:budget_planner_app/features/reports/services/report_service.dart';
import 'package:budget_planner_app/models/budget_plan_model.dart';
import 'package:budget_planner_app/models/daily_expense_model.dart';
import 'package:budget_planner_app/models/report_model.dart';
import 'package:budget_planner_app/models/savings_goal_model.dart';

class _FakeBudgetPlanService extends BudgetPlanService {
  _FakeBudgetPlanService() : super(DioClient());

  @override
  Future<BudgetPlanModel?> getCurrentPlan() async => null;
}

class _FakeReportService extends ReportService {
  _FakeReportService() : super(DioClient());

  @override
  Future<MonthlyReportModel> getMonthlyReport(int month, int year) async {
    return MonthlyReportModel(
      month: month,
      year: year,
      originalBudget: 5000000,
      actualSpent: 4200000,
      savedAmount: 800000,
      spendingPercentage: 84.0,
      skippedCount: 3,
      behaviorLogs: [
        BehaviorLogItem(
          title: 'Bỏ qua 3× Cà phê',
          subtitle: '105.000đ gửi heo đất',
          iconType: 'coffee',
        ),
      ],
    );
  }

  @override
  Future<List<DailyExpenseModel>> getHistoryTimeline(int month, int year) async {
    return [
      DailyExpenseModel(
        id: 'h1',
        name: 'Đổ xăng',
        amount: 60000,
        category: 'transport',
        status: 'completed',
        date: DateTime(year, month, 5),
      ),
      DailyExpenseModel(
        id: 'h2',
        name: 'Sửa xe',
        amount: 200000,
        category: 'transport',
        status: 'completed',
        isUnexpected: true,
        date: DateTime(year, month, 6),
      ),
    ];
  }
}

class _FakeSavingsGoalsController extends SavingsGoalsController {
  _FakeSavingsGoalsController() : super(DioClient());

  @override
  Future<void> loadGoals() async {
    state = SavingsGoalsState(
      goals: SavingsGoalModel.defaultGoals(),
      isLoading: false,
    );
  }

  @override
  Future<void> setActiveGoal(String goalId) async {
    state = state.copyWith(
      goals: state.goals.map((g) => g.copyWith(isActive: g.id == goalId)).toList(),
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('MasterPlanInputScreen deletes first daily routine without shifting input values', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          budgetPlanServiceProvider.overrideWithValue(_FakeBudgetPlanService()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: const MasterPlanInputScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ăn sáng'), findsOneWidget);
    expect(find.text('Cà phê'), findsOneWidget);

    // Delete first daily routine ("Ăn sáng") — "Cà phê" must stay intact thanks to ValueKey(item.id)
    final closeButtons = find.byIcon(Icons.close_rounded);
    await tester.tap(closeButtons.first);
    await tester.pumpAndSettle();

    expect(find.text('Ăn sáng'), findsNothing);
    expect(find.text('Cà phê'), findsOneWidget);
  });

  testWidgets('PiggyBankCard opens MultiGoalManagerSheet and switches active goal', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          savingsGoalsControllerProvider.overrideWith((ref) => _FakeSavingsGoalsController()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: PiggyBankCard(currentSavings: 150000, savingsGoal: 5000000),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Quỹ heo đất tiết kiệm'), findsOneWidget);
    await tester.tap(find.text('Quỹ heo đất tiết kiệm'));
    await tester.pumpAndSettle();

    expect(find.text('Hũ tiết kiệm đa mục tiêu'), findsOneWidget);
    expect(find.text('Chọn hũ này'), findsWidgets);

    await tester.tap(find.text('Chọn hũ này').first);
    await tester.pumpAndSettle();

    expect(find.text('Đang nuôi'), findsOneWidget);
  });

  testWidgets('MonthlyReportScreen renders report, category breakdown, and buffer in Dark Mode', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          budgetPlanServiceProvider.overrideWithValue(_FakeBudgetPlanService()),
          reportServiceProvider.overrideWithValue(_FakeReportService()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const MonthlyReportScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Báo cáo cuối tháng'), findsOneWidget);
    expect(find.text('Tiết kiệm / Trong tầm kiểm soát'), findsOneWidget);
    expect(find.text('Phân bổ chi tiêu theo danh mục'), findsOneWidget);
    expect(find.text('Nhật ký hành vi'), findsOneWidget);
    expect(find.text('Bỏ qua 3× Cà phê'), findsOneWidget);
  });
}
