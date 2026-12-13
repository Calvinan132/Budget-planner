import '../core/constants/expense_categories.dart';

class DailyExpenseModel {
  final String id;
  final String name;
  final double amount;
  final double? actualAmount;
  final String category;
  final String status; // 'pending' | 'completed' | 'skipped'
  final DateTime date;
  final bool isUnexpected;
  final String? note;

  DailyExpenseModel({
    required this.id,
    required this.name,
    required this.amount,
    this.actualAmount,
    required this.category,
    this.status = 'pending',
    required this.date,
    this.isUnexpected = false,
    this.note,
  });

  bool get isCompleted => status == 'completed';
  bool get isSkipped => status == 'skipped';
  double get displayAmount => isCompleted ? (actualAmount ?? amount) : amount;
  double get spentAmount =>
      !isSkipped && (isCompleted || isUnexpected) ? displayAmount : 0;
  ExpenseCategory get categoryInfo => ExpenseCategory.fromId(category);

  factory DailyExpenseModel.fromJson(Map<String, dynamic> json) {
    final name = json['name'] ?? json['reason'] ?? '';
    String cat = json['category'] ?? '';
    if (cat.isEmpty || cat == 'general' || cat == 'unexpected') {
      cat = ExpenseCategory.detect(name).id;
    }

    return DailyExpenseModel(
      id: json['id'] ?? json['_id'] ?? '',
      name: name,
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      actualAmount: (json['actualAmount'] as num?)?.toDouble(),
      category: cat,
      status: json['status'] ?? 'pending',
      date: json['date'] != null
          ? (DateTime.tryParse(json['date'].toString()) ?? DateTime.now())
          : DateTime.now(),
      isUnexpected: json['isUnexpected'] ?? false,
      note: json['note'] ?? json['reason'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'amount': amount,
      if (actualAmount != null) 'actualAmount': actualAmount,
      'category': category,
      'status': status,
      'date': date.toIso8601String(),
      'isUnexpected': isUnexpected,
      'note': note,
    };
  }

  DailyExpenseModel copyWith({
    String? id,
    String? name,
    double? amount,
    double? actualAmount,
    String? category,
    String? status,
    DateTime? date,
    bool? isUnexpected,
    String? note,
  }) {
    return DailyExpenseModel(
      id: id ?? this.id,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      actualAmount: (status ?? this.status) == 'completed'
          ? (actualAmount ?? this.actualAmount)
          : null,
      category: category ?? this.category,
      status: status ?? this.status,
      date: date ?? this.date,
      isUnexpected: isUnexpected ?? this.isUnexpected,
      note: note ?? this.note,
    );
  }
}

class DailyHomeData {
  final double piggyBankSavings; // "+240.000đ"
  final double savingsGoal; // "500k"
  final List<DailyExpenseModel> expenses;

  DailyHomeData({
    required this.piggyBankSavings,
    this.savingsGoal = 500000,
    required this.expenses,
  });
}
