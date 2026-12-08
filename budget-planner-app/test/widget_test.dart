import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_planner_app/core/constants/expense_categories.dart';
import 'package:budget_planner_app/core/services/app_time_service.dart';
import 'package:budget_planner_app/core/services/smart_expense_parser_service.dart';
import 'package:budget_planner_app/core/utils/currency_formatter.dart';
import 'package:budget_planner_app/models/budget_plan_model.dart';
import 'package:budget_planner_app/models/daily_expense_model.dart';
import 'package:budget_planner_app/models/report_model.dart';
import 'package:budget_planner_app/models/savings_goal_model.dart';

void main() {
  test('CurrencyFormatter formats VND and short amounts including negatives', () {
    final formatted = CurrencyFormatter.formatVND(45000000);
    expect(formatted.contains('45.000.000'), isTrue);

    expect(CurrencyFormatter.formatShort(1500000), '1.5M');
    expect(CurrencyFormatter.formatShort(-500000), '-500k');
    expect(CurrencyFormatter.formatShort(-1500000), '-1.5M');
    expect(CurrencyFormatter.formatShort(0), '0');
  });

  test('BudgetPlanModel totalMonthlyBudget calculation', () {
    final plan = BudgetPlanModel(
      dailyRoutines: [
        RoutineItem(id: '1', name: 'Ăn sáng', amount: 20000),
      ],
      weeklyRoutines: [
        RoutineItem(id: '2', name: 'Đi siêu thị', amount: 500000, frequencyPerWeek: 1),
      ],
      monthlyFixed: [
        RoutineItem(id: '3', name: 'Tiền nhà', amount: 3500000),
      ],
    );

    expect(plan.totalMonthlyBudget, greaterThan(6000000));
  });

  test('ExpenseCategory.detect respects Vietnamese word boundaries', () {
    expect(ExpenseCategory.detect('Đổ xăng'), ExpenseCategory.transport);
    expect(ExpenseCategory.detect('Nhổ răng'), ExpenseCategory.health);
    expect(ExpenseCategory.detect('Xem phim CGV'), ExpenseCategory.entertainment);
    expect(ExpenseCategory.detect('Ăn sáng bánh mì'), ExpenseCategory.food);
    expect(ExpenseCategory.detect('Tiền điện tháng 12'), ExpenseCategory.bills);
  });

  test('SavingsGoalModel defaultGoals start at 0 and fromJson resolves const icons', () {
    final defaults = SavingsGoalModel.defaultGoals();
    expect(defaults.every((g) => g.savedAmount == 0), isTrue);

    final parsed = SavingsGoalModel.fromJson({
      'id': 'g1',
      'title': 'Du lịch',
      'targetAmount': 3000000,
      'iconCodePoint': Icons.flight_takeoff_rounded.codePoint,
    });
    expect(parsed.icon, Icons.flight_takeoff_rounded);
    expect(parsed.savedAmount, 0.0);
  });

  test('DailyExpenseModel.fromJson handles malformed date and detects category', () {
    final item = DailyExpenseModel.fromJson({
      'id': 'e1',
      'name': 'Đổ xăng xe máy',
      'amount': 50000,
      'category': 'general',
      'date': 'not-a-valid-date',
    });
    expect(item.category, ExpenseCategory.transport.id);
    expect(item.amount, 50000.0);
  });

  test('SmartExpenseParserService handles decimals, rejects 0đ, and ignores SMS dates', () {
    final rent = SmartExpenseParserService.parse('Tiền nhà 3.5tr');
    expect(rent.hasValidData, isTrue);
    expect(rent.amount, 3500000.0);
    expect(rent.category, ExpenseCategory.bills);

    final coffee = SmartExpenseParserService.parse('1,5k trà đá');
    expect(coffee.hasValidData, isTrue);
    expect(coffee.amount, 1500.0);

    final noAmount = SmartExpenseParserService.parse('Đi chơi cuối tuần');
    expect(noAmount.hasValidData, isFalse);

    final sms = SmartExpenseParserService.parse(
      'TK 00112233 ngay 2026-12-08 GD: -65,000VND ND: Do xang tai Petrolimex',
    );
    expect(sms.hasValidData, isTrue);
    expect(sms.amount, 65000.0);
  });

  test('AppTimeContext.calculatePlannedBudget sums daily, weekly, and fixed accurately', () {
    final ctx = AppTimeContext(
      now: DateTime(2026, 12, 18),
      year: 2026,
      month: 12,
      day: 18,
      daysInMonth: 31,
      remainingDays: 14,
      passedDays: 17,
      formattedDay: '18/12',
      formattedMonthYear: 'Tháng 12, 2026',
      formattedTodayFull: 'Hôm nay, 18 tháng 12',
      todayIsoDate: '2026-12-18',
    );

    final total = ctx.calculatePlannedBudget(
      dailyRoutines: [RoutineItem(id: '1', name: 'Ăn trưa', amount: 50000)],
      weeklyRoutines: [RoutineItem(id: '2', name: 'Đổ xăng', amount: 70000, frequencyPerWeek: 1)],
      monthlyFixed: [RoutineItem(id: '3', name: 'Tiền trọ', amount: 2000000)],
    );

    // 50,000 * 14 = 700,000; 70,000 * 1 * (14/7) = 140,000; fixed = 2,000,000 => 2,840,000
    expect(total, closeTo(2840000.0, 0.01));
  });

  test('MonthlyReportModel.fromJson parses backend payload cleanly', () {
    final report = MonthlyReportModel.fromJson({
      'month': 12,
      'year': 2026,
      'totalPlanned': 5000000,
      'actualSpent': 4200000,
      'savedAmount': 800000,
      'skippedItemsInsights': [
        {'name': 'Cà phê', 'skippedCount': 4, 'totalSavedAmount': 140000},
      ],
      'topUnexpectedExpenses': [
        {'reason': 'Sửa xe', 'amount': 200000},
      ],
    });

    expect(report.originalBudget, 5000000.0);
    expect(report.actualSpent, 4200000.0);
    expect(report.savedAmount, 800000.0);
    expect(report.spendingPercentage, closeTo(84.0, 0.01));
    expect(report.spendingPercentage > 100, isFalse);
    expect(report.skippedCount, 4);
    expect(report.behaviorLogs.length, 2);
  });
}
