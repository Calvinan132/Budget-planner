import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/daily_expense_model.dart';
import '../../models/budget_plan_model.dart';
import 'app_time_service.dart';

class OfflineCacheService {
  static const String _keyDailyExpenses = 'offline_daily_expenses';
  static const String _keyPiggySavings = 'offline_piggy_savings';
  static const String _keySavingsGoal = 'offline_savings_goal';
  static const String _keyDailyDate = 'offline_daily_date';
  static const String _keyCurrentPlan = 'offline_current_plan';
  static const String _keyPendingActions = 'offline_pending_actions';
  static const String _keyCacheOwnerUid = 'offline_cache_owner_uid';
  static const savingsGoalsKey = 'budget_planner_savings_goals_v1';
  static const customCategoriesKey = 'budget_planner_custom_categories_v1';
  static const List<String> _financialCacheKeys = [
    _keyDailyExpenses,
    _keyDailyDate,
    _keyPiggySavings,
    _keySavingsGoal,
    _keyCurrentPlan,
    _keyPendingActions,
    savingsGoalsKey,
  ];
  static const financialVersionHeader = 'x-financial-data-version';
  static const _initialFinancialVersion = '0';

  static final OfflineCacheService _instance = OfflineCacheService._internal();
  factory OfflineCacheService() => _instance;
  OfflineCacheService._internal();

  Future<void> _queueLock = Future.value();
  final financialChanges = ValueNotifier<int>(0);
  int _sessionGeneration = 0;

  int get cacheGeneration => financialChanges.value + _sessionGeneration;

  /// Cache today's expenses and balance
  Future<void> cacheTodayData({
    required List<DailyExpenseModel> expenses,
    required double piggyBankSavings,
    required double savingsGoal,
    int? generation,
  }) {
    final todayStr = AppTimeService.current.todayIsoDate;
    final expensesJson = jsonEncode(expenses.map((e) => e.toJson()).toList());

    return _writeFinancialCache(generation, (prefs) async {
      await prefs.setString(_keyDailyExpenses, expensesJson);
      await prefs.setDouble(_keyPiggySavings, piggyBankSavings);
      await prefs.setDouble(_keySavingsGoal, savingsGoal);
      await prefs.setString(_keyDailyDate, todayStr);
    });
  }

  /// Retrieve cached today data if available
  Future<DailyHomeData?> getCachedTodayData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedDate = prefs.getString(_keyDailyDate);
      final todayStr = AppTimeService.current.todayIsoDate;

      // Only return if cache is from today
      if (cachedDate != todayStr) {
        return null;
      }

      final expensesJson = prefs.getString(_keyDailyExpenses);
      final piggySavings = prefs.getDouble(_keyPiggySavings) ?? 0.0;
      final savingsGoal = prefs.getDouble(_keySavingsGoal) ?? 0.0;

      if (expensesJson == null) return null;

      final List<dynamic> list = jsonDecode(expensesJson);
      final expenses = list
          .map((e) => DailyExpenseModel.fromJson(e as Map<String, dynamic>))
          .toList();

