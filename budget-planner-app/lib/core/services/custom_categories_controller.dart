import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/auth/controllers/auth_controller.dart';
import '../constants/api_endpoints.dart';
import '../constants/expense_categories.dart';
import '../network/dio_client.dart';
import 'offline_cache_service.dart';

class CustomCategoriesController extends StateNotifier<List<ExpenseCategory>> {
  static const _storageKey = OfflineCacheService.customCategoriesKey;
  final DioClient _dioClient;
  final int _sessionGeneration = OfflineCacheService().cacheGeneration;

  CustomCategoriesController(this._dioClient) : super(const []) {
    ExpenseCategory.registerCustomCategories(const []);
    loadCategories();
  }

  Future<void> loadCategories() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && mounted) {
        final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
        final local = list
            .map((e) => ExpenseCategory.fromCustomJson(
                Map<String, dynamic>.from(e as Map)))
            .where((c) => c.id.isNotEmpty && c.name.isNotEmpty)
            .toList();
        _apply(local);
      }
    } catch (e) {
      debugPrint('[CustomCategoriesController] Local load failed: $e');
    }

    try {
      final response = await _dioClient.dio.get(ApiEndpoints.categories);
      final rawData = response.data is Map ? response.data['data'] : null;
      if (rawData is List && mounted) {
        final remote = rawData
            .map((e) => ExpenseCategory.fromCustomJson(
                Map<String, dynamic>.from(e as Map)))
            .where((c) => c.id.isNotEmpty && c.name.isNotEmpty)
            .toList();
        _apply(remote);
        await _saveLocal(remote);
      }
    } catch (e) {
      debugPrint('[CustomCategoriesController] Remote load failed: $e');
    }
  }

  void _apply(List<ExpenseCategory> items) {
    if (!mounted) return;
    ExpenseCategory.registerCustomCategories(items);
    state = items;
  }

  Future<void> _saveLocal(List<ExpenseCategory> items) async {
    if (!mounted ||
        _sessionGeneration != OfflineCacheService().cacheGeneration) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(items.map((c) => c.toCustomJson()).toList());
      await prefs.setString(_storageKey, encoded);
    } catch (e) {
      debugPrint('[CustomCategoriesController] Local save failed: $e');
    }
  }

  Future<void> _syncRemote(List<ExpenseCategory> items) async {
    if (!mounted ||
        _sessionGeneration != OfflineCacheService().cacheGeneration) {
      return;
    }
    try {
      await _dioClient.dio.put(
        ApiEndpoints.categories,
        data: {
          'categories': items.map((c) => c.toCustomJson()).toList(),
        },
      );
    } catch (e) {
      debugPrint('[CustomCategoriesController] Remote sync failed: $e');
    }
  }

  Future<ExpenseCategory> addCategory({
    required String name,
    required String iconKey,
    required int colorValue,
  }) async {
    final trimmed = name.trim();
    final created = ExpenseCategory.custom(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      name: trimmed,
      iconKey: iconKey,
      colorValue: colorValue,
    );
    final updated = [...state, created];
    _apply(updated);
    await _saveLocal(updated);
    await _syncRemote(updated);
    return created;
  }

  Future<void> deleteCategory(String id) async {
    final updated = state.where((c) => c.id != id).toList();
    _apply(updated);
    await _saveLocal(updated);
    await _syncRemote(updated);
  }
}

final customCategoriesProvider =
    StateNotifierProvider<CustomCategoriesController, List<ExpenseCategory>>(
        (ref) {
  final dioClient = ref.watch(dioClientProvider);
  return CustomCategoriesController(dioClient);
});
