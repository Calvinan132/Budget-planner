import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/expense_categories.dart';
import '../../../core/services/app_time_service.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../core/utils/date_helper.dart';
import '../../../models/daily_expense_model.dart';
import '../../../models/report_model.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../daily_checkin/controllers/daily_checkin_controller.dart';
import '../../daily_checkin/services/daily_checkin_service.dart';
import '../services/report_service.dart';

enum StatsPeriod { week, month, year }

enum StatsChartType { bar, pie, line }

class StatsBucket {
  final String label;
  final String fullLabel;
  final double amount;

  const StatsBucket({
    required this.label,
    required this.fullLabel,
    required this.amount,
  });
}

class PieSliceData {
  final String label;
  final double amount;
  final Color color;

  const PieSliceData({
    required this.label,
    required this.amount,
    required this.color,
  });
}

(DateTime, DateTime) statsDateRange(StatsPeriod period, DateTime anchor) {
  final clean = DateTime(anchor.year, anchor.month, anchor.day);
  switch (period) {
    case StatsPeriod.week:
      final monday = clean.subtract(Duration(days: clean.weekday - 1));
      final sunday = monday.add(const Duration(days: 6));
      return (monday, sunday);
    case StatsPeriod.month:
      final start = DateTime(clean.year, clean.month, 1);
      final end = DateTime(clean.year, clean.month + 1, 0);
      return (start, end);
    case StatsPeriod.year:
      final start = DateTime(clean.year, 1, 1);
      final end = DateTime(clean.year, 12, 31);
      return (start, end);
  }
}

List<DailyExpenseModel> filterSpentExpenses(
  List<DailyExpenseModel> history, {
  String? categoryId,
}) {
  return history.where((e) {
    final isSpent = e.status == 'completed' || e.isUnexpected;
    if (!isSpent || e.spentAmount <= 0) return false;
    if (categoryId != null && e.categoryInfo.id != categoryId) return false;
    return true;
  }).toList();
}

List<StatsBucket> buildTimeBuckets(
  List<DailyExpenseModel> history, {
  required StatsPeriod period,
  required DateTime anchorDate,
  String? categoryId,
}) {
  final spent = filterSpentExpenses(history, categoryId: categoryId);
  final (start, end) = statsDateRange(period, anchorDate);

  switch (period) {
    case StatsPeriod.week:
      const labels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
      final totals = List<double>.filled(7, 0.0);
      for (final item in spent) {
        final d = DateTime(item.date.year, item.date.month, item.date.day);
        final diff = d.difference(start).inDays;
        if (diff >= 0 && diff < 7) {
          totals[diff] += item.spentAmount;
        }
      }
      return List.generate(7, (i) {
        final day = start.add(Duration(days: i));
        return StatsBucket(
          label: labels[i],
          fullLabel: '${labels[i]} (${day.day}/${day.month})',
          amount: totals[i],
        );
      });

    case StatsPeriod.month:
      final daysInMonth = end.day;
      final totals = List<double>.filled(daysInMonth, 0.0);
      for (final item in spent) {
        if (item.date.year == start.year &&
            item.date.month == start.month &&
            item.date.day >= 1 &&
            item.date.day <= daysInMonth) {
          totals[item.date.day - 1] += item.spentAmount;
        }
      }
      return List.generate(daysInMonth, (i) {
        final day = i + 1;
        return StatsBucket(
          label: '$day',
          fullLabel: 'Ngày $day/${start.month}',
          amount: totals[i],
        );
      });

    case StatsPeriod.year:
      final totals = List<double>.filled(12, 0.0);
      for (final item in spent) {
        if (item.date.year == start.year &&
            item.date.month >= 1 &&
            item.date.month <= 12) {
          totals[item.date.month - 1] += item.spentAmount;
        }
      }
      return List.generate(12, (i) {
        final m = i + 1;
        return StatsBucket(
          label: 'T$m',
          fullLabel: 'Tháng $m/${start.year}',
          amount: totals[i],
        );
      });
  }
}

