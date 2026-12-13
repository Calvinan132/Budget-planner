import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../models/user_model.dart';

class AuthService {
  final DioClient _dioClient;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  AuthService(this._dioClient);

  Future<FirebaseAuth> _getAuth() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp().timeout(const Duration(seconds: 10));
    }
    return FirebaseAuth.instance;
  }

  UserModel _profile(User user) {
    final email = user.email ?? '';
    final name = user.displayName?.trim();
    return UserModel(
      uid: user.uid,
      email: email,
      displayName: name != null && name.isNotEmpty
          ? name
          : (email.isNotEmpty ? email.split('@').first : 'Người dùng'),
      photoUrl: user.photoURL,
    );
  }

  Future<UserModel?> checkAutoLogin() async {
    final auth = await _getAuth();
    final user = await auth.authStateChanges().first.timeout(
          const Duration(seconds: 10),
        );
    return user == null ? null : _profile(user);
  }

  bool get supportsUsername {
    final user =
        Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser;
    return user != null &&
        user.providerData.any((provider) => provider.providerId == 'password');
  }

  bool get requiresEmailVerification =>
      supportsUsername &&
      FirebaseAuth.instance.currentUser?.emailVerified == false;

  Future<T> _accountRequest<T>(Future<T> Function() request) async {
    if (!kDebugMode &&
        Uri.tryParse(_dioClient.dio.options.baseUrl)?.scheme != 'https') {
      throw Exception('Cần kết nối HTTPS để thực hiện thao tác này.');
    }
    try {
      return await request();
    } on DioException catch (error) {
      final body = error.response?.data;
      final message = body is Map ? body['message'] : null;
      throw Exception(message is String
          ? message
          : 'Không thể hoàn tất yêu cầu. Hãy kiểm tra kết nối rồi thử lại.');
    }
  }

  Future<bool> sendVerificationEmail() => _accountRequest(() async {
        final response = await _dioClient.dio.post(ApiEndpoints.sendEmailOtp);
        return response.data['data']['alreadyVerified'] == true;
      });

  Future<void> verifyEmailOtp(String username, String code) =>
      _accountRequest(() async {
        await _dioClient.dio.post(
          ApiEndpoints.verifyEmailOtp,
          data: {'username': username, 'code': code},
        );
      });

  Future<String?> getUsername() => _accountRequest(() async {
        final response = await _dioClient.dio.get(ApiEndpoints.username);
        return response.data['data']['username'] as String?;
      });

  Future<void> setUsername(String username) => _accountRequest(() async {
        await _dioClient.dio
            .put(ApiEndpoints.username, data: {'username': username});
      });

  Future<void> resetFinancialData(String uid) => _accountRequest(() async {
        final auth = await _getAuth();
        if (auth.currentUser?.uid != uid) {
          throw Exception(
              'Phiên đăng nhập đã thay đổi. Vui lòng đăng nhập lại.');
        }
        final cache = OfflineCacheService();
        final expected = await cache.financialVersion(uid);
        final response = await _dioClient.dio.post(
          ApiEndpoints.resetFinancialData,
          data: {'confirm': true, 'expectedVersion': expected},
          options: Options(receiveTimeout: const Duration(seconds: 90)),
        );
        if (auth.currentUser?.uid == uid) {
          await cache.updateFinancialVersion(
            uid: uid,
            expected: expected,
            received: response.data['data']['version'] as String,
          );
        }
      });

  Future<bool> refreshEmailVerification() async {
    final auth = await _getAuth();
    final user = auth.currentUser;
    if (user == null) return false;
    try {
      await user.reload().timeout(const Duration(seconds: 10));
      final refreshed = auth.currentUser;
      if (refreshed == null || !refreshed.emailVerified) return false;
      await refreshed.getIdToken(true).timeout(const Duration(seconds: 10));
      return true;
    } on FirebaseAuthException catch (error) {
      throw Exception(_mapFirebaseAuthError(error));
    }
  }

  Future<UserModel> syncUserWithBackend(UserModel user) async {
    final fcmToken = await NotificationService().getFcmToken().timeout(
          const Duration(seconds: 3),
          onTimeout: () => null,
        );
    if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
      throw Exception('Phiên đăng nhập đã thay đổi. Vui lòng thử lại.');
    }
    final photoUrl = user.photoUrl;
    final response = await _dioClient.dio.post(
      ApiEndpoints.syncUser,
      data: {
        if (user.email.isNotEmpty) 'email': user.email,
        'displayName': user.displayName,
        if (photoUrl != null && photoUrl.isNotEmpty) 'photoUrl': photoUrl,
        if (fcmToken != null && fcmToken.isNotEmpty) 'fcmToken': fcmToken,
      },
    );
    final profile = UserModel.fromJson(response.data['data'] ?? response.data);
    if (profile.uid != user.uid) {
      throw const FormatException(
          'Thông tin hồ sơ không khớp với phiên Firebase.');
    }
    return profile;
  }

  String _mapFirebaseAuthError(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'Địa chỉ email không hợp lệ.';
      case 'user-disabled':
        return 'Tài khoản này đã bị vô hiệu hóa.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Tên đăng nhập, email hoặc mật khẩu không chính xác.';
      case 'email-already-in-use':
        return 'Email này đã được đăng ký. Vui lòng đăng nhập.';
      case 'weak-password':
        return 'Mật khẩu quá yếu (cần ít nhất 6 ký tự).';
      case 'too-many-requests':
        return 'Quá nhiều lần thử. Vui lòng thử lại sau.';
      case 'operation-not-allowed':
        return 'Phương thức này hiện chưa khả dụng. Vui lòng thử lại sau.';
      case 'network-request-failed':
        return 'Không thể kết nối. Vui lòng kiểm tra mạng và thử lại.';
      default:
        return 'Xác thực thất bại. Vui lòng thử lại.';
    }
  }

  Future<UserModel> signInWithPassword(
      String identifier, String password) async {
    try {
      final auth = await _getAuth();
      final login = identifier.trim();
      if (login.contains('@')) {
        final credential = await auth.signInWithEmailAndPassword(
          email: login,
          password: password,
        );
        return _profile(credential.user!);
      }
      final token = await _accountRequest(() async {
        final response = await _dioClient.dio.post(
          ApiEndpoints.signInWithUsername,
          data: {'username': login, 'password': password},
          options: Options(extra: {'skipFirebaseAuth': true}),
        );
        return response.data['data']['customToken'] as String;
      });
      final credential = await auth.signInWithCustomToken(token);
      return _profile(credential.user!);
    } on FirebaseAuthException catch (error) {
      throw Exception(_mapFirebaseAuthError(error));
    }
  }

  Future<UserModel> signUpWithEmail(
    String email,
    String password,
    String displayName,
  ) async {
    try {
      final auth = await _getAuth();
      final credential = await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user!;
      try {
        await user.updateDisplayName(displayName.trim());
      } on FirebaseAuthException catch (error) {
        debugPrint('[AuthService] Could not save display name: ${error.code}');
      }
      return _profile(auth.currentUser ?? user);
    } on FirebaseAuthException catch (error) {
      throw Exception(_mapFirebaseAuthError(error));
    }
  }

  Future<UserModel?> signInWithGoogle() async {
    try {
      final auth = await _getAuth();
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final session = await auth.signInWithCredential(credential);
      return _profile(session.user!);
    } on FirebaseAuthException catch (error) {
      throw Exception(_mapFirebaseAuthError(error));
    } catch (error) {
      debugPrint('[AuthService] Google Sign-In error: $error');
      throw Exception('Không thể đăng nhập bằng Google. Vui lòng thử lại.');
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      final auth = await _getAuth();
      await auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      if (error.code != 'user-not-found') {
        throw Exception(_mapFirebaseAuthError(error));
      }
    }
  }

  Future<void> signOut() async {
    if (Firebase.apps.isNotEmpty) await FirebaseAuth.instance.signOut();
    try {
      await _googleSignIn.signOut();
    } catch (_) {
      // Firebase has already ended the app session.
    }
    const storage = FlutterSecureStorage();
    for (final key in [
      'auth_token',
      'user_id',
      'user_email',
      'user_name',
      'user_photo'
    ]) {
      await storage.delete(key: key);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }
}
