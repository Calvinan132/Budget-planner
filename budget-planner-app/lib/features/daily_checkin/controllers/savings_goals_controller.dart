import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../models/savings_goal_model.dart';
import '../../auth/controllers/auth_controller.dart';

class SavingsGoalsState {
  final List<SavingsGoalModel> goals;
  final bool isLoading;

  const SavingsGoalsState({
    this.goals = const [],
    this.isLoading = false,
  });

  SavingsGoalModel? get activeGoal {
    try {
      return goals.firstWhere((g) => g.isActive);
    } catch (_) {
      return goals.isNotEmpty ? goals.first : null;
    }
  }

  SavingsGoalsState copyWith({
    List<SavingsGoalModel>? goals,
    bool? isLoading,
  }) {
    return SavingsGoalsState(
      goals: goals ?? this.goals,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class SavingsGoalsController extends StateNotifier<SavingsGoalsState> {
  static const _storageKey = OfflineCacheService.savingsGoalsKey;
  final DioClient _dioClient;
  final int _financialGeneration = OfflineCacheService().financialChanges.value;

  SavingsGoalsController(this._dioClient)
      : super(const SavingsGoalsState(isLoading: true)) {
    loadGoals();
  }

  Future<void> loadGoals() async {
    // 1. Hiển thị ngay từ cache cục bộ (hoặc mặc định) để UI không bao giờ bị chặn chờ mạng
    bool loadedFromLocal = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null) {
        final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
        final goals = list
            .map((e) =>
                SavingsGoalModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        if (mounted) {
          state = state.copyWith(goals: goals, isLoading: false);
        }
        loadedFromLocal = true;
      }
    } catch (e) {
      debugPrint('[SavingsGoalsController] Local load failed: $e');
    }

    if (!loadedFromLocal) {
      final defaults = SavingsGoalModel.defaultGoals();
      if (mounted) {
        state = state.copyWith(goals: defaults, isLoading: false);
      }
      await _saveLocal(defaults);
    }

    // 2. Đồng bộ nền với backend (không chặn UI)
    try {
      final response = await _dioClient.dio.get(ApiEndpoints.goals);
      final rawData = response.data is Map ? response.data['data'] : null;
      if (rawData is List && mounted) {
        final remoteGoals = rawData
            .map((e) =>
                SavingsGoalModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        if (mounted) {
          state = state.copyWith(goals: remoteGoals, isLoading: false);
        }
        await _saveLocal(remoteGoals);
      }
    } catch (e) {
      debugPrint(
          '[SavingsGoalsController] Remote load failed, keeping local goals: $e');
    }
  }

  Future<void> _saveLocal(List<SavingsGoalModel> goals) async {
    if (!mounted) return;
    final str = jsonEncode(goals.map((g) => g.toJson()).toList());
    await OfflineCacheService()
        .cacheSavingsGoals(str, generation: _financialGeneration);
  }

  Future<void> _syncRemote(List<SavingsGoalModel> goals) async {
    if (!mounted ||
        _financialGeneration != OfflineCacheService().financialChanges.value)
      return;
    try {
      await _dioClient.dio.put(
        ApiEndpoints.goals,
        data: {'goals': goals.map((g) => g.toJson()).toList()},
      );
    } catch (e) {
      debugPrint(
          '[SavingsGoalsController] Remote sync failed (kept locally): $e');
    }
  }

  Future<void> _save(List<SavingsGoalModel> goals) async {
    await _saveLocal(goals);
    await _syncRemote(goals);
  }

  Future<void> setActiveGoal(String goalId) async {
    final updated = state.goals.map((g) {
      return g.copyWith(isActive: g.id == goalId);
    }).toList();
    state = state.copyWith(goals: updated);
    await _save(updated);
  }

  Future<void> addSavingsToActiveGoal(double amount) async {
    if (amount == 0) return;
    final updated = state.goals.map((g) {
      if (g.isActive) {
        final nextSaved = (g.savedAmount + amount).clamp(0.0, double.infinity);
        return g.copyWith(savedAmount: nextSaved);
      }
      return g;
    }).toList();
    state = state.copyWith(goals: updated);
    await _save(updated);
  }

  Future<void> addNewGoal({
    required String title,
    required double targetAmount,
    required IconData icon,
    required Color color,
  }) async {
    final newGoal = SavingsGoalModel(
      id: 'goal_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      targetAmount: targetAmount,
      savedAmount: 0.0,
      icon: icon,
      color: color,
      isActive: state.goals.isEmpty,
    );
    final updated = [...state.goals, newGoal];
    state = state.copyWith(goals: updated);
    await _save(updated);
  }

  Future<void> deleteGoal(String id) async {
    final updated = state.goals.where((g) => g.id != id).toList();
    // Đảm bảo luôn có 1 hũ active nếu còn danh sách
    if (updated.isNotEmpty && !updated.any((g) => g.isActive)) {
      updated[0] = updated[0].copyWith(isActive: true);
    }
    state = state.copyWith(goals: updated);
    await _save(updated);
  }
}

final savingsGoalsControllerProvider =
    StateNotifierProvider<SavingsGoalsController, SavingsGoalsState>((ref) {
  final dioClient = ref.watch(dioClientProvider);
  return SavingsGoalsController(dioClient);
});
