import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../models/user_model.dart';
import '../services/auth_service.dart';

final dioClientProvider = Provider<DioClient>((ref) {
  ref.watch(authControllerProvider.select((state) => state.user?.uid));
  final client = DioClient();
  ref.onDispose(() => client.dio.close(force: true));
  return client;
});

final authServiceProvider = Provider<AuthService>((ref) {
  final client = DioClient(logTraffic: false);
  ref.onDispose(() => client.dio.close(force: true));
  return AuthService(client);
});

class AuthState {
  final UserModel? user;
  final bool isLoading;
  final String? errorMessage;

  AuthState({
    this.user,
    this.isLoading = false,
    this.errorMessage,
  });

  bool get isAuthenticated => user != null;

  AuthState copyWith({
    UserModel? user,
    bool? isLoading,
    String? errorMessage,
  }) {
    return AuthState(
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class AuthController extends StateNotifier<AuthState> {
  final AuthService _authService;

  AuthController(this._authService) : super(AuthState());

  Future<UserModel?> tryAutoLogin() async {
    final user = await _authService.checkAutoLogin();
    state = AuthState(user: user);
    return user;
  }

  Future<void> syncCurrentUser(UserModel user) async {
    final profile = await _authService.syncUserWithBackend(user);
    state = AuthState(user: profile);
  }

  Future<bool> signInWithPassword(String identifier, String password) async {
    if (state.isLoading) return false;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final user = await _authService.signInWithPassword(identifier, password);
      await OfflineCacheService().ensureCacheOwner(user.uid);
      state = state.copyWith(user: user, isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _errorMessage(e));
      return false;
    }
  }

  Future<bool> signUpWithEmail(
      String email, String password, String displayName) async {
    if (state.isLoading) return false;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final user =
          await _authService.signUpWithEmail(email, password, displayName);
      await OfflineCacheService().ensureCacheOwner(user.uid);
      state = state.copyWith(user: user, isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _errorMessage(e));
      return false;
    }
  }

  Future<bool> signInWithGoogle() async {
    if (state.isLoading) return false;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final user = await _authService.signInWithGoogle();
      if (user != null) {
        await OfflineCacheService().ensureCacheOwner(user.uid);
        state = state.copyWith(user: user, isLoading: false);
        return true;
      }
      state = state.copyWith(isLoading: false);
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _errorMessage(e));
      return false;
    }
  }

  Future<bool> sendPasswordResetEmail(String email) async {
    if (state.isLoading) return false;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _authService.sendPasswordResetEmail(email);
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _errorMessage(e));
      return false;
    }
  }

  Future<void> signOut() async {
    await _authService.signOut();
    state = AuthState();
  }

  String _errorMessage(Object error) {
    final message = error.toString();
    if (message.startsWith('Exception: ')) {
      return message.substring('Exception: '.length);
    }
    return 'Không thể hoàn tất yêu cầu. Vui lòng thử lại.';
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>((ref) {
  final authService = ref.watch(authServiceProvider);
  return AuthController(authService);
});
