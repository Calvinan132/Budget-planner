import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_time_service.dart';
import '../../../models/daily_expense_model.dart';
import '../../../models/report_model.dart';
import '../../auth/controllers/auth_controller.dart';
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
  int _requestSeq = 0;

  HistoryTimelineController(this._service) : super(const HistoryTimelineState());

  Future<void> loadHistory(int month, int year) async {
    final seq = ++_requestSeq;
    state = const HistoryTimelineState(isLoading: true);
    try {
      final history = await _service.getHistoryTimeline(month, year);
      if (!mounted || seq != _requestSeq) return;
      state = HistoryTimelineState(history: history, isLoading: false);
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

final historyTimelineControllerProvider =
    StateNotifierProvider.autoDispose<HistoryTimelineController, HistoryTimelineState>((ref) {
  final service = ref.watch(reportServiceProvider);
  return HistoryTimelineController(service);
});
