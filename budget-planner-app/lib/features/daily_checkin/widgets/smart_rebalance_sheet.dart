import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../budget_setup/controllers/budget_plan_controller.dart';
import '../controllers/savings_goals_controller.dart';

class SmartRebalanceSheet extends ConsumerWidget {
  final double totalBudget;
  final double actualSpent;
  final int remainingDays;
  final double originalDailyBudget;
  final double adjustedDailyBudget;
  final double contingencyBuffer;

  const SmartRebalanceSheet({
    super.key,
    required this.totalBudget,
    required this.actualSpent,
    required this.remainingDays,
    required this.originalDailyBudget,
    required this.adjustedDailyBudget,
    this.contingencyBuffer = 0.0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final double spendableBudget =
        (totalBudget - contingencyBuffer).clamp(0.0, double.infinity);
    final double remainingBudget =
        (spendableBudget - actualSpent).clamp(0.0, double.infinity);
    final bool isAhead = adjustedDailyBudget >= originalDailyBudget;
    final bool isExceeded = actualSpent > spendableBudget && spendableBudget > 0;
    final double deltaDaily = (adjustedDailyBudget - originalDailyBudget).abs();

    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: SafeArea(
        child: SingleChildScrollView(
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

              // Title
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isExceeded
                              ? const Color(0xFFFEE2E2)
                              : (isAhead ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7)),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isExceeded
                              ? Icons.warning_amber_rounded
                              : (isAhead ? Icons.trending_up_rounded : Icons.tune_rounded),
                          color: isExceeded
                              ? AppColors.warningRed
                              : (isAhead ? AppColors.primaryDark : AppColors.orangeTag),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Cân đối ngân sách linh hoạt',
                        style: AppTextStyles.headingMedium(color: context.textPrimary).copyWith(
                          fontSize: 17,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Highlight Box
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: context.isDark
                        ? (isExceeded
                            ? [AppColors.warningRed.withValues(alpha: 0.18), AppColors.warningRed.withValues(alpha: 0.1)]
                            : (isAhead
                                ? [const Color(0xFF1A2E25), const Color(0xFF143528)]
                                : [AppColors.orangeTag.withValues(alpha: 0.18), AppColors.orangeTag.withValues(alpha: 0.1)]))
                        : (isExceeded
                            ? [const Color(0xFFFEF2F2), const Color(0xFFFEE2E2)]
                            : (isAhead
                                ? [const Color(0xFFF0FDF4), const Color(0xFFDCFCE7)]
                                : [const Color(0xFFFFFBEB), const Color(0xFFFEF3C7)])),
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: context.isDark
                        ? context.borderCol
                        : (isExceeded
                            ? const Color(0xFFFECACA)
                            : (isAhead ? const Color(0xFFBBF7D0) : const Color(0xFFFDE68A))),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isExceeded
                          ? 'Đã vượt kế hoạch ban đầu'
                          : (isAhead ? 'Tuyệt vời! Dư địa an toàn' : 'Cần thắt chặt nhẹ'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: isExceeded
                            ? AppColors.warningRed
                            : (isAhead ? AppColors.primaryDark : AppColors.orangeTag),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          CurrencyFormatter.formatVND(adjustedDailyBudget),
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: isExceeded
                                ? AppColors.warningRed
                                : (isAhead ? AppColors.primaryDark : const Color(0xFFB45309)),
                          ),
                        ),
                        const Text(
                          ' / ngày còn lại',
                          style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isExceeded
                          ? 'Ngân sách tháng này đã bị âm. Hãy hạn chế tối đa các khoản phát sinh mới.'
                          : (isAhead
                              ? 'Bạn đang chi tiêu ít hơn kế hoạch. Mỗi ngày bạn có thể chi thêm +${CurrencyFormatter.formatVND(deltaDaily)} mà vẫn an toàn.'
                              : 'Do có một số khoản phát sinh, bạn nên giữ mức chi tối đa ${CurrencyFormatter.formatShort(adjustedDailyBudget)}/ngày trong $remainingDays ngày tới để bảo toàn ngân sách tháng.'),
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Metrics Breakdown Grid
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.subtleSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.borderCol),
                ),
                child: Column(
                  children: [
                    _buildRow('Ngân sách cả tháng', CurrencyFormatter.formatVND(totalBudget)),
                    const Divider(height: 18, color: Color(0xFFE2E8F0)),
                    _buildRow('Thực tế đã chi', CurrencyFormatter.formatVND(actualSpent), isDanger: isExceeded),
                    const Divider(height: 18, color: Color(0xFFE2E8F0)),
                    _buildRow('Ngân sách còn lại', CurrencyFormatter.formatVND(remainingBudget), isSuccess: !isExceeded),
                    const Divider(height: 18, color: Color(0xFFE2E8F0)),
                    _buildRow('Số ngày còn lại', '$remainingDays ngày'),
                    if (contingencyBuffer > 0) ...[
                      const Divider(height: 18, color: Color(0xFFE2E8F0)),
                      _buildRow('Quỹ dự phòng an toàn', CurrencyFormatter.formatVND(contingencyBuffer)),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Smart Coach Tip
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lightbulb_rounded, color: Color(0xFF2563EB), size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isAhead
                            ? 'Mẹo: Bạn có thể chuyển bớt khoản dư này vào Hũ tiết kiệm mục tiêu để thưởng cho bản thân!'
                            : 'Mẹo: Chỉ cần bấm "Không tiêu" 1-2 khoản ăn ngoài tuần này, Heo đất của bạn sẽ kéo ngân sách về lại trạng thái cân bằng hoàn hảo.',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF1E40AF), height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Action Buttons
              if (!isExceeded && isAhead && deltaDaily >= 1000) ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () async {
                    final transferAmount = deltaDaily.roundToDouble();
                    final activeGoal = ref.read(savingsGoalsControllerProvider).activeGoal;
                    await ref
                        .read(savingsGoalsControllerProvider.notifier)
                        .addSavingsToActiveGoal(transferAmount);
                    if (context.mounted) {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Đã chuyển +${CurrencyFormatter.formatVND(transferAmount)} vào ${activeGoal?.title ?? "Hũ tiết kiệm"} 🎉',
                          ),
                          backgroundColor: AppColors.primaryDark,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.savings_rounded, size: 18, color: Colors.white),
                  label: Text(
                    'Chuyển +${CurrencyFormatter.formatShort(deltaDaily)} vào Hũ tiết kiệm',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 46),
                  side: BorderSide(
                    color: isExceeded ? AppColors.warningRed : context.brandText,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  final currentPlan = ref.read(budgetPlanControllerProvider).plan;
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/setup', arguments: currentPlan);
                },
                icon: Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: isExceeded ? AppColors.warningRed : context.brandText,
                ),
                label: Text(
                  'Điều chỉnh kế hoạch ngân sách',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isExceeded ? AppColors.warningRed : context.brandText,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(String label, String value, {bool isDanger = false, bool isSuccess = false}) {
    return Builder(
      builder: (context) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: context.textSecondary)),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: isDanger
                  ? AppColors.warningRed
                  : (isSuccess ? context.brandText : context.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

