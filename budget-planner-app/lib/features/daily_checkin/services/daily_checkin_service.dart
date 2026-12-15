import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/constants/expense_categories.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/app_time_service.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../core/utils/date_helper.dart';
import '../../../models/daily_expense_model.dart';
import '../../../models/budget_plan_model.dart';

enum CheckInSaveResult { saved, queued, rejected }

class DailyCheckInService {
  final DioClient _dioClient;
  final OfflineCacheService _cacheService = OfflineCacheService();
  final int _financialGeneration = OfflineCacheService().cacheGeneration;

  DailyCheckInService(this._dioClient);

  Future<DailyHomeData> getTodayData(BudgetPlanModel? plan,
      {DateTime? date}) async {
    final targetDate = date ?? AppTimeService.current.now;
    final dateStr = targetDate.toIso8601String().substring(0, 10);
    final isToday =
        DateHelper.isSameDay(targetDate, AppTimeService.current.now);
    if (isToday) {
      final actions = await _cacheService.getPendingActions();
      if (actions.any((action) =>
          action['type'] == 'check_in' && action['date'] == dateStr)) {
        final cached = await _cacheService.getCachedTodayData();
        if (cached != null) return cached;
      }
    }

    try {
      final response = await _dioClient.dio.get(
        ApiEndpoints.todayExpenses,
        queryParameters: {'date': dateStr},
      );
      final responseData = response.data['data'];

      // Backend trả items kèm DailyLog — dùng ngày của log để hiển thị lịch sử đúng.
      final DateTime logDate = responseData['date'] != null
          ? DateTime.tryParse('${responseData['date']}') ?? targetDate
          : targetDate;

      final expenses =
          (responseData['items'] as List<dynamic>? ?? const <dynamic>[])
              .map((e) => DailyExpenseModel.fromJson(
                    Map<String, dynamic>.from(e as Map)
                      ..['date'] = responseData['date'],
                  ))
              .toList();

      // Khoản chi phát sinh cũng cần hiển thị trên home (hỗ trợ Sửa/Xóa).
      for (final e in (responseData['unexpectedExpenses'] as List<dynamic>? ??
          const <dynamic>[])) {
        final m = Map<String, dynamic>.from(e as Map);
        final reason = (m['reason'] ?? 'Phát sinh') as String;
        final rawCat = (m['category'] as String?)?.trim() ?? '';
        final resolvedCat =
            (rawCat.isEmpty || rawCat == 'general' || rawCat == 'unexpected')
                ? ExpenseCategory.detect(reason).id
                : rawCat;
        expenses.add(DailyExpenseModel(
          id: (m['id'] ?? '') as String,
          name: reason,
          amount: (m['amount'] as num?)?.toDouble() ?? 0.0,
          category: resolvedCat,
          status: 'completed',
          date: logDate,
          isUnexpected: true,
        ));
      }

      final piggySavings = plan?.savedAmount ?? 0.0;
      // Use initialBudget as the goal (how much user had available this month)
      // If not set, fall back to totalPlanned
      final savingsGoal =
          (plan?.initialBudget != null && plan!.initialBudget > 0)
              ? plan.initialBudget
              : (plan?.totalPlanned ?? 0.0);

      final data = DailyHomeData(
        piggyBankSavings: piggySavings,
        savingsGoal: savingsGoal,
        expenses: expenses,
      );

      // Chỉ cache dữ liệu hôm nay để dùng offline; ngày khác dựa trên mạng
      if (isToday) {
        await _cacheService.cacheTodayData(
          expenses: expenses,
          piggyBankSavings: piggySavings,
          savingsGoal: savingsGoal,
          generation: _financialGeneration,
        );
      }

      return data;
    } catch (e) {
      debugPrint(
          '[DailyCheckInService] Network fetch failed, trying local offline cache: $e');
      final now = AppTimeService.current.now;
      final isToday = DateHelper.isSameDay(targetDate, now);

      if (!isToday) {
        return DailyHomeData(
          piggyBankSavings: plan?.savedAmount ?? 0,
          savingsGoal: plan?.totalPlanned ?? 0,
          expenses: const [],
        );
      }

      // 1. Try reading from offline cache (chỉ cho ngày hôm nay)
      final cachedData = await _cacheService.getCachedTodayData();
      if (cachedData != null) {
        debugPrint(
            '[DailyCheckInService] Loaded ${cachedData.expenses.length} expenses from offline cache');
        return cachedData;
      }

      // 2. Offline generation fallback based on Master Plan
      final List<DailyExpenseModel> localExpenses =
          (plan != null && plan.dailyRoutines.isNotEmpty)
              ? plan.dailyRoutines
                  .map((routine) => DailyExpenseModel(
                        id: 'daily_${routine.id}_${now.day}',
                        name: routine.name,
                        amount: routine.amount,
                        category: ExpenseCategory.detect(routine.name).id,
                        status: 'pending',
                        date: now,
                      ))
                  .toList()
              : <DailyExpenseModel>[];

      final fallbackData = DailyHomeData(
        piggyBankSavings: plan?.savedAmount ?? 0,
        savingsGoal: plan?.totalPlanned ?? 0,
        expenses: localExpenses,
      );

      if (localExpenses.isNotEmpty) {
        await _cacheService.cacheTodayData(
          expenses: localExpenses,
          piggyBankSavings: fallbackData.piggyBankSavings,
          savingsGoal: fallbackData.savingsGoal,
          generation: _financialGeneration,
        );
      }

      return fallbackData;
    }
  }

