import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/expense_categories.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../models/daily_expense_model.dart';

class CategorySpending {
  final ExpenseCategory category;
  double totalAmount;
  int count;

  CategorySpending({
    required this.category,
    this.totalAmount = 0.0,
    this.count = 0,
  });
}

class CategoryBreakdownCard extends StatelessWidget {
  final List<DailyExpenseModel> history;

  const CategoryBreakdownCard({
    super.key,
    required this.history,
  });

  @override
  Widget build(BuildContext context) {
    // Chỉ tính các khoản thực tế đã chi: completed hoặc isUnexpected
    final spentItems = history.where((e) => e.status == 'completed' || e.isUnexpected).toList();
    final double totalSpent = spentItems.fold(0.0, (sum, e) => sum + e.amount);

    if (spentItems.isEmpty || totalSpent <= 0) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.borderLight, width: 0.8),
        ),
        child: Column(
          children: [
            const Icon(Icons.pie_chart_outline_rounded, size: 36, color: AppColors.textMuted),
            const SizedBox(height: 8),
            Text(
              'Chưa có dữ liệu chi tiêu trong tháng này',
              style: AppTextStyles.bodyMedium(color: AppColors.textSecondary).copyWith(fontSize: 13),
            ),
          ],
        ),
      );
    }

    // Nhóm chi tiêu theo danh mục
    final Map<String, CategorySpending> grouped = {};
    for (final item in spentItems) {
      final cat = item.categoryInfo;
      if (!grouped.containsKey(cat.id)) {
        grouped[cat.id] = CategorySpending(category: cat);
      }
      grouped[cat.id]!.totalAmount += item.amount;
      grouped[cat.id]!.count += 1;
    }

    final sortedList = grouped.values.toList()
      ..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.borderCol, width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.2 : 0.02),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Phân bổ chi tiêu theo danh mục',
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.headingSmall(color: context.textPrimary).copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${sortedList.length} nhóm',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Multi-segment Visual Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 12,
              child: Row(
                children: sortedList.map((cs) {
                  final flex = ((cs.totalAmount / totalSpent) * 1000).toInt();
                  if (flex <= 0) return const SizedBox.shrink();
                  return Expanded(
                    flex: flex,
                    child: Container(
                      color: cs.category.color,
                      margin: const EdgeInsets.symmetric(horizontal: 0.5),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Category List
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: sortedList.length,
            separatorBuilder: (_, __) => Divider(height: 16, color: context.borderCol),
            itemBuilder: (context, index) {
              final cs = sortedList[index];
              final double percentage = (cs.totalAmount / totalSpent) * 100;

              return Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: cs.category.backgroundColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(cs.category.icon, size: 18, color: cs.category.color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cs.category.name,
                          style: AppTextStyles.bodyMedium(color: context.textPrimary).copyWith(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          '${cs.count} giao dịch',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        CurrencyFormatter.formatVND(cs.totalAmount),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: context.textPrimary,
                        ),
                      ),
                      Text(
                        '${percentage.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: cs.category.color,
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

