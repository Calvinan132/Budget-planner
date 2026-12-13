import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';

class ContingencyBufferCard extends StatelessWidget {
  final double contingencyBuffer;
  final double unexpectedSpent;

  const ContingencyBufferCard({
    super.key,
    required this.contingencyBuffer,
    required this.unexpectedSpent,
  });

  @override
  Widget build(BuildContext context) {
    if (contingencyBuffer <= 0) return const SizedBox.shrink();

    final double rawUsageRatio = unexpectedSpent / contingencyBuffer;
    final double usageRatio = rawUsageRatio.clamp(0.0, 1.0);
    final int usagePercent = (rawUsageRatio * 100).round();
    final bool isBufferExceeded = unexpectedSpent > contingencyBuffer;
    final double remainingBuffer = (contingencyBuffer - unexpectedSpent).clamp(0.0, double.infinity);

    final Color statusColor = isBufferExceeded
        ? AppColors.warningRed
        : (usageRatio > 0.8 ? AppColors.orangeTag : AppColors.primaryDark);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isBufferExceeded ? const Color(0xFFFECACA) : context.borderCol,
          width: 0.8,
        ),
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
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: isBufferExceeded ? const Color(0xFFFEE2E2) : const Color(0xFFE8F5E9),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.shield_rounded,
                        size: 18,
                        color: statusColor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Quỹ dự phòng phát sinh',
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.headingSmall(color: context.textPrimary).copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: context.isDark
                      ? (isBufferExceeded
                          ? AppColors.warningRed.withValues(alpha: 0.2)
                          : context.inputBg)
                      : (isBufferExceeded ? const Color(0xFFFEE2E2) : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  isBufferExceeded ? 'Đã chạm đáy' : 'Còn ${CurrencyFormatter.formatShort(remainingBuffer)}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: usageRatio,
              minHeight: 8,
              backgroundColor: const Color(0xFFF1F5F9),
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            ),
          ),
          const SizedBox(height: 10),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Đã dùng: ${CurrencyFormatter.formatShort(unexpectedSpent)} ($usagePercent%)',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Định mức: ${CurrencyFormatter.formatShort(contingencyBuffer)}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.textPrimary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

