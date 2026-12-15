import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/app_time_service.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../models/budget_plan_model.dart';

class BudgetPlanService {
  final DioClient _dioClient;
  final OfflineCacheService _cacheService = OfflineCacheService();
  final int _financialGeneration = OfflineCacheService().cacheGeneration;

  BudgetPlanService(this._dioClient);

  Future<BudgetPlanModel> createPlan(BudgetPlanModel plan) async {
    try {
      // Backend yêu cầu month + year để tạo doc {uid}_{year}_{month} trong monthly_plans.
      // Gửi kèm tháng/năm hiện tại (giờ Việt Nam) để plan được lưu lên Firestore
      // thay vì bị từ chối validation và chỉ lưu cache cục bộ.
      final appTime = AppTimeService.current;
      final startDay = appTime.day;
      final activeDays = appTime.remainingDays;

      final response = await _dioClient.dio.post(
        ApiEndpoints.createPlan,
        data: {
          ...plan.toJson(),
          'month': appTime.month,
          'year': appTime.year,
          'startDay': startDay,
          'activeDays': activeDays,
          'totalPlanned': plan
              .totalPlanned, // Gửi lên totalPlanned đã tính đúng theo ngày còn lại
        },
      );
      final saved = BudgetPlanModel.fromJson(response.data['data']);
      await _cacheService.cacheCurrentPlan(saved,
          generation: _financialGeneration);
      return saved;
    } catch (e) {
      debugPrint('[BudgetPlanService] Network create plan failed: $e');
      rethrow;
    }
  }

  Future<BudgetPlanModel?> getCurrentPlan() async {
    try {
      return await fetchCurrentPlan();
    } catch (e) {
      debugPrint(
          '[BudgetPlanService] Error fetching plan, checking offline cache: $e');
      final uid =
          Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return null;
      return await getCachedPlanForUser(uid);
    }
  }

  /// Returns null only when the server confirms that the plan is missing.
  Future<BudgetPlanModel?> fetchCurrentPlan() async {
    try {
      final response = await _dioClient.dio.get(ApiEndpoints.currentPlan);
      final data = response.data;
      if (data is! Map<String, dynamic> ||
          data['success'] != true ||
          data['data'] is! Map<String, dynamic>) {
        throw const FormatException('Invalid current plan response');
      }
      final plan =
          BudgetPlanModel.fromJson(data['data'] as Map<String, dynamic>);
      if (plan.id == null || plan.id!.isEmpty) {
        throw const FormatException('Current plan response has no ID');
      }
      await _cacheService.cacheCurrentPlan(plan,
          generation: _financialGeneration);
      return plan;
    } on DioException catch (error) {
      final data = error.response?.data;
      if (error.response?.statusCode == 404 &&
          data is Map &&
          data['message'] == 'No active plan found for the specified month') {
        return null;
      }
      rethrow;
    }
  }

  Future<BudgetPlanModel?> getCachedPlanForUser(String uid) async {
    final plan = await _cacheService.getCachedCurrentPlan();
    final version = await _cacheService.financialVersion(uid);
    final dataId = version == '0' ? uid : '$uid~$version';
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    final month = now.month.toString().padLeft(2, '0');
    return plan?.id == '${dataId}_${now.year}_$month' ? plan : null;
  }

  Future<BudgetPlanModel> updateCurrentPlan(BudgetPlanModel plan) async {
    try {
      final appTime = AppTimeService.current;
      final startDay = appTime.day;
      final activeDays = appTime.remainingDays;

      final response = await _dioClient.dio.put(
        ApiEndpoints.currentPlan,
        data: {
          ...plan.toJson(),
          'startDay': plan.startDay > 1 ? plan.startDay : startDay,
          'activeDays': plan.activeDays > 0 ? plan.activeDays : activeDays,
          'totalPlanned': plan.totalPlanned,
        },
      );
      final updated = BudgetPlanModel.fromJson(response.data['data']);
      await _cacheService.cacheCurrentPlan(updated,
          generation: _financialGeneration);
      return updated;
    } catch (e) {
      debugPrint('[BudgetPlanService] Network update plan failed: $e');
      rethrow;
    }
  }
}
