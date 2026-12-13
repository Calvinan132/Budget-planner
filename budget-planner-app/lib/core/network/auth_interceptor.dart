import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../services/offline_cache_service.dart';

class AuthInterceptor extends Interceptor {
  final Dio _dio;
  final int _financialGeneration = OfflineCacheService().financialChanges.value;

  AuthInterceptor(this._dio);

  User? get _currentUser =>
      Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser;

  bool _isFinancialRequest(RequestOptions request) =>
      RegExp(r'^/?(?:plans|daily|reports|goals)(?:/|$)').hasMatch(request.path);

  DioException _staleRequest(RequestOptions request) =>
      DioException.requestCancelled(
        requestOptions: request,
        reason: 'Financial data version changed',
      );

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra['skipFirebaseAuth'] == true) {
      handler.next(options);
      return;
    }
    final user = _currentUser;
    final previousUid = options.extra['firebaseUid'];
    if (previousUid != null && previousUid != user?.uid) {
      handler.reject(DioException.requestCancelled(
        requestOptions: options,
        reason: 'Firebase session changed',
      ));
      return;
    }
    if (user == null) {
      handler.next(options);
      return;
    }

    try {
      final token =
          await user.getIdToken().timeout(const Duration(seconds: 10));
      if (_currentUser?.uid != user.uid) {
        handler.reject(DioException.requestCancelled(
          requestOptions: options,
          reason: 'Firebase session changed',
        ));
        return;
      }
      options.extra['firebaseUid'] = user.uid;
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
      if (kDebugMode) {
        options.headers['x-dev-user-id'] = user.uid;
        if (user.email != null) options.headers['x-user-email'] = user.email;
      }
      if (_isFinancialRequest(options)) {
        final cache = OfflineCacheService();
        final version = await cache.financialVersion(user.uid);
        final originalVersion = options.extra.putIfAbsent(
          'financialVersion',
          () => version,
        );
        if (_currentUser?.uid != user.uid ||
            _financialGeneration != cache.financialChanges.value ||
            originalVersion != version) {
          handler.reject(_staleRequest(options));
          return;
        }
        options.headers[OfflineCacheService.financialVersionHeader] = version;
      }
      handler.next(options);
    } catch (error, stackTrace) {
      handler.reject(DioException(
        requestOptions: options,
        error: error,
        stackTrace: stackTrace,
      ));
    }
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    final request = response.requestOptions;
    final version = request.extra['financialVersion'];
    final uid = request.extra['firebaseUid'];
    if (version is String && uid is String) {
      final current = await OfflineCacheService().financialVersion(uid);
      if (current != version || _currentUser?.uid != uid) {
        handler.reject(_staleRequest(request));
        return;
      }
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final user = _currentUser;
    final version = request.extra['financialVersion'];
    final received =
        err.response?.headers.value(OfflineCacheService.financialVersionHeader);
    final body = err.response?.data;
    final resetPending =
        body is Map && body['code'] == 'FINANCIAL_RESET_PENDING';
    if ((err.response?.statusCode == 409 || resetPending) &&
        user != null &&
        request.extra['firebaseUid'] == user.uid &&
        version is String &&
        received != null &&
        received != version) {
      try {
        await OfflineCacheService().updateFinancialVersion(
          uid: user.uid,
          expected: version,
          received: received,
        );
      } catch (error, stackTrace) {
        handler.next(DioException(
          requestOptions: request,
          error: error,
          stackTrace: stackTrace,
        ));
        return;
      }
    }
    if (err.response?.statusCode == 401 &&
        request.extra['auth_retried'] != true &&
        user != null &&
        request.extra['firebaseUid'] == user.uid) {
      try {
        final token =
            await user.getIdToken(true).timeout(const Duration(seconds: 10));
        if (token != null && _currentUser?.uid == user.uid) {
          request.headers['Authorization'] = 'Bearer $token';
          request.extra['auth_retried'] = true;
          handler.resolve(await _dio.fetch(request));
          return;
        }
      } on DioException catch (retryError) {
        handler.next(retryError);
        return;
      } catch (_) {
        // Propagate the original 401 if Firebase cannot refresh the token.
      }
    }
    handler.next(err);
  }
}