      return DailyHomeData(
        piggyBankSavings: piggySavings,
        savingsGoal: savingsGoal,
        expenses: expenses,
      );
    } catch (e) {
      debugPrint('[OfflineCacheService] getCachedTodayData error: $e');
      return null;
    }
  }

  /// Cache master budget plan
  Future<void> cacheCurrentPlan(BudgetPlanModel plan, {int? generation}) {
    return _writeFinancialCache(generation, (prefs) async {
      await prefs.setString(_keyCurrentPlan, jsonEncode(plan.toJson()));
    });
  }

  Future<void> cacheSavingsGoals(String goals, {required int generation}) {
    return _writeFinancialCache(generation, (prefs) async {
      await prefs.setString(savingsGoalsKey, goals);
    });
  }

  Future<void> _writeFinancialCache(
    int? generation,
    Future<void> Function(SharedPreferences) write,
  ) {
    final savedGeneration = generation ?? cacheGeneration;
    _queueLock = _queueLock.then((_) async {
      if (savedGeneration != cacheGeneration) return;
      try {
        await write(await SharedPreferences.getInstance());
      } catch (error) {
        debugPrint('[OfflineCacheService] Cache write failed: $error');
      }
    });
    return _queueLock;
  }

  /// Retrieve cached master budget plan
  Future<BudgetPlanModel?> getCachedCurrentPlan() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final planJson = prefs.getString(_keyCurrentPlan);
      if (planJson == null) return null;
      return BudgetPlanModel.fromJson(jsonDecode(planJson));
    } catch (e) {
      debugPrint('[OfflineCacheService] getCachedCurrentPlan error: $e');
      return null;
    }
  }

  /// Enqueue an action to be synchronized when back online (serialized to avoid race conditions)
  Future<bool> addPendingAction(Map<String, dynamic> action,
      {int? generation}) {
    final savedGeneration = generation ?? cacheGeneration;
    final entry = Map<String, dynamic>.from(action)
      ..['createdAt'] = DateTime.now().toIso8601String();
    final write = _queueLock.then((_) async {
      if (savedGeneration != cacheGeneration) return false;
      try {
        final prefs = await SharedPreferences.getInstance();
        final actions = await getPendingActions();
        actions.add(entry);
        final saved =
            await prefs.setString(_keyPendingActions, jsonEncode(actions));
        debugPrint(
            '[OfflineCacheService] Enqueued offline action: ${entry['type']} (Total: ${actions.length})');
        return saved;
      } catch (e) {
        debugPrint('[OfflineCacheService] addPendingAction error: $e');
        return false;
      }
    });
    _queueLock = write.then<void>((_) {});
    return write;
  }

  Future<String> financialVersion(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('financial_version_$uid') ??
        _initialFinancialVersion;
  }

  Future<bool> updateFinancialVersion({
    required String uid,
    required String expected,
    required String received,
  }) {
    final update = _queueLock.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final key = 'financial_version_$uid';
      final current = prefs.getString(key) ?? _initialFinancialVersion;
      if (current == received) return true;
      if (current != expected) return false;

      for (final cacheKey in _financialCacheKeys) {
        if (prefs.containsKey(cacheKey) && !await prefs.remove(cacheKey)) {
          throw StateError('Could not clear financial data');
        }
      }
      if (!await prefs.setString(key, received)) {
        throw StateError('Could not save the financial data version');
      }
      financialChanges.value++;
      return true;
    });
    _queueLock =
        update.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return update;
  }

  /// Clear cached financial data on sign-out while serializing with pending
  /// writes and rejecting any stale in-flight writes from the previous account.
  /// Device-level preferences (theme, FCM setting) and per-uid financial
  /// versions are preserved.
  Future<void> clearSessionCache() {
    _sessionGeneration++;
    final clear = _queueLock.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      for (final cacheKey in [
        ..._financialCacheKeys,
        _keyCacheOwnerUid,
        customCategoriesKey,
      ]) {
        await prefs.remove(cacheKey);
      }
    });
    _queueLock =
        clear.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return clear;
  }

  /// Ensures local financial cache belongs to [uid]. If cached data belongs to
  /// a different account, bumps the session generation and clears it.
  Future<void> ensureCacheOwner(String uid) {
    final check = _queueLock.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final owner = prefs.getString(_keyCacheOwnerUid);
      var belongsToAnotherUser = owner != null && owner != uid;
      if (!belongsToAnotherUser && owner == null) {
        final planJson = prefs.getString(_keyCurrentPlan);
        if (planJson != null) {
          try {
            final decoded = jsonDecode(planJson);
            final id = decoded is Map ? decoded['id'] as String? : null;
            if (id != null &&
                id.isNotEmpty &&
                !id.startsWith('${uid}_') &&
                !id.startsWith('$uid~')) {
              belongsToAnotherUser = true;
            }
          } catch (_) {
            belongsToAnotherUser = true;
          }
        }
      }
      if (belongsToAnotherUser) {
        _sessionGeneration++;
        for (final cacheKey in _financialCacheKeys) {
          await prefs.remove(cacheKey);
        }
      }
      await prefs.setString(_keyCacheOwnerUid, uid);
    });
    _queueLock =
        check.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return check;
  }

  /// Get all pending offline actions
  Future<List<Map<String, dynamic>>> getPendingActions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final actionsJson = prefs.getString(_keyPendingActions);
      if (actionsJson == null) return [];
      final List<dynamic> list = jsonDecode(actionsJson);
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> removeSyncedActions(List<Map<String, dynamic>> synced,
      {int? generation}) {
    final savedGeneration = generation ?? cacheGeneration;
    final savedActions = synced.map(jsonEncode).toSet();
    _queueLock = _queueLock.then((_) async {
      if (savedGeneration != cacheGeneration) return;
      try {
        final prefs = await SharedPreferences.getInstance();
        final actions = await getPendingActions();
        actions
            .removeWhere((action) => savedActions.contains(jsonEncode(action)));
        await prefs.setString(_keyPendingActions, jsonEncode(actions));
      } catch (e) {
        debugPrint('[OfflineCacheService] Could not remove synced actions: $e');
      }
    });
    return _queueLock;
  }
}
