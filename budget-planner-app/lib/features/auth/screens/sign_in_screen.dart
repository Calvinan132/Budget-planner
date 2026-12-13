import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../controllers/auth_controller.dart';
import 'auth_form_support.dart';
import 'sign_up_screen.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _loginController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  String? _loginError;
  String? _passwordError;

  @override
  void dispose() {
    _loginController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (ref.read(authControllerProvider).isLoading) return;
    final login = _loginController.text.trim();
    final password = _passwordController.text;
    setState(() {
      _loginError = login.isEmpty
          ? 'Nhập tên đăng nhập hoặc email.'
          : (login.contains('@')
              ? validateAuthEmail(login)
              : validateAuthUsername(login));
      _passwordError = password.isEmpty ? 'Nhập mật khẩu.' : null;
    });
    if (_loginError != null || _passwordError != null) return;

    final success = await ref
        .read(authControllerProvider.notifier)
        .signInWithPassword(login, password);
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (success) {
      Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
      return;
    }
    final error = ref.read(authControllerProvider).errorMessage;
    if (error == 'Tên đăng nhập, email hoặc mật khẩu không chính xác.') {
      setState(() => _passwordError = error);
    } else if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.warningRed),
      );
    }
  }

  Future<void> _signInWithGoogle() async {
    final success =
        await ref.read(authControllerProvider.notifier).signInWithGoogle();
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (success) {
      Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
      return;
    }
    final error = ref.read(authControllerProvider).errorMessage;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.warningRed),
      );
    }
  }

  void _showForgotPasswordSheet(BuildContext context) {
    final login = _loginController.text.trim();
    var resetEmail = login.contains('@') ? login : '';
    bool isSubmitting = false;
    bool isDone = false;
    String? resetError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding:
                  EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                decoration: BoxDecoration(
                  color: ctx.cardBg,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                ),
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Handle bar
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.borderLight,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Icon + title
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F8F0),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.lock_reset_rounded,
                            color: AppColors.primaryDark,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Quên mật khẩu?',
                              style: AppTextStyles.headingSmall(
                                      color: AppColors.textPrimary)
                                  .copyWith(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Chúng tôi sẽ gửi link đặt lại mật khẩu',
                              style: AppTextStyles.bodyMedium(
                                      color: AppColors.textSecondary)
                                  .copyWith(fontSize: 13),
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    if (isDone) ...[
                      // Success state
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD1FAE5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFF6EE7B7)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle_rounded,
                                color: AppColors.primaryDark, size: 22),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Email đặt lại mật khẩu đã được gửi!\nKiểm tra hộp thư (kể cả mục Spam).',
                                style: AppTextStyles.bodyMedium(
                                        color: AppColors.primaryDark)
                                    .copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryDark,
                            minimumSize: const Size(double.infinity, 50),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () => Navigator.pop(sheetContext),
                          child: const Text('Đã hiểu',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ] else ...[
                      // Email input
                      Text(
                        'Email',
                        style: AppTextStyles.bodyMedium(
                                color: AppColors.textPrimary)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        initialValue: resetEmail,
                        keyboardType: TextInputType.emailAddress,
                        autofocus: true,
                        enabled: !isSubmitting,
                        onChanged: (value) => setSheetState(() {
                          resetEmail = value;
                          resetError = null;
                        }),
                        decoration: InputDecoration(
                          hintText: 'name@example.com',
                          errorText: resetError,
                          prefixIcon: const Icon(Icons.mail_outline_rounded,
                              size: 20, color: AppColors.textMuted),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryDark,
                            minimumSize: const Size(double.infinity, 52),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  final email = resetEmail.trim();
                                  final error = validateAuthEmail(email);
                                  if (error != null) {
                                    setSheetState(() => resetError = error);
                                    return;
                                  }
                                  setSheetState(() {
                                    isSubmitting = true;
                                    resetError = null;
                                  });
                                  final success = await ref
                                      .read(authControllerProvider.notifier)
                                      .sendPasswordResetEmail(email);
                                  if (!ctx.mounted || !mounted) return;
                                  final requestError = ref
                                      .read(authControllerProvider)
                                      .errorMessage;
                                  setSheetState(() {
                                    isSubmitting = false;
                                    isDone = success;
                                    if (!success) {
                                      resetError = requestError ??
                                          'Chưa gửi được email. Vui lòng thử lại.';
                                    }
                                  });
                                },
                          child: isSubmitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Text('Gửi email đặt lại',
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    final scaffold = Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: authState.isLoading ? null : () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              const SizedBox(height: 10),
              // Header Icon Pill matching Stitch AI
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black
                          .withValues(alpha: context.isDark ? 0.2 : 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.lock_outline_rounded,
                  color: AppColors.primary,
                  size: 32,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Chào mừng trở lại',
                style: AppTextStyles.headingLarge(color: context.textPrimary)
                    .copyWith(
                  fontSize: 24,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tiếp tục hành trình tài chính của bạn',
                style: AppTextStyles.bodyMedium(color: context.textSecondary),
              ),
              const SizedBox(height: 28),

              // Form Card matching Stitch AI
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(24),
                  border: context.isDark
                      ? Border.all(color: context.borderCol)
                      : null,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tên đăng nhập hoặc email',
                      style:
                          AppTextStyles.bodyMedium(color: AppColors.textPrimary)
                              .copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _loginController,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.username],
                      enabled: !authState.isLoading,
                      onChanged: (_) => setState(() {
                        _loginError = null;
                        _passwordError = null;
                      }),
                      decoration: InputDecoration(
                        errorText: _loginError,
                        hintText: 'Tên đăng nhập hoặc email',
                        prefixIcon: const Icon(Icons.mail_outline_rounded,
                            size: 20, color: AppColors.textMuted),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Mật khẩu',
                      style:
                          AppTextStyles.bodyMedium(color: AppColors.textPrimary)
                              .copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      autofillHints: const [AutofillHints.password],
                      enabled: !authState.isLoading,
                      onChanged: (_) => setState(() => _passwordError = null),
                      decoration: InputDecoration(
                        errorText: _passwordError,
                        hintText: '••••••••',
                        prefixIcon: const Icon(Icons.lock_outline_rounded,
                            size: 20, color: AppColors.textMuted),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 20,
                            color: AppColors.textMuted,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: authState.isLoading
                            ? null
                            : () => _showForgotPasswordSheet(context),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          'Quên mật khẩu?',
                          style: AppTextStyles.bodyMedium(
                                  color: AppColors.primaryDark)
                              .copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (authState.isLoading)
                      const Center(
                          child: CircularProgressIndicator(
                              color: AppColors.primary))
                    else
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryDark,
                          minimumSize: const Size(double.infinity, 52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _submit,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('Đăng nhập',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold)),
                            SizedBox(width: 8),
                            Icon(Icons.arrow_forward_rounded, size: 20),
                          ],
                        ),
                      ),
                    const SizedBox(height: 20),
                    const Row(
                      children: [
                        Expanded(child: Divider(color: AppColors.borderLight)),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text('hoặc',
                              style: TextStyle(
                                  color: AppColors.textMuted, fontSize: 13)),
                        ),
                        Expanded(child: Divider(color: AppColors.borderLight)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 50),
                        side: const BorderSide(color: AppColors.borderLight),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: authState.isLoading ? null : _signInWithGoogle,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            decoration: const BoxDecoration(
                              color: Color(0xFFFEE2E2),
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.g_mobiledata_rounded,
                                color: Color(0xFFDB4437),
                                size: 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Đăng nhập bằng Google',
                            style: AppTextStyles.bodyLarge(
                                    color: context.textPrimary)
                                .copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Chưa có tài khoản? ',
                    style: AppTextStyles.bodyMedium(
                        color: AppColors.textSecondary),
                  ),
                  GestureDetector(
                    onTap: authState.isLoading
                        ? null
                        : () {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const SignUpScreen()),
                            );
                          },
                    child: Text(
                      'Đăng ký ngay',
                      style:
                          AppTextStyles.bodyMedium(color: AppColors.primaryDark)
                              .copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return PopScope(canPop: !authState.isLoading, child: scaffold);
  }
}