  Future<CheckInSaveResult> checkInExpense(
    DateTime date,
    String itemId,
    String status, {
    double? actualAmount,
    String? expectedStatus,
  }) async {
    if (_financialGeneration != _cacheService.cacheGeneration) {
      return CheckInSaveResult.rejected;
    }
    final action = <String, dynamic>{
      'type': 'check_in',
      'itemId': itemId,
      'status': status,
      'date': date.toIso8601String().substring(0, 10),
      if (actualAmount != null) 'actualAmount': actualAmount,
      if (expectedStatus != null) 'expectedStatus': expectedStatus,
    };

    await syncPendingActions();
    if (_financialGeneration != _cacheService.cacheGeneration) {
      return CheckInSaveResult.rejected;
    }
    final queued = await _cacheService.getPendingActions();
    if (!queued.any((entry) =>
        entry['type'] == 'check_in' &&
        _checkInKey(entry) == _checkInKey(action))) {
      try {
        await _sendCheckIn(action);
        return CheckInSaveResult.saved;
      } on DioException catch (error) {
        final statusCode = error.response?.statusCode;
        if (statusCode != null &&
            statusCode >= 400 &&
            statusCode < 500 &&
            statusCode != 408 &&
            statusCode != 429) {
          return CheckInSaveResult.rejected;
        }
      }
    }

    final persisted = await _cacheService.addPendingAction(
      action,
      generation: _financialGeneration,
    );
    return persisted ? CheckInSaveResult.queued : CheckInSaveResult.rejected;
  }

  (Object?, Object?) _checkInKey(Map<String, dynamic> action) =>
      (action['date'], action['itemId']);

  Future<Response<dynamic>> _sendCheckIn(Map<String, dynamic> action) {
    return _dioClient.dio.patch(
      ApiEndpoints.checkInExpense,
      queryParameters: action['date'] != null ? {'date': action['date']} : null,
      data: {
        'itemId': action['itemId'],
        'status': action['status'],
        if (action['actualAmount'] != null)
          'actualAmount': action['actualAmount'],
        if (action['expectedStatus'] != null)
          'expectedStatus': action['expectedStatus'],
      },
    );
  }

  Future<bool> addUnexpectedExpense(
    double amount,
    String reason, {
    DateTime? date,
    String? category,
  }) async {
    try {
      await _dioClient.dio.post(
        ApiEndpoints.unexpectedExpense,
        queryParameters: date != null
            ? {'date': date.toIso8601String().substring(0, 10)}
            : null,
        data: {
          'amount': amount,
          'reason': reason,
          if (category != null && category.isNotEmpty) 'category': category,
        },
      );
      return true;
    } catch (e) {
      debugPrint(
          '[DailyCheckInService] Direct addUnexpectedExpense failed (offline mode): $e');
      return false;
    }
  }

