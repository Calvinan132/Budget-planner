import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../budget_setup/controllers/budget_plan_controller.dart';
import '../controllers/auth_controller.dart';
import 'auth_form_support.dart';

class AuthGateScreen extends ConsumerStatefulWidget {
  const AuthGateScreen({super.key});

  @override
  ConsumerState<AuthGateScreen> createState() => _AuthGateScreenState();
}

class _AuthGateScreenState extends ConsumerState<AuthGateScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  final _usernameController = TextEditingController();
  final _otpController = TextEditingController();
  bool _busy = true;
  String? _usernameError;
  String? _otpError;
  bool _showVerification = false;
  bool _sessionExpired = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _scaleAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutBack),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeIn),
    );

    _animController.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final username = ModalRoute.settingsOf(context)?.arguments;
      if (username is String) _usernameController.text = username;
      _checkAuthAndNavigate(sendVerification: username is String);
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    _usernameController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _checkAuthAndNavigate({
    bool sendVerification = false,
  }) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final auth = ref.read(authControllerProvider.notifier);
    final service = ref.read(authServiceProvider);
    try {
      final user = await auth.tryAutoLogin();
      if (!mounted) return;
      if (user == null) {
        Navigator.pushReplacementNamed(context, '/welcome');
        return;
      }

      if (service.requiresEmailVerification) {
        setState(() => _showVerification = true);
        if (!sendVerification) return;
        final alreadyVerified = await service.sendVerificationEmail();
        if (!alreadyVerified) {
          if (mounted) {
            setState(() =>
                _message = 'Đã gửi mã OTP. Mã có hiệu lực trong 10 phút.');
          }
          return;
        }
        if (!await service.refreshEmailVerification()) {
          if (mounted) {
            setState(
                () => _message = 'Chưa cập nhật được phiên. Vui lòng thử lại.');
          }
          return;
        }
      }

      if (!mounted) return;
      setState(() => _showVerification = false);
      try {
        await auth.syncCurrentUser(user);
        final planService = ref.read(budgetPlanServiceProvider);
        final plan = await planService.fetchCurrentPlan();
        if (mounted) {
          Navigator.pushReplacementNamed(
              context, plan == null ? '/setup' : '/home');
        }
      } on DioException catch (error) {
        final status = error.response?.statusCode;
        final data = error.response?.data;
        final cause = error.error;
        final firebaseCode = cause is FirebaseAuthException ? cause.code : null;
        if (status == 401 ||
            const {
              'user-disabled',
              'user-token-expired',
              'invalid-user-token',
              'user-not-found'
            }.contains(firebaseCode)) {
          if (mounted) {
            setState(() {
              _sessionExpired = true;
              _message = 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.';
            });
          }
          return;
        }
        if (status == 403 &&
            data is Map &&
            data['code'] == 'EMAIL_VERIFICATION_REQUIRED') {
          if (mounted) setState(() => _showVerification = true);
          return;
        }
        final connectionFailed = switch (error.type) {
          DioExceptionType.connectionTimeout ||
          DioExceptionType.sendTimeout ||
          DioExceptionType.receiveTimeout ||
          DioExceptionType.connectionError =>
            true,
          _ => false,
        };
        if (connectionFailed ||
            firebaseCode == 'network-request-failed' ||
            status == 503) {
          final cachedPlan = await ref
              .read(budgetPlanServiceProvider)
              .getCachedPlanForUser(user.uid);
          if (cachedPlan != null) {
            if (mounted) Navigator.pushReplacementNamed(context, '/home');
            return;
          }
        }
        rethrow;
      }
    } catch (error) {
      if (!mounted) return;
      final message = error.toString();
      setState(() {
        _message = _showVerification && message.startsWith('Exception: ')
            ? message.substring('Exception: '.length)
            : 'Chưa thể tải thông tin tài khoản hoặc kế hoạch. Kiểm tra kết nối rồi thử lại.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendVerification() async {
    setState(() {
      _busy = true;
      _message = null;
      _otpError = null;
    });
    final service = ref.read(authServiceProvider);
    try {
      final alreadyVerified = await service.sendVerificationEmail();
      if (!mounted) return;
      if (alreadyVerified) {
        if (!await service.refreshEmailVerification()) {
          throw Exception('Chưa cập nhật được phiên. Vui lòng thử lại.');
        }
        if (mounted) await _checkAuthAndNavigate();
        return;
      }
      _otpController.clear();
      setState(() => _message = 'Đã gửi mã mới. Mã có hiệu lực trong 10 phút.');
    } catch (error) {
      if (mounted) setState(() => _message = _verificationError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitOtp() async {
    final username = _usernameController.text.trim();
    final code = _otpController.text;
    setState(() {
      _usernameError = validateAuthUsername(username);
      _otpError = code.length == 6 ? null : 'Nhập đủ 6 chữ số.';
      _message = null;
    });
    if (_usernameError != null || _otpError != null) return;

    setState(() => _busy = true);
    final service = ref.read(authServiceProvider);
    try {
      await service.verifyEmailOtp(username, code);
      if (!await service.refreshEmailVerification()) {
        throw Exception('Chưa cập nhật được phiên. Vui lòng thử xác nhận lại.');
      }
      if (mounted) await _checkAuthAndNavigate();
    } catch (error) {
      if (mounted) setState(() => _message = _verificationError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _verificationError(Object error) {
    final message = error.toString();
    return message.startsWith('Exception: ')
        ? message.substring('Exception: '.length)
        : 'Chưa thể xác minh email. Hãy kiểm tra kết nối rồi thử lại.';
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await ref.read(authControllerProvider.notifier).signOut();
      if (mounted) Navigator.pushReplacementNamed(context, '/welcome');
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Chưa thể đăng xuất. Vui lòng thử lại.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _buildStatus() {
    if (_busy) {
      return const CircularProgressIndicator(
        strokeWidth: 2.5,
        color: AppColors.primary,
        semanticsLabel: 'Đang kiểm tra tài khoản và kế hoạch',
      );
    }

    return Column(
      children: [
        Text(
          _showVerification
              ? 'Nhập mã OTP 6 chữ số trong email gửi đến ${ref.watch(authControllerProvider).user?.email ?? ''}.'
              : _message ?? '',
          textAlign: TextAlign.center,
        ),
        if (_showVerification && _message != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_message!, textAlign: TextAlign.center),
          ),
        const SizedBox(height: 16),
        if (_showVerification) ...[
          TextField(
            controller: _usernameController,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Tên đăng nhập',
              errorText: _usernameError,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _otpController,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6)
            ],
            decoration: InputDecoration(
              labelText: 'Mã OTP',
              errorText: _otpError,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _submitOtp,
            child: const Text('Xác nhận mã OTP'),
          ),
          TextButton(
            onPressed: _resendVerification,
            child: const Text('Gửi mã OTP'),
          ),
        ] else if (!_sessionExpired)
          FilledButton(
            onPressed: _checkAuthAndNavigate,
            child: const Text('Thử lại'),
          ),
        TextButton(
          onPressed: _signOut,
          child:
              Text(_sessionExpired ? 'Đăng nhập lại' : 'Về màn hình chào mừng'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.scaffoldBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.3),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.account_balance_wallet_rounded,
                          size: 48,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Budget Planner',
                      style:
                          AppTextStyles.headingLarge(color: context.brandText)
                              .copyWith(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Sự thanh thản tài chính mỗi ngày',
                      style: AppTextStyles.bodyMedium(
                              color: AppColors.textSecondary)
                          .copyWith(
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 48),
                    _buildStatus(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
