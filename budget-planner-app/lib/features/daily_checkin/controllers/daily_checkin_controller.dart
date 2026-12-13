import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_time_service.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../core/utils/date_helper.dart';
import '../../../models/daily_expense_model.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../budget_setup/controllers/budget_plan_controller.dart';
import 'savings_goals_controller.dart';
import '../services/daily_checkin_service.dart';

final dailyCheckInServiceProvider = Provider<DailyCheckInService>((ref) {
  final dioClient = ref.watch(dioClientProvider);
  return DailyCheckInService(dioClient);
});

class DailyHomeState {
  final double piggyBankSavings;
  final double savingsGoal;
  final List<DailyExpenseModel> expenses;
  final DateTime selectedDate; // Ngay dang xem (mac dinh hom nay)
  final bool isLoading;
  final bool isSyncing;
  final String? errorMessage;

  DailyHomeState({
    this.piggyBankSavings = 0,
    this.savingsGoal = 0,
    this.expenses = const [],
    required this.selectedDate,
    this.isLoading = false,
    this.isSyncing = false,
    this.errorMessage,
  });

  DailyHomeState copyWith({
    double? piggyBankSavings,
    double? savingsGoal,
    List<DailyExpenseModel>? expenses,
    DateTime? selectedDate,
    bool? isLoading,
    bool? isSyncing,
    String? errorMessage,
  }) {
    return DailyHomeState(
      piggyBankSavings: piggyBankSavings ?? this.piggyBankSavings,
      savingsGoal: savingsGoal ?? this.savingsGoal,
      expenses: expenses ?? this.expenses,
      selectedDate: selectedDate ?? this.selectedDate,
      isLoading: isLoading ?? this.isLoading,
      isSyncing: isSyncing ?? this.isSyncing,
      errorMessage: errorMessage,
    );
  }
}

class DailyCheckInController extends StateNotifier<DailyHomeState> {
  final DailyCheckInService _service;
  final OfflineCacheService _cacheService = OfflineCacheService();
  final int _financialGeneration = OfflineCacheService().financialChanges.value;
  final Ref _ref;
  Future<void> _checkInWrites = Future.value();
  int _loadSequence = 0;

  DailyCheckInController(this._service, this._ref)
      : super(DailyHomeState(selectedDate: AppTimeService.current.now)) {
    loadTodayData();
  }

