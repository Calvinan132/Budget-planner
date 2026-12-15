import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/expense_categories.dart';
import '../../../core/services/app_time_service.dart';
import '../../../core/services/custom_categories_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_drawer.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../budget_setup/controllers/budget_plan_controller.dart';
import '../controllers/report_controller.dart';
import '../widgets/statistics_chart_card.dart';
import 'history_timeline_screen.dart';

class MonthlyReportScreen extends ConsumerWidget {
  const MonthlyReportScreen({super.key});

  String _formatPeriodLabel(StatsPeriod period, DateTime anchor) {
    final (start, end) = statsDateRange(period, anchor);
    switch (period) {
      case StatsPeriod.week:
        return '${start.day}/${start.month} – ${end.day}/${end.month}/${end.year}';
      case StatsPeriod.month:
        return 'Tháng ${anchor.month}/${anchor.year}';
      case StatsPeriod.year:
        return 'Năm ${anchor.year}';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(customCategoriesProvider);
    final reportState = ref.watch(monthlyReportControllerProvider);
    final controller = ref.read(monthlyReportControllerProvider.notifier);
    final user = ref.watch(authControllerProvider).user;
    final plan = ref.watch(budgetPlanControllerProvider).plan;
    final appTime = ref.watch(appTimeProvider);

    final double monthlyBudget = (plan != null && plan.initialBudget > 0)
        ? plan.initialBudget
        : (plan?.totalPlanned ?? reportState.report?.originalBudget ?? 0.0);
    final double monthlySpent =
        plan?.actualSpent ?? reportState.report?.actualSpent ?? 0.0;
    final double remainingInMonth = monthlyBudget - monthlySpent;
    final bool isOverBudget = remainingInMonth < 0;

    final periodLabel =
        _formatPeriodLabel(reportState.period, reportState.anchorDate);

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      drawer: const AppDrawer(),
      appBar: AppBar(
        leading: Builder(
          builder: (context) {
            if (Navigator.canPop(context)) {
              return IconButton(
                icon: Icon(Icons.arrow_back_rounded, color: context.brandText),
                onPressed: () => Navigator.pop(context),
              );
            }
            return IconButton(
              icon: Icon(Icons.menu_rounded, color: context.brandText),
              onPressed: () => Scaffold.of(context).openDrawer(),
            );
          },
        ),
        title: Text(
          'Thống kê',
          style: AppTextStyles.headingMedium(color: context.brandText)
              .copyWith(fontSize: 18),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: UserAvatar(
              radius: 18,
              photoUrl: user?.photoUrl,
              displayName: user?.displayName,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primaryDark,
        onRefresh: () => controller.refresh(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Thẻ số tiền còn lại trong tháng + icon mở Lịch sử chi tiêu
              _RemainingBalanceCard(
                month: appTime.month,
                year: appTime.year,
                remainingAmount: remainingInMonth,
                budgetAmount: monthlyBudget,
                spentAmount: monthlySpent,
                isOverBudget: isOverBudget,
                onOpenHistory: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const HistoryTimelineScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 16),

              // 2. Bộ Filter thống kê (Mục chi tiêu, Tuần/Tháng/Năm, Loại biểu đồ)
              _StatisticsFilterCard(
                selectedCategoryId: reportState.selectedCategoryId,
                period: reportState.period,
                chartType: reportState.chartType,
                periodLabel: periodLabel,
                onCategoryChanged: controller.setCategory,
                onPeriodChanged: controller.setPeriod,
                onChartTypeChanged: controller.setChartType,
                onShiftPeriod: controller.shiftPeriod,
              ),

              const SizedBox(height: 16),

              if (reportState.errorMessage != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.cloud_off_rounded,
                        color: AppColors.warningRed,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Không thể tải dữ liệu thống kê. Kéo xuống để thử lại.',
                          style: AppTextStyles.bodyMedium(
                            color: AppColors.textSecondary,
                          ).copyWith(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),

              // 3. Biểu đồ thống kê (hỗ trợ phóng to pinch-to-zoom & fullscreen)
              if (reportState.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                )
              else
                StatisticsChartCard(
                  history: reportState.history,
                  period: reportState.period,
                  chartType: reportState.chartType,
                  anchorDate: reportState.anchorDate,
                  selectedCategoryId: reportState.selectedCategoryId,
                  periodLabel: periodLabel,
                ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _RemainingBalanceCard extends StatelessWidget {
  final int month;
  final int year;
  final double remainingAmount;
  final double budgetAmount;
  final double spentAmount;
  final bool isOverBudget;
  final VoidCallback onOpenHistory;

  const _RemainingBalanceCard({
    required this.month,
    required this.year,
    required this.remainingAmount,
    required this.budgetAmount,
    required this.spentAmount,
    required this.isOverBudget,
    required this.onOpenHistory,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isOverBudget ? AppColors.warningRed : AppColors.primaryDark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Số tiền còn lại tháng $month/$year',
                  style: AppTextStyles.bodyMedium(color: Colors.white70)
                      .copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 6),
                Text(
                  CurrencyFormatter.formatVND(remainingAmount),
                  style: AppTextStyles.headingLarge(color: Colors.white)
                      .copyWith(fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'Ngân sách: ${CurrencyFormatter.formatShort(budgetAmount)}  •  Đã chi: ${CurrencyFormatter.formatShort(spentAmount)}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: IconButton(
              tooltip: 'Lịch sử chi tiêu',
              onPressed: onOpenHistory,
              icon: const Icon(
                Icons.history_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatisticsFilterCard extends StatelessWidget {
  final String? selectedCategoryId;
  final StatsPeriod period;
  final StatsChartType chartType;
  final String periodLabel;
  final ValueChanged<String?> onCategoryChanged;
  final ValueChanged<StatsPeriod> onPeriodChanged;
  final ValueChanged<StatsChartType> onChartTypeChanged;
  final ValueChanged<int> onShiftPeriod;

  const _StatisticsFilterCard({
    required this.selectedCategoryId,
    required this.period,
    required this.chartType,
    required this.periodLabel,
    required this.onCategoryChanged,
    required this.onPeriodChanged,
    required this.onChartTypeChanged,
    required this.onShiftPeriod,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.borderCol, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Filter 1 & Filter 3 trên cùng 1 hàng: Mục chi tiêu + Loại biểu đồ
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mục chi tiêu',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Builder(
                      builder: (_) {
                        final availableCats = ExpenseCategory.all;
                        final effectiveSelectedId = selectedCategoryId != null &&
                                availableCats
                                    .any((c) => c.id == selectedCategoryId)
                            ? selectedCategoryId
                            : null;
                        return DropdownButtonFormField<String?>(
                          initialValue: effectiveSelectedId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            isDense: true,
                            filled: true,
                            fillColor: context.inputBg,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child:
                                  Text('Tất cả', overflow: TextOverflow.ellipsis),
                            ),
                            ...availableCats.map(
                              (cat) => DropdownMenuItem<String?>(
                                value: cat.id,
                                child: Text(
                                  cat.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: onCategoryChanged,
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Loại biểu đồ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<StatsChartType>(
                      initialValue: chartType,
                      isExpanded: true,
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: context.inputBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: StatsChartType.bar,
                          child: Text('Biểu đồ cột'),
                        ),
                        DropdownMenuItem(
                          value: StatsChartType.pie,
                          child: Text('Biểu đồ tròn'),
                        ),
                        DropdownMenuItem(
                          value: StatsChartType.line,
                          child: Text('Biểu đồ đường'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) onChartTypeChanged(val);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Filter 2: Tuần / Tháng / Năm
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<StatsPeriod>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: StatsPeriod.week, label: Text('Tuần')),
                ButtonSegment(value: StatsPeriod.month, label: Text('Tháng')),
                ButtonSegment(value: StatsPeriod.year, label: Text('Năm')),
              ],
              selected: {period},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) {
                  onPeriodChanged(selection.first);
                }
              },
            ),
          ),

          const SizedBox(height: 10),

          // Điều hướng khoảng thời gian (< Tuần / Tháng / Năm >)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: context.inputBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onShiftPeriod(-1),
                  icon: Icon(
                    Icons.chevron_left_rounded,
                    color: context.brandText,
                  ),
                ),
                Text(
                  periodLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onShiftPeriod(1),
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: context.brandText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