List<PieSliceData> buildPieSlices(
  List<DailyExpenseModel> history, {
  String? categoryId,
}) {
  final allSpent = filterSpentExpenses(history);
  if (allSpent.isEmpty) return const [];

  if (categoryId != null) {
    final targetCat = ExpenseCategory.fromId(categoryId);
    double selectedSum = 0;
    double othersSum = 0;
    for (final item in allSpent) {
      if (item.categoryInfo.id == categoryId) {
        selectedSum += item.spentAmount;
      } else {
        othersSum += item.spentAmount;
      }
    }
    if (selectedSum <= 0) return const [];
    return [
      PieSliceData(
        label: targetCat.name,
        amount: selectedSum,
        color: targetCat.color,
      ),
      if (othersSum > 0)
        const PieSliceData(
          label: 'Các mục khác',
          amount: 0, // replaced below
          color: Color(0xFF94A3B8),
        ),
    ].map((s) {
      if (s.label == 'Các mục khác') {
        return PieSliceData(label: s.label, amount: othersSum, color: s.color);
      }
      return s;
    }).toList();
  }

  final Map<String, double> byCat = {};
  for (final item in allSpent) {
    final id = item.categoryInfo.id;
    byCat[id] = (byCat[id] ?? 0) + item.spentAmount;
  }
  final slices = byCat.entries.map((entry) {
    final cat = ExpenseCategory.fromId(entry.key);
    return PieSliceData(label: cat.name, amount: entry.value, color: cat.color);
  }).toList()
    ..sort((a, b) => b.amount.compareTo(a.amount));
  return slices;
}

final reportServiceProvider = Provider<ReportService>((ref) {
  final dioClient = ref.watch(dioClientProvider);
  return ReportService(dioClient);
});

class MonthlyReportState {
  final MonthlyReportModel? report;
  final List<DailyExpenseModel> history;
  final StatsPeriod period;
  final StatsChartType chartType;
  final String? selectedCategoryId;
  final DateTime anchorDate;
  final bool isLoading;
  final String? errorMessage;

  MonthlyReportState({
    this.report,
    this.history = const [],
    this.period = StatsPeriod.month,
    this.chartType = StatsChartType.bar,
    this.selectedCategoryId,
    DateTime? anchorDate,
    this.isLoading = false,
    this.errorMessage,
  }) : anchorDate = anchorDate ?? AppTimeService.current.now;

