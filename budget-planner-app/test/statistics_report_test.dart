import 'package:budget_planner_app/core/constants/expense_categories.dart';
import 'package:budget_planner_app/features/reports/controllers/report_controller.dart';
import 'package:budget_planner_app/models/daily_expense_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sampleHistory = [
    DailyExpenseModel(
      id: '1',
      name: 'Cơm trưa',
      amount: 45000,
      category: 'food',
      status: 'completed',
      date: DateTime(2026, 12, 14), // Monday
    ),
    DailyExpenseModel(
      id: '2',
      name: 'Cà phê sáng',
      amount: 35000,
      category: 'food',
      status: 'skipped', // Must NOT count as spent
      date: DateTime(2026, 12, 14),
    ),
    DailyExpenseModel(
      id: '3',
      name: 'Đổ xăng',
      amount: 70000,
      category: 'transport',
      status: 'completed',
      date: DateTime(2026, 12, 15), // Tuesday
    ),
    DailyExpenseModel(
      id: '4',
      name: 'Phở bò',
      amount: 55000,
      category: 'food',
      status: 'completed',
      isUnexpected: true,
      date: DateTime(2026, 12, 15),
    ),
    DailyExpenseModel(
      id: '5',
      name: 'Ăn tối',
      amount: 100000,
      category: 'food',
      status: 'completed',
      date: DateTime(2026, 11, 10),
    ),
  ];

  test('buildTimeBuckets filters by category and groups by day in month', () {
    final buckets = buildTimeBuckets(
      sampleHistory,
      period: StatsPeriod.month,
      anchorDate: DateTime(2026, 12, 15),
      categoryId: 'food',
    );

    expect(buckets.length, 31);
    expect(buckets[13].amount, 45000); // Dec 14 (skipped 35k excluded)
    expect(buckets[14].amount, 55000); // Dec 15 (only food, transport excluded)
    expect(buckets[9].amount, 0); // Nov 10 excluded from Dec
  });

  test('buildTimeBuckets groups by weekday for week period', () {
    final buckets = buildTimeBuckets(
      sampleHistory,
      period: StatsPeriod.week,
      anchorDate: DateTime(2026, 12, 15),
    );

    expect(buckets.length, 7);
    expect(buckets[0].label, 'T2');
    expect(buckets[0].amount, 45000);
    expect(buckets[1].label, 'T3');
    expect(buckets[1].amount, 125000); // 70k transport + 55k food
  });

  test('buildTimeBuckets groups by 12 months for year period', () {
    final buckets = buildTimeBuckets(
      sampleHistory,
      period: StatsPeriod.year,
      anchorDate: DateTime(2026, 12, 15),
      categoryId: 'food',
    );

    expect(buckets.length, 12);
    expect(buckets[10].label, 'T11');
    expect(buckets[10].amount, 100000);
    expect(buckets[11].label, 'T12');
    expect(buckets[11].amount, 100000); // 45k + 55k
  });

  test('buildPieSlices breaks down all categories or selected vs others', () {
    final decOnly =
        sampleHistory.where((e) => e.date.month == 12).toList();
    final allSlices = buildPieSlices(decOnly);
    expect(allSlices.length, 2);
    expect(allSlices[0].label, 'Ăn uống');
    expect(allSlices[0].amount, 100000);
    expect(allSlices[1].label, 'Đi lại');
    expect(allSlices[1].amount, 70000);

    final foodSlices = buildPieSlices(decOnly, categoryId: 'food');
    expect(foodSlices.length, 2);
    expect(foodSlices[0].label, 'Ăn uống');
    expect(foodSlices[0].amount, 100000);
    expect(foodSlices[1].label, 'Các mục khác');
    expect(foodSlices[1].amount, 70000);
  });

  test('detects new default categories and resolves custom categories', () {
    expect(ExpenseCategory.defaults.length, 10);
    expect(ExpenseCategory.detect('Đóng học phí IELTS').id, 'education');
    expect(ExpenseCategory.detect('Gửi bố mẹ cuối tháng').id, 'family');
    expect(ExpenseCategory.detect('Đi cắt tóc').id, 'personal');

    final petCat = ExpenseCategory.custom(
      id: 'custom_pets',
      name: 'Thú cưng',
      iconKey: 'pets',
      colorValue: 0xFFEA580C,
    );
    ExpenseCategory.registerCustomCategories([petCat]);
    addTearDown(() => ExpenseCategory.registerCustomCategories(const []));

    expect(ExpenseCategory.fromId('custom_pets').name, 'Thú cưng');
    expect(ExpenseCategory.detect('Mua cát cho thú cưng').id, 'custom_pets');
  });
}
