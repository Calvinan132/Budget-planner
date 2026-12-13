import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';

class DailyCheckInHeader extends StatelessWidget {
  final DateTime selectedDate;
  final VoidCallback onSelectDate;
  final VoidCallback? onPreviousDay;
  final VoidCallback? onNextDay;
  final bool canGoNext;

  const DailyCheckInHeader({
    super.key,
    required this.selectedDate,
    required this.onSelectDate,
    this.onPreviousDay,
    this.onNextDay,
    this.canGoNext = false,
  });

  @override
  Widget build(BuildContext context) {
    final dayLabel =
        '${selectedDate.day.toString().padLeft(2, '0')}/${selectedDate.month.toString().padLeft(2, '0')}/${selectedDate.year}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.borderCol, width: 0.8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: Icon(Icons.chevron_left_rounded, color: context.brandText),
            onPressed: onPreviousDay,
            tooltip: 'Ngày hôm trước',
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
          ),
          Expanded(
            child: InkWell(
              onTap: onSelectDate,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.calendar_today_rounded, size: 15, color: context.brandText),
                    const SizedBox(width: 6),
                    Text(
                      canGoNext ? 'Ngày $dayLabel' : 'Hôm nay • $dayLabel',
                      style: AppTextStyles.bodyMedium(color: context.brandText).copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    Icon(Icons.arrow_drop_down_rounded, size: 18, color: context.textSecondary),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.chevron_right_rounded,
              color: canGoNext ? context.brandText : AppColors.textMuted.withValues(alpha: 0.45),
            ),
            onPressed: canGoNext ? onNextDay : null,
            tooltip: 'Ngày hôm sau',
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }
}
