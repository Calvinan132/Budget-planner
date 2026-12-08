import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthInterceptor extends Interceptor {
  final Dio? _dio;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  AuthInterceptor([this._dio]);

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      String? token;

      // 1. Try retrieving current Firebase ID Token if logged in with Firebase
      if (Firebase.apps.isNotEmpty) {
        try {
          final currentUser = FirebaseAuth.instance.currentUser;
          if (currentUser != null) {
            token = await currentUser.getIdToken();
          }
        } catch (_) {}
      }

      // 2. Fallback to secure storage
      token ??= await _secureStorage.read(key: 'auth_token');

      // Lấy userId thực tế của người dùng:
      // Ưu tiên Firebase Auth UID -> Stored user_id
      String? actualUid;
      String? actualEmail;
      if (Firebase.apps.isNotEmpty) {
        try {
          final currentUser = FirebaseAuth.instance.currentUser;
          actualUid = currentUser?.uid;
          actualEmail = currentUser?.email;
        } catch (_) {}
      }
      actualUid ??= await _secureStorage.read(key: 'user_id');
      actualEmail ??= await _secureStorage.read(key: 'user_email');

      if (actualUid != null && actualUid.isNotEmpty) {
        options.headers['x-user-id'] = actualUid;
        if (kDebugMode) {
          options.headers['x-dev-user-id'] = actualUid;
        }
      }
      if (actualEmail != null && actualEmail.isNotEmpty) {
        options.headers['x-user-email'] = actualEmail;
      }

      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }

      // Default Content-Type header
      options.headers['Content-Type'] = 'application/json';
    } catch (_) {
      // Continue even if token retrieval fails
    }

    return handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode == 401 &&
        err.requestOptions.extra['auth_retried'] != true) {
      // Attempt one-time token refresh via Firebase Auth
      if (Firebase.apps.isNotEmpty && _dio != null) {
        try {
          final currentUser = FirebaseAuth.instance.currentUser;
          if (currentUser != null) {
            final refreshedToken = await currentUser.getIdToken(true);
            if (refreshedToken != null && refreshedToken.isNotEmpty) {
              await _secureStorage.write(key: 'auth_token', value: refreshedToken);
              final retryOptions = err.requestOptions;
              retryOptions.headers['Authorization'] = 'Bearer $refreshedToken';
              retryOptions.extra['auth_retried'] = true;
              final response = await _dio!.fetch(retryOptions);
              return handler.resolve(response);
            }
          }
        } catch (_) {
          await _secureStorage.delete(key: 'auth_token');
        }
      }
    }
    return handler.next(err);
  }
}