  Future<void> loadTodayData({bool silent = false}) async {
    final sequence = ++_loadSequence;
    final selectedDate = state.selectedDate;
    if (!silent) {
      state = state.copyWith(isLoading: true);
    }
    try {
      await _checkInWrites;
      await _service.syncPendingActions();
      final hasPendingCheckIns = await _hasPendingCheckInsInCurrentMonth();
      if (!mounted || sequence != _loadSequence) return;
      if (!hasPendingCheckIns ||
          _ref.read(budgetPlanControllerProvider).plan == null) {
        await _ref
            .read(budgetPlanControllerProvider.notifier)
            .fetchCurrentPlan();
      }
      if (!mounted || sequence != _loadSequence) return;
      final planState = _ref.read(budgetPlanControllerProvider);
      final homeData =
          await _service.getTodayData(planState.plan, date: selectedDate);

      final currentSavings =
          planState.plan?.savedAmount ?? homeData.piggyBankSavings;
      final currentGoal = (planState.plan?.initialBudget != null &&
              planState.plan!.initialBudget > 0)
          ? planState.plan!.initialBudget
          : (planState.plan?.totalPlanned ?? homeData.savingsGoal);

      if (!mounted || sequence != _loadSequence) return;
      state = state.copyWith(
        piggyBankSavings: currentSavings,
        savingsGoal: currentGoal,
        expenses: homeData.expenses,
        isLoading: false,
      );
    } catch (e) {
      if (!mounted || sequence != _loadSequence) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  /// Chuyển sang xem chi tiêu của một ngày khác (lịch sử).
  Future<void> setSelectedDate(DateTime date) async {
    state = state.copyWith(selectedDate: date, errorMessage: null);
    await loadTodayData();
  }

  Future<void> syncOfflineData() async {
    state = state.copyWith(isSyncing: true);
    try {
      await loadTodayData();
    } finally {
      state = state.copyWith(isSyncing: false);
    }
  }

  Future<bool> processCheckIn({
    required DateTime date,
    required String itemId,
    required String status,
    double? actualAmount,
  }) async {
    if (!DateHelper.isSameDay(date, state.selectedDate)) {
      return false;
    }
    final snapshot =
        state.expenses.where((item) => item.id == itemId).firstOrNull;
    if (snapshot == null) return false;
    final result = await _enqueueCheckIn(date, snapshot, status, actualAmount);
    return result != CheckInSaveResult.rejected;
  }

  Future<CheckInSaveResult> editCheckedInAmount(
    DailyExpenseModel expense,
    double amount,
  ) {
    if (!expense.isCompleted ||
        expense.isUnexpected ||
        expense.id.isEmpty ||
        !amount.isFinite ||
        amount < 0) {
      return Future.value(CheckInSaveResult.rejected);
    }
    return _enqueueCheckIn(
      expense.date,
      expense,
      'completed',
      amount,
      expectedStatus: 'completed',
    );
  }

  Future<CheckInSaveResult> _enqueueCheckIn(
    DateTime date,
    DailyExpenseModel snapshot,
    String status,
    double? actualAmount, {
    String? expectedStatus,
  }) {
    final write = _checkInWrites.then((_) => _processCheckIn(
          date,
          snapshot,
          status,
          actualAmount,
          expectedStatus: expectedStatus,
        ));
    _checkInWrites =
        write.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return write;
  }

  Future<CheckInSaveResult> _processCheckIn(
    DateTime date,
    DailyExpenseModel snapshot,
    String status,
    double? actualAmount, {
    String? expectedStatus,
  }) async {
    if (!mounted) return CheckInSaveResult.rejected;
    final previous = DateHelper.isSameDay(date, state.selectedDate)
        ? state.expenses.where((item) => item.id == snapshot.id).firstOrNull ??
            snapshot
        : snapshot;
    if (expectedStatus != null && previous.status != expectedStatus) {
      return CheckInSaveResult.rejected;
    }
    final current =
        previous.copyWith(status: status, actualAmount: actualAmount);
    if (previous.status == status &&
        previous.spentAmount == current.spentAmount) {
      return CheckInSaveResult.saved;
    }

    _applyCheckInChange(date, previous, current);
    await _cacheCheckInDay(date);

    CheckInSaveResult result;
    try {
      result = await _service.checkInExpense(
        date,
        snapshot.id,
        status,
        actualAmount: status == 'completed' ? current.actualAmount : null,
        expectedStatus: expectedStatus,
      );
    } catch (_) {
      result = CheckInSaveResult.rejected;
    }
    if (!mounted) return result;

    if (result == CheckInSaveResult.rejected) {
      _applyCheckInChange(date, current, previous);
      await _cacheCheckInDay(date);
      return result;
    }

    final now = AppTimeService.current;
    if (date.year == now.year && date.month == now.month) {
      if (result == CheckInSaveResult.queued) {
        final plan = _ref.read(budgetPlanControllerProvider).plan;
        if (plan != null)
          await _cacheService.cacheCurrentPlan(plan,
              generation: _financialGeneration);
      } else {
        final hasPendingCheckIns = await _hasPendingCheckInsInCurrentMonth();
        if (mounted && !hasPendingCheckIns) {
          await _ref
              .read(budgetPlanControllerProvider.notifier)
              .fetchCurrentPlan();
        }
      }
    }
    return result;
  }

  void _applyCheckInChange(
    DateTime date,
    DailyExpenseModel previous,
    DailyExpenseModel current,
  ) {
    final actualDelta = current.spentAmount - previous.spentAmount;
    final savedDelta = (current.isSkipped ? current.amount : 0.0) -
        (previous.isSkipped ? previous.amount : 0.0);
    final now = AppTimeService.current;
    final isCurrentMonth = date.year == now.year && date.month == now.month;

    if (DateHelper.isSameDay(date, state.selectedDate)) {
      state = state.copyWith(
        expenses: [
          for (final item in state.expenses)
            if (item.id == current.id) current else item,
        ],
        piggyBankSavings:
            state.piggyBankSavings + (isCurrentMonth ? savedDelta : 0),
      );
    }
    if (savedDelta != 0) {
      _ref
          .read(savingsGoalsControllerProvider.notifier)
          .addSavingsToActiveGoal(savedDelta);
    }
    if (isCurrentMonth && (actualDelta != 0 || savedDelta != 0)) {
      _ref
          .read(budgetPlanControllerProvider.notifier)
          .incrementActualSpent(actualDelta, savedDelta: savedDelta);
    }
  }

  Future<void> _cacheCheckInDay(DateTime date) async {
    if (!DateHelper.isSameDay(date, AppTimeService.current.now) ||
        !DateHelper.isSameDay(date, state.selectedDate)) {
      return;
    }

    await _cacheService.cacheTodayData(
      expenses: state.expenses,
      piggyBankSavings: state.piggyBankSavings,
      savingsGoal: state.savingsGoal,
      generation: _financialGeneration,
    );
  }

  Future<bool> _hasPendingCheckInsInCurrentMonth() async {
    final month = AppTimeService.current.todayIsoDate.substring(0, 7);
    final actions = await _cacheService.getPendingActions();
    return actions.any((action) =>
        action['type'] == 'check_in' &&
        (action['date'] == null ||
            action['date'].toString().startsWith(month)));
  }

  Future<bool> addUnexpectedExpense(
    double amount,
    String reason, {
    String? category,
  }) async {
    // Ghi đúng vào ngày đang xem (hỗ trợ xem/sửa lịch sử ngày cũ).
    final date = state.selectedDate;

    // Optimistic UI: hiển thị khoản chi phát sinh ngay lập tức không cần chờ mạng
    final tempExpense = DailyExpenseModel(
      id: 'temp_${DateTime.now().millisecondsSinceEpoch}',
      name: reason,
      amount: amount,
      category: category ?? 'other',
      status: 'completed',
      date: date,
      isUnexpected: true,
      note: reason,
    );
    state = state.copyWith(expenses: [...state.expenses, tempExpense]);

    final success = await _service.addUnexpectedExpense(
      amount,
      reason,
      date: date,
      category: category,
    );
    if (!success) {
      // Offline mode: queue unexpected expense (kèm ngày & danh mục để sync đúng)
      await _cacheService.addPendingAction({
        'type': 'unexpected_expense',
        'amount': amount,
        'reason': reason,
        if (category != null) 'category': category,
        'date': date.toIso8601String().substring(0, 10),
      }, generation: _financialGeneration);
    } else {
      // Đồng bộ ngầm để lấy ID thật từ server mà không làm nháy loading
      await loadTodayData(silent: true);
    }
    return true;
  }

  /// Sửa một khoản chi phát sinh (optimistic UI + hàng đợi offline).
  Future<bool> updateUnexpectedExpense(
    String expenseId,
    double oldAmount,
    double newAmount,
    String reason, {
    String? category,
  }) async {
    final date = state.selectedDate;

    // Cập nhật tại chỗ trong danh sách đang hiển thị
    final itemIndex = state.expenses.indexWhere((e) => e.id == expenseId);
    if (itemIndex != -1) {
      final updatedExpenses = List<DailyExpenseModel>.from(state.expenses)
        ..[itemIndex] = state.expenses[itemIndex].copyWith(
          name: reason,
          amount: newAmount,
          category: category,
        );
      state = state.copyWith(expenses: updatedExpenses);
    }

    final success = await _service.updateUnexpectedExpense(
      expenseId,
      newAmount,
      reason,
      date,
      category: category,
    );
    if (!success) {
      await _cacheService.addPendingAction({
        'type': 'update_unexpected',
        'expenseId': expenseId,
        'oldAmount': oldAmount,
        'amount': newAmount,
        'reason': reason,
        if (category != null) 'category': category,
        'date': date.toIso8601String().substring(0, 10),
      }, generation: _financialGeneration);
    }

    if (success) {
      await loadTodayData(silent: true);
    }
    return true;
  }

  /// Xóa một khoản chi phát sinh (optimistic UI + hàng đợi offline).
  Future<bool> deleteUnexpectedExpense(String expenseId) async {
    final date = state.selectedDate;

    state = state.copyWith(
      expenses: state.expenses.where((e) => e.id != expenseId).toList(),
    );

    final success = await _service.deleteUnexpectedExpense(expenseId, date);
    if (!success) {
      await _cacheService.addPendingAction({
        'type': 'delete_unexpected',
        'expenseId': expenseId,
        'date': date.toIso8601String().substring(0, 10),
      }, generation: _financialGeneration);
    } else {
      await loadTodayData(silent: true);
    }
    return true;
  }
}

final dailyCheckInControllerProvider =
    StateNotifierProvider<DailyCheckInController, DailyHomeState>((ref) {
  final service = ref.watch(dailyCheckInServiceProvider);
  return DailyCheckInController(service, ref);
});
