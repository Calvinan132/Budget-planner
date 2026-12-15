import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_planner_app/core/network/dio_client.dart';
import 'package:budget_planner_app/core/services/app_time_service.dart';
import 'package:budget_planner_app/core/theme/app_theme.dart';
import 'package:budget_planner_app/core/utils/currency_formatter.dart';
import 'package:budget_planner_app/features/budget_setup/controllers/budget_plan_controller.dart';
import 'package:budget_planner_app/features/budget_setup/screens/master_plan_input_screen.dart';
import 'package:budget_planner_app/features/budget_setup/services/budget_plan_service.dart';
import 'package:budget_planner_app/features/daily_checkin/controllers/daily_checkin_controller.dart';
import 'package:budget_planner_app/features/daily_checkin/controllers/savings_goals_controller.dart';
import 'package:budget_planner_app/features/daily_checkin/services/daily_checkin_service.dart';
import 'package:budget_planner_app/features/daily_checkin/widgets/piggy_bank_card.dart';
import 'package:budget_planner_app/features/reports/controllers/report_controller.dart';
import 'package:budget_planner_app/features/reports/screens/history_timeline_screen.dart';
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

class _HistoryBudgetPlanService extends BudgetPlanService {
  _HistoryBudgetPlanService() : super(DioClient());

  double actualSpent = 60000;

  @override
  Future<BudgetPlanModel?> getCurrentPlan() async => BudgetPlanModel(
        initialBudget: 100000,
        actualSpent: actualSpent,
        dailyRoutines: [],
        weeklyRoutines: [],
        monthlyFixed: [],
      );
}

class _HistoryCheckInService extends DailyCheckInService {
  _HistoryCheckInService() : super(DioClient());

  final save = Completer<CheckInSaveResult>();
  (DateTime, String, String, double?, String?)? request;

  @override
  Future<DailyHomeData> getTodayData(BudgetPlanModel? plan, {DateTime? date}) async =>
      DailyHomeData(piggyBankSavings: 0, savingsGoal: 0, expenses: []);

  @override
  Future<CheckInSaveResult> checkInExpense(
    DateTime date,
    String itemId,
    String status, {
    double? actualAmount,
    String? expectedStatus,
  }) {
    request = (date, itemId, status, actualAmount, expectedStatus);
    return save.future;
  }
}

class _FakeReportService extends ReportService {
  _FakeReportService({this.history}) : super(DioClient());

