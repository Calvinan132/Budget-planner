import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import 'smart_rebalance_sheet.dart';

class RemainingDaysBudgetCard extends StatelessWidget {
  final int remainingDays;
  final int? activeDays;
  final double totalBudget;
  final double actualSpent;
  final double contingencyBuffer;

  const RemainingDaysBudgetCard({
    super.key,
    required this.remainingDays,
    this.activeDays,
    required this.totalBudget,
    this.actualSpent = 0.0,
    this.contingencyBuffer = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    final int effectiveActiveDays =
        (activeDays != null && activeDays! >= remainingDays) ? activeDays! : remainingDays;
    final double spendableBudget =
        (totalBudget - contingencyBuffer).clamp(0.0, double.infinity);
    final double originalDaily = (effectiveActiveDays > 0 && spendableBudget > 0)
        ? (spendableBudget / effectiveActiveDays)
        : 0.0;
    final double remainingBudget =
        (spendableBudget - actualSpent).clamp(0.0, double.infinity);
    final double adjustedDaily =
        (remainingDays > 0) ? (remainingBudget / remainingDays) : 0.0;

    final bool isExceeded = actualSpent > spendableBudget && spendableBudget > 0;
    final bool isTight = !isExceeded && (adjustedDaily < originalDaily * 0.85);

    final Color badgeBg = context.isDark
        ? (isExceeded
            ? AppColors.warningRed.withValues(alpha: 0.2)
            : (isTight
                ? AppColors.orangeTag.withValues(alpha: 0.2)
                : AppColors.primary.withValues(alpha: 0.2)))
        : (isExceeded
            ? const Color(0xFFFEE2E2)
            : (isTight ? const Color(0xFFFEF3C7) : const Color(0xFFDCFCE7)));

    final Color badgeText = isExceeded
        ? AppColors.warningRed
        : (isTight
            ? (context.isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309))
            : context.brandText);

    final String badgeLabel = isExceeded
        ? '⚠️ Bội chi'
        : (isTight
            ? 'Cân đối: ${CurrencyFormatter.formatShort(adjustedDaily)}/ngày'
            : 'Hạn mức: ${CurrencyFormatter.formatShort(adjustedDaily > 0 ? adjustedDaily : originalDaily)}/ngày');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => SmartRebalanceSheet(
              totalBudget: totalBudget,
              actualSpent: actualSpent,
              remainingDays: remainingDays,
              originalDailyBudget: originalDaily,
              adjustedDailyBudget: adjustedDaily,
              contingencyBuffer: contingencyBuffer,
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isExceeded ? const Color(0xFFFECACA) : context.borderCol,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: context.isDark ? 0.2 : 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    isExceeded
                        ? Icons.error_outline_rounded
                        : (isTight ? Icons.tune_rounded : Icons.hourglass_bottom_rounded),
                    size: 16,
                    color: badgeText,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Còn $remainingDays ngày',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: context.textPrimary,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      badgeLabel,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: badgeText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.info_outline_rounded, size: 14, color: AppColors.textMuted),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
