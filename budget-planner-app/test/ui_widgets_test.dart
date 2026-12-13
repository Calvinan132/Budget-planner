import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_planner_app/core/theme/app_theme.dart';
import 'package:budget_planner_app/features/daily_checkin/widgets/expandable_expense_card.dart';
import 'package:budget_planner_app/features/daily_checkin/widgets/remaining_days_budget_card.dart';
import 'package:budget_planner_app/features/daily_checkin/widgets/unexpected_expense_sheet.dart';
import 'package:budget_planner_app/features/reports/widgets/contingency_buffer_card.dart';
import 'package:budget_planner_app/models/daily_expense_model.dart';

Widget _wrapWithApp(Widget child, {ThemeMode themeMode = ThemeMode.light}) {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  testWidgets('ExpandableExpenseCard expands and fires skipped callback', (tester) async {
    String? changedStatus;
    final expense = DailyExpenseModel(
      id: 'exp_1',
      name: 'Cà phê sáng',
      amount: 35000,
      category: 'food',
      status: 'pending',
      date: DateTime(2026, 12, 8),
    );

    await tester.pumpWidget(
      _wrapWithApp(
        ExpandableExpenseCard(
          expense: expense,
          onStatusChange: (s, _) => changedStatus = s,
        ),
      ),
    );

    expect(find.text('Cà phê sáng'), findsOneWidget);
    expect(find.text('Không tiêu'), findsNothing);

    await tester.tap(find.text('Cà phê sáng'));
    await tester.pumpAndSettle();

    expect(find.text('Không tiêu'), findsOneWidget);
    expect(find.text('Có tiêu'), findsOneWidget);

    await tester.tap(find.text('Không tiêu'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(changedStatus, 'skipped');
  });

  testWidgets('Planned check-in prefills the amount and submits the edited value',
      (tester) async {
    double? amount;
    final expense = DailyExpenseModel(
      id: 'breakfast',
      name: 'Ăn sáng',
      amount: 20000,
      category: 'food',
      date: DateTime(2026, 12, 8),
    );
    await tester.pumpWidget(
      _wrapWithApp(
        ExpandableExpenseCard(
          expense: expense,
          onStatusChange: (status, value) {
            expect(status, 'completed');
            amount = value;
          },
        ),
      ),
    );
    await tester.tap(find.text('Ăn sáng'));
    await tester.pumpAndSettle();

    final input = find.byType(TextField);
    expect(tester.widget<TextField>(input).controller?.text, '20000');
    await tester.enterText(input, '22000');
    await tester.tap(find.text('Có tiêu'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(amount, 22000);
    expect(expense.amount, 20000);
  });

  testWidgets('ContingencyBufferCard shows uncapped percentage above 100%', (tester) async {
    await tester.pumpWidget(
      _wrapWithApp(
        const ContingencyBufferCard(
          contingencyBuffer: 500000,
          unexpectedSpent: 750000,
        ),
        themeMode: ThemeMode.dark,
      ),
    );

    expect(find.text('Đã chạm đáy'), findsOneWidget);
    expect(find.textContaining('150%'), findsOneWidget);
  });

  testWidgets('RemainingDaysBudgetCard opens SmartRebalanceSheet with ahead actions', (tester) async {
    await tester.pumpWidget(
      _wrapWithApp(
        const RemainingDaysBudgetCard(
          remainingDays: 10,
          activeDays: 30,
          totalBudget: 3000000,
          actualSpent: 1500000,
          contingencyBuffer: 0,
        ),
      ),
    );

    expect(find.text('Còn 10 ngày'), findsOneWidget);
    expect(find.textContaining('150k/ngày'), findsOneWidget);

    await tester.tap(find.text('Còn 10 ngày'));
    await tester.pumpAndSettle();

    expect(find.text('Tuyệt vời! Dư địa an toàn'), findsOneWidget);
    expect(find.textContaining('Chuyển +50k vào Hũ tiết kiệm'), findsOneWidget);
    expect(find.text('Điều chỉnh kế hoạch ngân sách'), findsOneWidget);
  });

  testWidgets('UnexpectedExpenseSheet keypad uses 000 and auto-detects transport category', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _wrapWithApp(const UnexpectedExpenseSheet()),
    );

    expect(find.text('000'), findsOneWidget);
    expect(find.text('.'), findsNothing);

    await tester.tap(find.text('5'));
    await tester.pump();
    await tester.tap(find.text('0'));
    await tester.pump();
    await tester.tap(find.text('000'));
    await tester.pump();

    expect(find.text('50.000'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Đổ xăng');
    await tester.pump();

    final transportChip = tester.widget<ChoiceChip>(
      find.ancestor(of: find.text('Đi lại'), matching: find.byType(ChoiceChip)),
    );
    expect(transportChip.selected, isTrue);
  });
}