  MonthlyReportState copyWith({
    MonthlyReportModel? report,
    List<DailyExpenseModel>? history,
    StatsPeriod? period,
    StatsChartType? chartType,
    String? selectedCategoryId,
    bool clearCategory = false,
    DateTime? anchorDate,
    bool? isLoading,
    String? errorMessage,
  }) {
    return MonthlyReportState(
      report: report ?? this.report,
      history: history ?? this.history,
      period: period ?? this.period,
      chartType: chartType ?? this.chartType,
      selectedCategoryId:
          clearCategory ? null : (selectedCategoryId ?? this.selectedCategoryId),
      anchorDate: anchorDate ?? this.anchorDate,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class MonthlyReportController extends StateNotifier<MonthlyReportState> {
  final ReportService _service;
  int _requestSeq = 0;

  MonthlyReportController(this._service) : super(MonthlyReportState()) {
    final appTime = AppTimeService.current;
    loadReport(appTime.month, appTime.year);
  }

  Future<void> loadReport(int month, int year) async {
    final anchor = DateTime(year, month, AppTimeService.current.day);
    state = state.copyWith(anchorDate: anchor);
    await _loadForCurrentFilter(reportMonth: month, reportYear: year);
  }

  Future<void> setPeriod(StatsPeriod period) async {
    if (state.period == period) return;
    state = state.copyWith(period: period, errorMessage: null);
    await _loadForCurrentFilter();
  }

  void setChartType(StatsChartType chartType) {
    if (state.chartType == chartType) return;
    state = state.copyWith(chartType: chartType);
  }

  void setCategory(String? categoryId) {
    state = state.copyWith(
      selectedCategoryId: categoryId,
      clearCategory: categoryId == null,
    );
  }

  Future<void> shiftPeriod(int delta) async {
    final current = state.anchorDate;
    final DateTime next;
    switch (state.period) {
      case StatsPeriod.week:
        next = current.add(Duration(days: 7 * delta));
      case StatsPeriod.month:
        next = DateTime(current.year, current.month + delta, 1);
      case StatsPeriod.year:
        next = DateTime(current.year + delta, current.month, 1);
    }
    state = state.copyWith(anchorDate: next, errorMessage: null);
    await _loadForCurrentFilter();
  }

  Future<void> refresh() => _loadForCurrentFilter();

  Future<void> _loadForCurrentFilter({int? reportMonth, int? reportYear}) async {
    final seq = ++_requestSeq;
    final appTime = AppTimeService.current;
    final targetMonth = reportMonth ?? appTime.month;
    final targetYear = reportYear ?? appTime.year;
    final (start, end) = statsDateRange(state.period, state.anchorDate);

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final results = await Future.wait<dynamic>([
        _service.getMonthlyReport(targetMonth, targetYear),
        _service.getHistoryByDateRange(start, end),
      ]);
      if (!mounted || seq != _requestSeq) return;
      state = state.copyWith(
        report: results[0] as MonthlyReportModel,
        history: results[1] as List<DailyExpenseModel>,
        isLoading: false,
      );
    } catch (e) {
      if (!mounted || seq != _requestSeq) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }
}

final monthlyReportControllerProvider =
    StateNotifierProvider<MonthlyReportController, MonthlyReportState>((ref) {
  final service = ref.watch(reportServiceProvider);
  return MonthlyReportController(service);
});

class HistoryTimelineState {
  final List<DailyExpenseModel> history;
  final bool isLoading;
  final String? errorMessage;

  const HistoryTimelineState({
    this.history = const [],
    this.isLoading = false,
    this.errorMessage,
  });
}

class HistoryTimelineController extends StateNotifier<HistoryTimelineState> {
  final ReportService _service;
  final Future<CheckInSaveResult> Function(DailyExpenseModel, double)
      _saveAmount;
  int _requestSeq = 0;

  HistoryTimelineController(this._service, this._saveAmount)
      : super(const HistoryTimelineState());

  Future<CheckInSaveResult> editAmount(
      DailyExpenseModel expense, double amount) async {
    final result = await _saveAmount(expense, amount);
    if (!mounted || result == CheckInSaveResult.rejected) return result;
    state = HistoryTimelineState(
      history: [
        for (final item in state.history)
          if (item.id == expense.id &&
              DateHelper.isSameDay(item.date, expense.date))
            item.copyWith(actualAmount: amount)
          else
            item,
      ],
      isLoading: state.isLoading,
      errorMessage: state.errorMessage,
    );
    return result;
  }

  Future<void> loadHistory(int month, int year) async {
    final seq = ++_requestSeq;
    state = const HistoryTimelineState(isLoading: true);
    try {
      final history = await _service.getHistoryTimeline(month, year);
      final actions = await OfflineCacheService().getPendingActions();
      final indexes = {
        for (final (index, item) in history.indexed)
          (item.date.toIso8601String().substring(0, 10), item.id): index,
      };
      final visible = [...history];
      for (final action in actions) {
        if (action['type'] != 'check_in') continue;
        final index = indexes[(action['date'], action['itemId'])];
        if (index == null) continue;
        final expense = visible[index];
        final expectedStatus = action['expectedStatus'];
        if (expense.isUnexpected ||
            (expectedStatus != null && expense.status != expectedStatus)) {
          continue;
        }
        visible[index] = expense.copyWith(
          status: action['status'] as String?,
          actualAmount: (action['actualAmount'] as num?)?.toDouble(),
        );
      }
      if (!mounted || seq != _requestSeq) return;
      state = HistoryTimelineState(history: visible, isLoading: false);
    } catch (e) {
      if (!mounted || seq != _requestSeq) return;
      state = HistoryTimelineState(
        history: const [],
        isLoading: false,
        errorMessage: e.toString(),
      );
    }
  }
}

final historyTimelineControllerProvider = StateNotifierProvider.autoDispose<
    HistoryTimelineController, HistoryTimelineState>((ref) {
  final service = ref.watch(reportServiceProvider);
  return HistoryTimelineController(
    service,
    (expense, amount) => ref
        .read(dailyCheckInControllerProvider.notifier)
        .editCheckedInAmount(expense, amount),
  );
});
