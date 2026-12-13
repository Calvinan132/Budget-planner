import 'package:flutter/material.dart';

String? validateAuthEmail(String email) {
  if (email.isEmpty) return 'Nhập địa chỉ email.';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
    return 'Địa chỉ email không hợp lệ.';
  }
  return null;
}

String? validateAuthUsername(String username) {
  if (!RegExp(r'^[a-zA-Z0-9_]{3,24}$').hasMatch(username)) {
    return 'Nhập 3–24 chữ cái không dấu, chữ số hoặc dấu gạch dưới.';
  }
  return null;
}

class AuthPolicyLinks extends StatelessWidget {
  final bool enabled;

  const AuthPolicyLinks({super.key, this.enabled = true});

  void _showPolicy(BuildContext context, String title, String content) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        TextButton(
          onPressed: !enabled
              ? null
              : () => _showPolicy(
                    context,
                    'Điều khoản sử dụng',
                    'Budget Planner giúp bạn lập ngân sách cá nhân, ghi lại chi tiêu và theo dõi mục tiêu tiết kiệm. '
                        'Hãy giữ an toàn thông tin đăng nhập và đăng xuất khi dùng thiết bị chung.',
                  ),
          child: const Text('Điều khoản sử dụng'),
        ),
        TextButton(
          onPressed: !enabled
              ? null
              : () => _showPolicy(
                    context,
                    'Chính sách bảo mật',
                    'Firebase Authentication xử lý việc đăng nhập. Resend chuyển mã xác minh tới email đăng ký. '
                        'Budget Planner lưu tên đăng nhập và đồng bộ email, tên hiển thị, '
                        'ảnh đại diện nếu có và mã thông báo thiết bị nếu khả dụng. Dữ liệu kế hoạch, chi tiêu '
                        'và mục tiêu gắn với tài khoản. Ứng dụng có thể lưu tạm dữ liệu trên thiết bị để sử dụng khi mất mạng.',
                  ),
          child: const Text('Chính sách bảo mật'),
        ),
      ],
    );
  }
}
