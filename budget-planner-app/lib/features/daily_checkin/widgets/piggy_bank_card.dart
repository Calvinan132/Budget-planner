import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../controllers/savings_goals_controller.dart';
import 'multi_goal_manager_sheet.dart';

class PiggyBankCard extends ConsumerWidget {
  final double currentSavings;
  final double savingsGoal;

  const PiggyBankCard({
    super.key,
    required this.currentSavings,
    required this.savingsGoal,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsState = ref.watch(savingsGoalsControllerProvider);
    final activeGoal = goalsState.activeGoal;

    final double effectiveGoal = (activeGoal != null && activeGoal.targetAmount > 0)
        ? activeGoal.targetAmount
        : savingsGoal;
    final double displaySavings = (activeGoal != null && activeGoal.savedAmount > 0)
        ? activeGoal.savedAmount
        : currentSavings;
    final double safeGoal = effectiveGoal > 0 ? effectiveGoal : 1.0;
    final double progress = (displaySavings / safeGoal).clamp(0.0, 1.0);
    final String percentageStr = (displaySavings > 0 ? (displaySavings / safeGoal) * 100 : 0.0).toStringAsFixed(1);

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => const MultiGoalManagerSheet(),
          );
        },
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: context.isDark
                  ? const [Color(0xFF1A2E25), Color(0xFF143528)]
                  : const [Color(0xFFE8F8F0), Color(0xFFD1FAE5)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: context.isDark ? context.borderCol : Colors.white.withValues(alpha: 0.9),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              // Top Bar with Goal Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.savings_rounded,
                            size: 16,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Quỹ heo đất tiết kiệm',
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodyMedium(color: context.textSecondary).copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Active Goal Pill
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          activeGoal?.icon ?? Icons.flag_rounded,
                          size: 12,
                          color: activeGoal?.color ?? AppColors.primaryDark,
                        ),
                        const SizedBox(width: 4),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 110),
                          child: Text(
                            activeGoal?.title ?? 'Chọn mục tiêu',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, size: 14, color: AppColors.primaryDark),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Real-time Count-up Animation for Piggy Bank Balance
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: displaySavings),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, animatedValue, child) {
                  final formatted = CurrencyFormatter.formatVND(animatedValue);
                  final displayText = animatedValue > 0 ? '+$formatted' : formatted;
                  final valueColor = animatedValue < 0 ? AppColors.warningRed : context.brandText;
                  return Text(
                    displayText,
                    style: AppTextStyles.headingLarge(color: valueColor).copyWith(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),

              // Animated Progress bar
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: progress),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, animProgress, child) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: animProgress,
                      minHeight: 8,
                      backgroundColor: Colors.white.withValues(alpha: 0.7),
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primaryDark),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Tiến độ: $percentageStr%',
                    style: AppTextStyles.bodyMedium(color: context.brandText).copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Mục tiêu: ${CurrencyFormatter.formatShort(effectiveGoal)}',
                    style: AppTextStyles.bodyMedium(color: context.textSecondary).copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
