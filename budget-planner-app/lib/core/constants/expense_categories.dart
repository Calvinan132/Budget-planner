import 'package:flutter/material.dart';

class ExpenseCategory {
  final String id;
  final String name;
  final IconData icon;
  final Color color;
  final Color backgroundColor;

  const ExpenseCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.backgroundColor,
  });

  static const ExpenseCategory food = ExpenseCategory(
    id: 'food',
    name: 'Ăn uống',
    icon: Icons.restaurant_rounded,
    color: Color(0xFF059669),
    backgroundColor: Color(0xFFD1FAE5),
  );

  static const ExpenseCategory transport = ExpenseCategory(
    id: 'transport',
    name: 'Đi lại',
    icon: Icons.directions_car_rounded,
    color: Color(0xFF0284C7),
    backgroundColor: Color(0xFFE0F2FE),
  );

  static const ExpenseCategory bills = ExpenseCategory(
    id: 'bills',
    name: 'Hóa đơn',
    icon: Icons.receipt_long_rounded,
    color: Color(0xFF7C3AED),
    backgroundColor: Color(0xFFEDE9FE),
  );

  static const ExpenseCategory shopping = ExpenseCategory(
    id: 'shopping',
    name: 'Mua sắm',
    icon: Icons.shopping_bag_rounded,
    color: Color(0xFFDB2777),
    backgroundColor: Color(0xFFFCE7F3),
  );

  static const ExpenseCategory entertainment = ExpenseCategory(
    id: 'entertainment',
    name: 'Giải trí',
    icon: Icons.sports_esports_rounded,
    color: Color(0xFFD97706),
    backgroundColor: Color(0xFFFEF3C7),
  );

  static const ExpenseCategory health = ExpenseCategory(
    id: 'health',
    name: 'Sức khỏe',
    icon: Icons.medical_services_rounded,
    color: Color(0xFFDC2626),
    backgroundColor: Color(0xFFFEE2E2),
  );

  static const ExpenseCategory other = ExpenseCategory(
    id: 'other',
    name: 'Khác',
    icon: Icons.category_rounded,
    color: Color(0xFF4B5563),
    backgroundColor: Color(0xFFF3F4F6),
  );

  static const List<ExpenseCategory> all = [
    food,
    transport,
    bills,
    shopping,
    entertainment,
    health,
    other,
  ];

  static ExpenseCategory fromId(String? id) {
    if (id == null) return other;
    final cleanId = id.trim().toLowerCase();
    for (final cat in all) {
      if (cat.id == cleanId) return cat;
    }
    // Backward compatibility mappings
    if (cleanId == 'coffee' || cleanId == 'cafe') return food;
    if (cleanId == 'unexpected') return other;
    return other;
  }

  /// Tự động nhận diện danh mục từ tên khoản chi bằng từ khóa tiếng Việt
  static ExpenseCategory detect(String text) {
    final lower = text.toLowerCase();

    // Food & Drink
    if (_matches(lower, [
      'ăn', 'cơm', 'phở', 'bún', 'bánh', 'trưa', 'sáng', 'tối', 'cafe',
      'cà phê', 'coffee', 'trà', 'trà sữa', 'thịt', 'cá', 'rau', 'lẩu',
      'nước ngọt', 'nước mía', 'bánh mì', 'chè', 'đồ ăn', 'highlands', 'phúc long'
    ])) {
      return food;
    }

    // Transport
    if (_matches(lower, [
      'xăng', 'xe', 'đổ xăng', 'grab', 'be', 'gojek', 'taxi', 'gửi xe',
      'rửa xe', 'thay nhớt', 'vé xe', 'bus', 'xe buýt', 'bảo dưỡng xe', 'sửa xe', 'cứu hộ'
    ])) {
      return transport;
    }

    // Bills & Utilities
    if (_matches(lower, [
      'tiền nhà', 'tiền trọ', 'thuê trọ', 'thuê phòng', 'điện', 'tiền điện',
      'nước', 'tiền nước', 'internet', 'wifi', 'mạng', 'rác', 'vệ sinh',
      'dịch vụ chung cư', 'hóa đơn'
    ])) {
      return bills;
    }

    // Shopping & Groceries
    if (_matches(lower, [
      'siêu thị', 'chợ', 'mua sắm', 'quần áo', 'giày', 'dép', 'shopee',
      'lazada', 'tiki', 'tiktok shop', 'bách hóa', 'circle k', 'winmart', 'tiện lợi'
    ])) {
      return shopping;
    }

    // Entertainment & Leisure
    if (_matches(lower, [
      'phim', 'cinema', 'cgv', 'game', 'nạp game', 'net', 'quán net', 'karaoke',
      'du lịch', 'sách', 'truyện', 'vé xem phim', 'netflix', 'spotify', 'hẹn hò'
    ])) {
      return entertainment;
    }

    // Health & Fitness
    if (_matches(lower, [
      'thuốc', 'khám', 'bệnh viện', 'phòng khám', 'nha khoa', 'răng', 'bác sĩ',
      'gym', 'yoga', 'vitamin', 'thực phẩm chức năng', 'bảo hiểm'
    ])) {
      return health;
    }

    return other;
  }

  static bool _matches(String text, List<String> keywords) {
    for (final kw in keywords) {
      final pattern = RegExp(
        '(^|[^\\p{L}\\p{N}])${RegExp.escape(kw)}(\$|[^\\p{L}\\p{N}])',
        unicode: true,
      );
      if (pattern.hasMatch(text)) return true;
    }
    return false;
  }
}

