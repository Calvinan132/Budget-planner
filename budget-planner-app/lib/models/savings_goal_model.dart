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

  /// Người dùng mới bắt đầu hoàn toàn trắng (không tạo sẵn mục tiêu mẫu)
  static List<SavingsGoalModel> defaultGoals() => const [];
}

