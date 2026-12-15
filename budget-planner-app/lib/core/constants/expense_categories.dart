import 'package:flutter/material.dart';

class ExpenseCategory {
  final String id;
  final String name;
  final IconData icon;
  final Color color;
  final Color backgroundColor;
  final String iconKey;
  final bool isCustom;

  const ExpenseCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.backgroundColor,
    this.iconKey = 'category',
    this.isCustom = false,
  });

  static const ExpenseCategory food = ExpenseCategory(
    id: 'food',
    name: 'Ăn uống',
    icon: Icons.restaurant_rounded,
    color: Color(0xFF059669),
    backgroundColor: Color(0xFFD1FAE5),
    iconKey: 'food',
  );

  static const ExpenseCategory transport = ExpenseCategory(
    id: 'transport',
    name: 'Đi lại',
    icon: Icons.directions_car_rounded,
    color: Color(0xFF0284C7),
    backgroundColor: Color(0xFFE0F2FE),
    iconKey: 'transport',
  );

  static const ExpenseCategory bills = ExpenseCategory(
    id: 'bills',
    name: 'Hóa đơn',
    icon: Icons.receipt_long_rounded,
    color: Color(0xFF7C3AED),
    backgroundColor: Color(0xFFEDE9FE),
    iconKey: 'bills',
  );

  static const ExpenseCategory shopping = ExpenseCategory(
    id: 'shopping',
    name: 'Mua sắm',
    icon: Icons.shopping_bag_rounded,
    color: Color(0xFFDB2777),
    backgroundColor: Color(0xFFFCE7F3),
    iconKey: 'shopping',
  );

  static const ExpenseCategory entertainment = ExpenseCategory(
    id: 'entertainment',
    name: 'Giải trí',
    icon: Icons.sports_esports_rounded,
    color: Color(0xFFD97706),
    backgroundColor: Color(0xFFFEF3C7),
    iconKey: 'entertainment',
  );

  static const ExpenseCategory health = ExpenseCategory(
    id: 'health',
    name: 'Sức khỏe',
    icon: Icons.medical_services_rounded,
    color: Color(0xFFDC2626),
    backgroundColor: Color(0xFFFEE2E2),
    iconKey: 'health',
  );

  static const ExpenseCategory education = ExpenseCategory(
    id: 'education',
    name: 'Học tập',
    icon: Icons.school_rounded,
    color: Color(0xFF4F46E5),
    backgroundColor: Color(0xFFE0E7FF),
    iconKey: 'education',
  );

  static const ExpenseCategory family = ExpenseCategory(
    id: 'family',
    name: 'Gia đình',
    icon: Icons.family_restroom_rounded,
    color: Color(0xFF0D9488),
    backgroundColor: Color(0xFFCCFBF1),
    iconKey: 'family',
  );

  static const ExpenseCategory personal = ExpenseCategory(
    id: 'personal',
    name: 'Cá nhân',
    icon: Icons.spa_rounded,
    color: Color(0xFF9333EA),
    backgroundColor: Color(0xFFF3E8FF),
    iconKey: 'personal',
  );

  static const ExpenseCategory other = ExpenseCategory(
    id: 'other',
    name: 'Khác',
    icon: Icons.category_rounded,
    color: Color(0xFF4B5563),
    backgroundColor: Color(0xFFF3F4F6),
    iconKey: 'category',
  );

  /// 10 danh mục mặc định của ứng dụng
  static const List<ExpenseCategory> defaults = [
    food,
    transport,
    bills,
    shopping,
    entertainment,
    health,
    education,
    family,
    personal,
    other,
  ];

  static List<ExpenseCategory> _customCategories = const [];

  static List<ExpenseCategory> get customCategories => _customCategories;

  /// Danh sách đầy đủ (mặc định + danh mục người dùng tự tạo)
  static List<ExpenseCategory> get all => [
        ...defaults,
        ..._customCategories,
      ];

  static void registerCustomCategories(List<ExpenseCategory> items) {
    _customCategories = List.unmodifiable(items);
  }

  /// Bộ icon cho phép người dùng chọn khi tạo mục chi tiêu riêng
  static const Map<String, IconData> iconChoices = {
    'pets': Icons.pets_rounded,
    'coffee': Icons.local_cafe_rounded,
    'fitness': Icons.fitness_center_rounded,
    'travel': Icons.flight_takeoff_rounded,
    'gift': Icons.card_giftcard_rounded,
    'work': Icons.work_rounded,
    'home': Icons.home_rounded,
    'music': Icons.music_note_rounded,
    'savings': Icons.savings_rounded,
    'star': Icons.star_rounded,
    'book': Icons.menu_book_rounded,
    'phone': Icons.smartphone_rounded,
    'heart': Icons.favorite_rounded,
    'category': Icons.category_rounded,
  };

  /// Bộ màu nổi bật cho mục chi tiêu tự tạo
  static const List<Color> colorChoices = [
    Color(0xFF059669),
    Color(0xFF0284C7),
    Color(0xFF4F46E5),
    Color(0xFF7C3AED),
    Color(0xFFDB2777),
    Color(0xFFDC2626),
    Color(0xFFD97706),
    Color(0xFF0D9488),
    Color(0xFFEA580C),
    Color(0xFF475569),
  ];

  static IconData iconFromKey(String key) =>
      iconChoices[key] ?? Icons.category_rounded;

  factory ExpenseCategory.custom({
    required String id,
    required String name,
    required String iconKey,
    required int colorValue,
  }) {
    final color = Color(colorValue);
    return ExpenseCategory(
      id: id,
      name: name,
      icon: iconFromKey(iconKey),
      color: color,
      backgroundColor: color.withValues(alpha: 0.14),
      iconKey: iconKey,
      isCustom: true,
    );
  }

  factory ExpenseCategory.fromCustomJson(Map<String, dynamic> json) {
    return ExpenseCategory.custom(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      iconKey: (json['iconKey'] ?? 'category').toString(),
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF059669,
    );
  }

  Map<String, dynamic> toCustomJson() => {
        'id': id,
        'name': name,
        'iconKey': iconKey,
        'colorValue': color.toARGB32(),
      };

  static ExpenseCategory fromId(String? id) {
    if (id == null) return other;
    final cleanId = id.trim().toLowerCase();
    for (final cat in all) {
      if (cat.id.toLowerCase() == cleanId) return cat;
    }
    // Backward compatibility mappings
    if (cleanId == 'coffee' || cleanId == 'cafe') return food;
    if (cleanId == 'unexpected') return other;
    return other;
  }

  /// Tự động nhận diện danh mục từ tên khoản chi bằng từ khóa tiếng Việt
  static ExpenseCategory detect(String text) {
    final lower = text.toLowerCase();

    // Kiểm tra khớp tên danh mục tự tạo trước
    for (final custom in _customCategories) {
      if (custom.name.trim().isNotEmpty &&
          lower.contains(custom.name.trim().toLowerCase())) {
        return custom;
      }
    }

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

    // Education & Work
    if (_matches(lower, [
      'học', 'học phí', 'khóa học', 'ielts', 'toeic', 'sách', 'vở',
      'in ấn', 'photocopy', 'tài liệu', 'giáo trình', 'udemy', 'coursera'
    ])) {
      return education;
    }

    // Family & Gifts
    if (_matches(lower, [
      'gia đình', 'bố mẹ', 'ba mẹ', 'gửi mẹ', 'gửi bố', 'quà', 'tặng',
      'đám cưới', 'sinh nhật', 'hiếu hỉ', 'biếu', 'lì xì'
    ])) {
      return family;
    }

    // Personal Care & Beauty
    if (_matches(lower, [
      'cắt tóc', 'gội đầu', 'skincare', 'mỹ phẩm', 'sữa rửa mặt',
      'kem chống nắng', 'giặt ủi', 'giặt đồ', 'spa', 'nail', 'nước hoa'
    ])) {
      return personal;
    }

    // Entertainment & Leisure
    if (_matches(lower, [
      'phim', 'cinema', 'cgv', 'game', 'nạp game', 'net', 'quán net', 'karaoke',
      'du lịch', 'truyện', 'vé xem phim', 'netflix', 'spotify', 'hẹn hò'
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