  /// Sửa một khoản chi phát sinh đã ghi nhận (PUT /daily/unexpected-expense/:id).
  Future<bool> updateUnexpectedExpense(
    String expenseId,
    double amount,
    String reason,
    DateTime date, {
    String? category,
  }) async {
    final dateStr = date.toIso8601String().substring(0, 10);
    try {
      await _dioClient.dio.put(
        '${ApiEndpoints.unexpectedExpense}/$expenseId',
        queryParameters: {'date': dateStr},
        data: {
          'amount': amount,
          'reason': reason,
          if (category != null && category.isNotEmpty) 'category': category,
        },
      );
      return true;
    } catch (e) {
      debugPrint(
          '[DailyCheckInService] updateUnexpectedExpense failed (offline mode): $e');
      return false;
    }
  }

  /// Xóa một khoản chi phát sinh (DELETE /daily/unexpected-expense/:id).
  Future<bool> deleteUnexpectedExpense(String expenseId, DateTime date) async {
    final dateStr = date.toIso8601String().substring(0, 10);
    try {
      await _dioClient.dio.delete(
        '${ApiEndpoints.unexpectedExpense}/$expenseId',
        queryParameters: {'date': dateStr},
      );
      return true;
    } catch (e) {
      debugPrint(
          '[DailyCheckInService] deleteUnexpectedExpense failed (offline mode): $e');
      return false;
    }
  }

  Future<void>? _pendingSync;

  Future<void> syncPendingActions() {
    return _pendingSync ??= _syncPendingActionsInternal().whenComplete(() {
      _pendingSync = null;
    });
  }

  Future<void> _syncPendingActionsInternal() async {
    final actions = await _cacheService.getPendingActions();
    if (actions.isEmpty) return;

    final synced = <Map<String, dynamic>>[];
    final blockedCheckIns = <(Object?, Object?)>{};
    for (final action in actions) {
      if (_financialGeneration != _cacheService.cacheGeneration) return;
      final checkIn = action['type'] == 'check_in';
      if (checkIn && blockedCheckIns.contains(_checkInKey(action))) continue;
      bool success = false;
      try {
        if (checkIn) {
          final res = await _sendCheckIn(action);
          success = res.statusCode == 200 || res.statusCode == 201;
        } else if (action['type'] == 'unexpected_expense') {
          final res = await _dioClient.dio.post(
            ApiEndpoints.unexpectedExpense,
            queryParameters:
                action['date'] != null ? {'date': action['date']} : null,
            data: {
              'amount': action['amount'],
              'reason': action['reason'],
              if (action['category'] != null) 'category': action['category'],
            },
          );
          success = res.statusCode == 200 || res.statusCode == 201;
        } else if (action['type'] == 'update_unexpected') {
          final res = await _dioClient.dio.put(
            '${ApiEndpoints.unexpectedExpense}/${action['expenseId']}',
            queryParameters:
                action['date'] != null ? {'date': action['date']} : null,
            data: {
              'amount': action['amount'],
              'reason': action['reason'],
              if (action['category'] != null) 'category': action['category'],
            },
          );
          success = res.statusCode == 200 || res.statusCode == 201;
        } else if (action['type'] == 'delete_unexpected') {
          final res = await _dioClient.dio.delete(
            '${ApiEndpoints.unexpectedExpense}/${action['expenseId']}',
            queryParameters:
                action['date'] != null ? {'date': action['date']} : null,
          );
          success = res.statusCode == 200 || res.statusCode == 201;
        }
      } catch (err) {
        final code = err is DioException ? err.response?.statusCode : null;
        if (checkIn && action['expectedStatus'] == 'completed' && code == 409) {
          // Another check-in changed the status first. Retrying would keep
          // blocking later actions for this item.
          synced.add(action);
          continue;
        }
        debugPrint(
            '[DailyCheckInService] Sync action failed, keeping in queue: $err');
      }

      if (success) {
        synced.add(action);
      } else if (checkIn) {
        blockedCheckIns.add(_checkInKey(action));
      }
    }

    if (synced.isNotEmpty) {
      await _cacheService.removeSyncedActions(
        synced,
        generation: _financialGeneration,
      );
    }
  }
}
