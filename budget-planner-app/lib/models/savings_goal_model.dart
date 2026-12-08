import 'package:flutter/material.dart';

class SavingsGoalModel {
  final String id;
  final String title;
  final double targetAmount;
  final double savedAmount;
  final IconData icon;
  final Color color;
  final bool isActive;

  const SavingsGoalModel({
    required this.id,
    required this.title,
    required this.targetAmount,
    this.savedAmount = 0.0,
    required this.icon,
    required this.color,
    this.isActive = false,
  });

  double get progress => targetAmount > 0 ? (savedAmount / targetAmount).clamp(0.0, 1.0) : 0.0;
  int get percentage => (progress * 100).toInt();

  SavingsGoalModel copyWith({
    String? id,
    String? title,
    double? targetAmount,
    double? savedAmount,
    IconData? icon,
    Color? color,
    bool? isActive,
  }) {
    return SavingsGoalModel(
      id: id ?? this.id,
      title: title ?? this.title,
      targetAmount: targetAmount ?? this.targetAmount,
      savedAmount: savedAmount ?? this.savedAmount,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'targetAmount': targetAmount,
      'savedAmount': savedAmount,
      'iconCodePoint': icon.codePoint,
      'colorValue': color.toARGB32(),
      'isActive': isActive,
    };
  }

  /// Map cố định giữa codePoint và const IconData để hỗ trợ icon tree-shaking khi build release.
  static final Map<int, IconData> _iconByCodePoint = {
    Icons.savings_rounded.codePoint: Icons.savings_rounded,
    Icons.flight_takeoff_rounded.codePoint: Icons.flight_takeoff_rounded,
    Icons.shield_rounded.codePoint: Icons.shield_rounded,
    Icons.devices_rounded.codePoint: Icons.devices_rounded,
    Icons.flag_rounded.codePoint: Icons.flag_rounded,
    Icons.home_rounded.codePoint: Icons.home_rounded,
    Icons.directions_car_rounded.codePoint: Icons.directions_car_rounded,
    Icons.school_rounded.codePoint: Icons.school_rounded,
  };

  factory SavingsGoalModel.fromJson(Map<String, dynamic> json) {
    final codePoint = json['iconCodePoint'] as int?;
    return SavingsGoalModel(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Mục tiêu').toString(),
      targetAmount: (json['targetAmount'] as num?)?.toDouble() ?? 0.0,
      savedAmount: (json['savedAmount'] as num?)?.toDouble() ?? 0.0,
      icon: _iconByCodePoint[codePoint] ?? Icons.savings_rounded,
      color: Color(json['colorValue'] as int? ?? 0xFF059669),
      isActive: json['isActive'] as bool? ?? false,
    );
  }

  /// Danh sách hũ mục tiêu mặc định ban đầu (bắt đầu từ 0đ thực tế)
  static List<SavingsGoalModel> defaultGoals() {
    return const [
      SavingsGoalModel(
        id: 'goal_travel',
        title: 'Chuyến du lịch hè 🏖️',
        targetAmount: 5000000,
        savedAmount: 0,
        icon: Icons.flight_takeoff_rounded,
        color: Color(0xFF0284C7),
        isActive: true, // Hũ mặc định đang nuôi
      ),
      SavingsGoalModel(
        id: 'goal_emergency',
        title: 'Quỹ khẩn cấp 🛡️',
        targetAmount: 10000000,
        savedAmount: 0,
        icon: Icons.shield_rounded,
        color: Color(0xFF059669),
        isActive: false,
      ),
      SavingsGoalModel(
        id: 'goal_tech',
        title: 'Mua đồ công nghệ 📱',
        targetAmount: 15000000,
        savedAmount: 0,
        icon: Icons.devices_rounded,
        color: Color(0xFF7C3AED),
        isActive: false,
      ),
    ];
  }
}