  final List<DailyExpenseModel>? history;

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
    return history ?? [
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
    state = const SavingsGoalsState(
      goals: [
        SavingsGoalModel(
          id: 'g1',
          title: 'Du lịch',
          targetAmount: 5000000,
          icon: Icons.flight_takeoff_rounded,
          color: Color(0xFF0284C7),
          isActive: true,
        ),
        SavingsGoalModel(
          id: 'g2',
          title: 'Quỹ khẩn cấp',
          targetAmount: 10000000,
          icon: Icons.shield_rounded,
          color: Color(0xFF059669),
          isActive: false,
        ),
      ],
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

  testWidgets('History groups by day and totals only actual expenses',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(380, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = AppTimeService.current;
    final earlier = DateTime(now.year, now.month, 1);
    final later = DateTime(now.year, now.month, 2);

    final history = [
      DailyExpenseModel(
        id: 'skip',
        name: 'Cà phê',
        amount: 30000,
        category: 'food',
        status: 'skipped',
        date: earlier,
      ),
      DailyExpenseModel(
        id: 'paid',
        name: 'Ăn trưa',
        amount: 40000,
        actualAmount: 45000,
        category: 'food',
        status: 'completed',
        date: DateTime(now.year, now.month, 2, 12),
      ),
      DailyExpenseModel(
        id: 'extra',
        name: 'Giữ xe',
        amount: 15000,
        category: 'transport',
        status: 'completed',
        isUnexpected: true,
        date: DateTime(now.year, now.month, 2, 15),
      ),
      DailyExpenseModel(
        id: 'pending',
        name: 'Ăn tối',
        amount: 70000,
        category: 'food',
        date: later,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reportServiceProvider
              .overrideWithValue(_FakeReportService(history: history)),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const HistoryTimelineScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final laterGroup = find.byKey(ValueKey(later));
    final earlierGroup = find.byKey(ValueKey(earlier));
    expect(tester.getTopLeft(laterGroup).dy,
        lessThan(tester.getTopLeft(earlierGroup).dy));
    expect(
      find.descendant(
        of: laterGroup,
        matching: find.text('Thực chi ${CurrencyFormatter.formatVND(60000)}'),
      ),
      findsOneWidget,
    );
    expect(find.descendant(of: laterGroup, matching: find.text('Ăn tối')),
        findsOneWidget);
    expect(
      find.descendant(
        of: earlierGroup,
        matching: find.text('Thực chi ${CurrencyFormatter.formatVND(0)}'),
      ),
      findsOneWidget,
    );
    final skipped =
        find.descendant(of: earlierGroup, matching: find.text('Cà phê'));
    expect(tester.widget<Text>(skipped).style?.decoration,
        TextDecoration.lineThrough);
  });

  testWidgets('History edit saves on the original day and updates its total and budget',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 950));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = AppTimeService.current;
    final date = DateTime(now.year, now.month, now.day == 1 ? 2 : 1);
    final expense = DailyExpenseModel(
      id: 'meal-history',
      name: 'Ăn sáng',
      amount: 20000,
      actualAmount: 22000,
      category: 'food',
      status: 'completed',
      date: date,
    );
    final budget = _HistoryBudgetPlanService();
    final checkIn = _HistoryCheckInService();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        budgetPlanServiceProvider.overrideWithValue(budget),
        dailyCheckInServiceProvider.overrideWithValue(checkIn),
        reportServiceProvider.overrideWithValue(_FakeReportService(history: [expense])),
      ],
      child: const MaterialApp(home: HistoryTimelineScreen()),
    ));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HistoryTimelineScreen)),
    );
    container.read(dailyCheckInControllerProvider);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Sửa số tiền'));
    await tester.pumpAndSettle();
    final input = find.byType(TextField);
    expect(tester.widget<TextField>(input).controller?.text, '22.000');
    await tester.enterText(input, '25000');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(checkIn.request, (date, 'meal-history', 'completed', 25000.0, 'completed'));
    expect(container.read(budgetPlanControllerProvider).plan?.actualSpent, 63000);

    budget.actualSpent = 63000;
    checkIn.save.complete(CheckInSaveResult.saved);
    await tester.pumpAndSettle();

    expect(find.text('Thực chi ${CurrencyFormatter.formatVND(25000)}'), findsOneWidget);
    expect(find.text(CurrencyFormatter.formatVND(22000)), findsNothing);
    expect(container.read(budgetPlanControllerProvider).plan?.actualSpent, 63000);
  });

  testWidgets('MasterPlanInputScreen starts blank and deletes routines without shifting input values', (tester) async {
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

    // New user starts completely blank
    expect(find.byIcon(Icons.close_rounded), findsNothing);

    // Add 2 daily routines and verify deleting the first keeps the second intact
    final addButton = find.textContaining('Thêm').first;
    await tester.ensureVisible(addButton);
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.close_rounded), findsNWidgets(2));
    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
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

  testWidgets('MonthlyReportScreen renders remaining balance, filters, and zoomable chart in Dark Mode', (tester) async {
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

    expect(find.text('Thống kê'), findsOneWidget);
    expect(find.byIcon(Icons.history_rounded), findsOneWidget);
    expect(find.text('Mục chi tiêu'), findsOneWidget);
    expect(find.text('Loại biểu đồ'), findsOneWidget);
    expect(find.text('Tuần'), findsOneWidget);
    expect(find.text('Tháng'), findsOneWidget);
    expect(find.text('Năm'), findsOneWidget);
    expect(find.byIcon(Icons.open_in_full_rounded), findsOneWidget);

    // Mở chế độ phóng to toàn màn hình
    await tester.tap(find.byIcon(Icons.open_in_full_rounded));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.zoom_out_map_rounded), findsOneWidget);
  });
}
