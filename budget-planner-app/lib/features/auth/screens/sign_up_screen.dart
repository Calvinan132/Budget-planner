import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../controllers/auth_controller.dart';
import 'auth_form_support.dart';
import 'sign_in_screen.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _agreeTerms = false;
  String? _nameError;
  String? _usernameError;
  String? _emailError;
  String? _passwordError;
  bool _termsError = false;

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (ref.read(authControllerProvider).isLoading) return;
    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    setState(() {
      _nameError = name.isEmpty ? 'Nhập tên hiển thị.' : null;
      _usernameError = validateAuthUsername(username);
      _emailError = validateAuthEmail(email);
      _passwordError =
          password.length < 6 ? 'Mật khẩu cần ít nhất 6 ký tự.' : null;
      _termsError = !_agreeTerms;
    });
    if (_nameError != null ||
        _usernameError != null ||
        _emailError != null ||
        _passwordError != null ||
        _termsError) {
      return;
    }

    final success = await ref
        .read(authControllerProvider.notifier)
        .signUpWithEmail(email, password, name);
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (success) {
      Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false,
          arguments: username);
      return;
    }
    final error = ref.read(authControllerProvider).errorMessage;
    if (error == 'Email này đã được đăng ký. Vui lòng đăng nhập.') {
      setState(() => _emailError = error);
    } else if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.warningRed),
      );
    }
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
              // Pill top icon matching Stitch AI
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: context.softPrimaryBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.person_add_alt_1_rounded,
                  color: AppColors.primary,
                  size: 32,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Tạo tài khoản mới',
                style: AppTextStyles.headingLarge(color: context.textPrimary)
                    .copyWith(
                  fontSize: 24,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Bắt đầu hành trình tài chính thảnh thơi',
                style: AppTextStyles.bodyMedium(color: context.textSecondary),
              ),
              const SizedBox(height: 28),

              // Form Card matching Stitch AI Right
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
                    TextField(
                      controller: _nameController,
                      enabled: !authState.isLoading,
                      onChanged: (_) => setState(() => _nameError = null),
                      decoration: InputDecoration(
                        labelText: 'Tên hiển thị',
                        errorText: _nameError,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _usernameController,
                      autofillHints: const [AutofillHints.newUsername],
                      autocorrect: false,
                      enabled: !authState.isLoading,
                      onChanged: (_) => setState(() => _usernameError = null),
                      decoration: InputDecoration(
                        labelText: 'Tên đăng nhập',
                        helperText: '3–24 chữ không dấu, số hoặc dấu gạch dưới',
                        errorText: _usernameError,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      enabled: !authState.isLoading,
                      onChanged: (_) => setState(() => _emailError = null),
                      decoration: InputDecoration(
                        labelText: 'Email',
                        helperText: 'Mã OTP sẽ được gửi tới email này',
                        errorText: _emailError,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      autofillHints: const [AutofillHints.newPassword],
                      enabled: !authState.isLoading,
                      onChanged: (_) => setState(() => _passwordError = null),
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu',
                        helperText:
                            'Ít nhất 6 ký tự, dùng riêng cho Budget Planner',
                        helperMaxLines: 2,
                        errorText: _passwordError,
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
                    const SizedBox(height: 16),
                    AuthPolicyLinks(enabled: !authState.isLoading),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                          'Tôi đồng ý với Điều khoản sử dụng và Chính sách bảo mật.'),
                      value: _agreeTerms,
                      onChanged: authState.isLoading
                          ? null
                          : (value) {
                              setState(() {
                                _agreeTerms = value ?? false;
                                _termsError = false;
                              });
                            },
                    ),
                    if (_termsError)
                      Text(
                        'Vui lòng xác nhận đồng ý để đăng ký.',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error),
                      ),
                    const SizedBox(height: 24),
                    if (authState.isLoading)
                      const Center(
                          child: CircularProgressIndicator(
                              color: AppColors.primary))
                    else
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.successGreen,
                          minimumSize: const Size(double.infinity, 52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _submit,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('Đăng ký ngay',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold)),
                            SizedBox(width: 8),
                            Icon(Icons.arrow_forward_rounded, size: 20),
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
                    'Đã có tài khoản? ',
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
                                  builder: (_) => const SignInScreen()),
                            );
                          },
                    child: Text(
                      'Đăng nhập',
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
