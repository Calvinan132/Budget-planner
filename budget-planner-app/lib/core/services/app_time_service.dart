import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../models/budget_plan_model.dart';

/// Context thời gian toàn cục của ứng dụng.
/// Tập trung toàn bộ logic tính toán ngày tháng và ngân sách theo số ngày còn lại trong tháng.
class AppTimeContext {
  final DateTime now;
  final int year;
  final int month;
  final int day;
  final int daysInMonth; // Tổng số ngày của tháng hiện tại (28, 29, 30, 31)
  final int remainingDays; // Số ngày còn lại tính từ hôm nay đến cuối tháng (tối thiểu là 1)
  final int passedDays; // Số ngày đã trôi qua trong tháng
  final String formattedDay; // "13/11"
  final String formattedMonthYear; // "Tháng 11, 2026"
  final String formattedTodayFull; // "Hôm nay, 13 tháng 11"
  final String todayIsoDate; // "2026-11-13"

  const AppTimeContext({
    required this.now,
    required this.year,
    required this.month,
    required this.day,
    required this.daysInMonth,
    required this.remainingDays,
    required this.passedDays,
    required this.formattedDay,
    required this.formattedMonthYear,
    required this.formattedTodayFull,
    required this.todayIsoDate,
  });

  /// Tính tổng chi phí kế hoạch CHỈ THEO SỐ NGÀY CÒN LẠI TRONG THÁNG:
  /// - Hàng ngày: nhân trực tiếp số ngày còn lại (remainingDays)
  /// - Hàng tuần: nhân theo số tuần của các ngày còn lại (remainingDays / 7.0)
  /// - Cố định tháng: cộng nguyên khoản
  double calculatePlannedBudget({
    required List<RoutineItem> dailyRoutines,
    required List<RoutineItem> weeklyRoutines,
    List<RoutineItem>? monthlyFixed,
  }) {
    final double dailyTotal = dailyRoutines.fold(
      0.0,
      (sum, item) => sum + (item.amount * remainingDays),
    );

    final double weeksRemaining = remainingDays / 7.0;
    final double weeklyTotal = weeklyRoutines.fold(
      0.0,
      (sum, item) => sum + (item.amount * item.frequencyPerWeek * weeksRemaining),
    );

    final double fixedTotal = monthlyFixed?.fold<double>(
      0.0,
      (sum, item) => sum + item.amount,
    ) ?? 0.0;

    return dailyTotal + weeklyTotal + fixedTotal;
  }

  /// Tính hạn mức chi tiêu mỗi ngày CHỈ THEO SỐ NGÀY CÒN LẠI:
  /// hạn mức/ngày = totalBudget / remainingDays
  double calculateDailyBudget(double totalBudget) {
    if (totalBudget <= 0 || remainingDays <= 0) return 0.0;
    return totalBudget / remainingDays;
  }

  /// Tính hạn mức an toàn mỗi ngày còn lại dựa trên ngân sách thực tế còn lại
  double calculateRemainingDailyBudget(double totalBudget, double actualSpent) {
    if (remainingDays <= 0) return 0.0;
    final double remainingBudget = (totalBudget - actualSpent).clamp(0.0, double.infinity);
    return remainingBudget / remainingDays;
  }
}

class AppTimeService {
  /// Lấy giá trị thời gian toàn cục hiện tại
  static AppTimeContext get current {
    final now = DateTime.now();
    final year = now.year;
    final month = now.month;
    final day = now.day;

    final daysInMonth = DateTime(year, month + 1, 0).day;
    final remainingDays = (daysInMonth - day + 1).clamp(1, daysInMonth);
    final passedDays = (daysInMonth - remainingDays).clamp(0, daysInMonth);

    final formattedDay = DateFormat('dd/MM').format(now);
    final formattedMonthYear = 'Tháng $month, $year';
    final formattedTodayFull = 'Hôm nay, $day tháng $month';
    final todayIsoDate = now.toIso8601String().substring(0, 10);

    return AppTimeContext(
      now: now,
      year: year,
      month: month,
      day: day,
      daysInMonth: daysInMonth,
      remainingDays: remainingDays,
      passedDays: passedDays,
      formattedDay: formattedDay,
      formattedMonthYear: formattedMonthYear,
      formattedTodayFull: formattedTodayFull,
      todayIsoDate: todayIsoDate,
    );
  }
}

class AppTimeNotifier extends StateNotifier<AppTimeContext> {
  AppTimeNotifier() : super(AppTimeService.current);

  /// Làm mới thời gian toàn cục (dùng khi app resume hoặc qua 00:00)
  void refresh() {
    final latest = AppTimeService.current;
    if (latest.todayIsoDate != state.todayIsoDate) {
      state = latest;
    }
  }
}

/// Global Riverpod Provider cho Thời Gian Toàn Cục
final appTimeProvider = StateNotifierProvider<AppTimeNotifier, AppTimeContext>((ref) {
  return AppTimeNotifier();
});
