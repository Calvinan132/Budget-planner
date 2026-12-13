import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_time_service.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../core/utils/date_helper.dart';
import '../../../models/daily_expense_model.dart';
import '../../../models/report_model.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../daily_checkin/controllers/daily_checkin_controller.dart';
import '../../daily_checkin/services/daily_checkin_service.dart';
import '../services/report_service.dart';

final reportServiceProvider = Provider<ReportService>((ref) {
  final dioClient = ref.watch(dioClientProvider);
  return ReportService(dioClient);
});

class MonthlyReportState {
  final MonthlyReportModel? report;
  final List<DailyExpenseModel> history;
  final bool isLoading;
  final String? errorMessage;

  MonthlyReportState({
    this.report,
    this.history = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  MonthlyReportState copyWith({
    MonthlyReportModel? report,
    List<DailyExpenseModel>? history,
    bool? isLoading,
    String? errorMessage,
  }) {
    return MonthlyReportState(
      report: report ?? this.report,
      history: history ?? this.history,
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
    final seq = ++_requestSeq;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final results = await Future.wait<dynamic>([
        _service.getMonthlyReport(month, year),
        _service.getHistoryTimeline(month, year),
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
