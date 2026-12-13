import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../models/savings_goal_model.dart';
import '../controllers/savings_goals_controller.dart';

class MultiGoalManagerSheet extends ConsumerWidget {
  const MultiGoalManagerSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsState = ref.watch(savingsGoalsControllerProvider);
    final goalsNotifier = ref.read(savingsGoalsControllerProvider.notifier);

    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag handle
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
            const SizedBox(height: 14),

            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: Color(0xFFD1FAE5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.savings_rounded, color: AppColors.primaryDark, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hũ tiết kiệm đa mục tiêu',
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.headingMedium(color: context.textPrimary).copyWith(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Text(
                              'Tiền từ các khoản "Không tiêu" sẽ rót vào hũ đang chọn',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // List of Goals or Empty State
            Expanded(
              child: goalsState.goals.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.savings_outlined,
                              size: 48,
                              color: context.textSecondary.withValues(alpha: 0.6),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Chưa có hũ mục tiêu nào',
                              style: AppTextStyles.headingSmall(color: context.textPrimary),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Bấm nút bên dưới để tạo mục tiêu tiết kiệm đầu tiên của bạn.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13, color: context.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: goalsState.goals.length,
                      itemBuilder: (context, index) {
                        final goal = goalsState.goals[index];
                        return _buildGoalCard(context, goal, goalsNotifier);
                      },
                    ),
            ),

            const SizedBox(height: 12),

            // Add new goal button
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                side: const BorderSide(color: AppColors.primaryDark),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => _showAddGoalDialog(context, goalsNotifier),
              icon: const Icon(Icons.add_rounded, color: AppColors.primaryDark),
              label: const Text(
                'Thêm mục tiêu tiết kiệm mới',
                style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildGoalCard(
    BuildContext context,
    SavingsGoalModel goal,
    SavingsGoalsController notifier,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: goal.isActive ? context.softPrimaryBg : context.subtleSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: goal.isActive ? const Color(0xFF10B981) : context.borderCol,
          width: goal.isActive ? 1.6 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: goal.color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(goal.icon, color: goal.color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.title,
                      style: AppTextStyles.bodyLarge(color: context.textPrimary).copyWith(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${CurrencyFormatter.formatVND(goal.savedAmount)} / ${CurrencyFormatter.formatShort(goal.targetAmount)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              if (goal.isActive)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF15803D)),
                      SizedBox(width: 4),
                      Text(
                        'Đang nuôi',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                      ),
                    ],
                  ),
                )
              else
                TextButton(
                  onPressed: () => notifier.setActiveGoal(goal.id),
                  child: const Text('Chọn hũ này', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.textMuted),
                tooltip: 'Xóa mục tiêu',
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      title: const Text('Xóa mục tiêu tiết kiệm?'),
                      content: Text('Bạn có chắc muốn xóa "${goal.title}"?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Hủy'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Xóa', style: TextStyle(color: AppColors.warningRed)),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    await notifier.deleteGoal(goal.id);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: goal.progress,
              minHeight: 7,
              backgroundColor: const Color(0xFFE2E8F0),
              valueColor: AlwaysStoppedAnimation<Color>(goal.color),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Hoàn thành ${goal.percentage}%',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: goal.color),
              ),
              if (goal.savedAmount >= goal.targetAmount)
                const Text('🎉 Đã đạt mục tiêu!', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green)),
            ],
          ),
        ],
      ),
    );
  }

  void _showAddGoalDialog(BuildContext context, SavingsGoalsController notifier) {
    final titleController = TextEditingController();
    final amountController = TextEditingController();

    const presetOptions = <(IconData, Color)>[
      (Icons.savings_rounded, Color(0xFF059669)),
      (Icons.flight_takeoff_rounded, Color(0xFF0284C7)),
      (Icons.shield_rounded, Color(0xFF10B981)),
      (Icons.devices_rounded, Color(0xFF7C3AED)),
      (Icons.home_rounded, Color(0xFFD97706)),
      (Icons.directions_car_rounded, Color(0xFFDB2777)),
      (Icons.school_rounded, Color(0xFF2563EB)),
    ];
    int selectedPreset = 0;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Thêm mục tiêu tiết kiệm'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Tên mục tiêu',
                    hintText: 'VD: Mua xe máy, Du lịch, Quỹ khẩn cấp...',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Số tiền mục tiêu (đ)',
                    hintText: 'VD: 5000000',
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Chọn biểu tượng:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(presetOptions.length, (i) {
                    final (icon, color) = presetOptions[i];
                    final isSelected = i == selectedPreset;
                    return InkWell(
                      onTap: () => setDialogState(() => selectedPreset = i),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isSelected ? color : color.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                          border: isSelected ? Border.all(color: color, width: 2) : null,
                        ),
                        child: Icon(icon, size: 18, color: isSelected ? Colors.white : color),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryDark),
              onPressed: () {
                final title = titleController.text.trim();
                final amount = double.tryParse(amountController.text.replaceAll('.', '').replaceAll(',', '')) ?? 0;
                if (title.isNotEmpty && amount > 0) {
                  final (icon, color) = presetOptions[selectedPreset];
                  notifier.addNewGoal(
                    title: title,
                    targetAmount: amount,
                    icon: icon,
                    color: color,
                  );
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Thêm hũ', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      titleController.dispose();
      amountController.dispose();
    });
  }
}

