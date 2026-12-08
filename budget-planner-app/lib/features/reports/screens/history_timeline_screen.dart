import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/services/app_time_service.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_helper.dart';
import '../controllers/report_controller.dart';

class HistoryTimelineScreen extends ConsumerStatefulWidget {
  const HistoryTimelineScreen({super.key});

  @override
  ConsumerState<HistoryTimelineScreen> createState() => _HistoryTimelineScreenState();
}

class _HistoryTimelineScreenState extends ConsumerState<HistoryTimelineScreen> {
  DateTime _selectedMonth = DateTime(AppTimeService.current.year, AppTimeService.current.month);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(historyTimelineControllerProvider.notifier)
          .loadHistory(_selectedMonth.month, _selectedMonth.year);
    });
  }

  Future<void> _pickMonth() async {
    final now = AppTimeService.current.now;
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked != null) {
      setState(() {
        _selectedMonth = DateTime(picked.year, picked.month);
      });
      ref
          .read(historyTimelineControllerProvider.notifier)
          .loadHistory(_selectedMonth.month, _selectedMonth.year);
    }
  }

  Widget _buildMonthSelector() {
    final now = AppTimeService.current.now;
    final isCurrentMonth =
        _selectedMonth.year == now.year && _selectedMonth.month == now.month;

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: context.isDark ? Border.all(color: context.borderCol) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded, color: AppColors.primaryDark),
            onPressed: () {
              setState(() {
                _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
              });
              ref
                  .read(historyTimelineControllerProvider.notifier)
                  .loadHistory(_selectedMonth.month, _selectedMonth.year);
            },
            tooltip: 'Tháng trước',
          ),
          InkWell(
            onTap: _pickMonth,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_rounded, size: 16, color: AppColors.primaryDark),
                  const SizedBox(width: 8),
                  Text(
                    'Tháng ${_selectedMonth.month}/${_selectedMonth.year}',
                    style: AppTextStyles.headingSmall(color: AppColors.primaryDark).copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.chevron_right_rounded,
              color: isCurrentMonth ? AppColors.textMuted : AppColors.primaryDark,
            ),
            onPressed: isCurrentMonth
                ? null
                : () {
                    setState(() {
                      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
                    });
                    ref
                        .read(historyTimelineControllerProvider.notifier)
                        .loadHistory(_selectedMonth.month, _selectedMonth.year);
                  },
            tooltip: 'Tháng sau',
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final historyState = ref.watch(historyTimelineControllerProvider);
    final historyList = historyState.history;

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Lịch sử chi tiêu',
          style: AppTextStyles.headingMedium(color: context.textPrimary).copyWith(
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.calendar_month_rounded, color: context.brandText),
            onPressed: _pickMonth,
            tooltip: 'Chọn tháng',
          ),
        ],
      ),
      body: Column(
        children: [
          _buildMonthSelector(),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primaryDark,
              onRefresh: () async {
                await ref
                    .read(historyTimelineControllerProvider.notifier)
                    .loadHistory(_selectedMonth.month, _selectedMonth.year);
              },
              child: historyState.isLoading
                  ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                  : historyState.errorMessage != null
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(24),
                          children: [
                            SizedBox(height: MediaQuery.of(context).size.height * 0.2),
                            const Icon(Icons.cloud_off_rounded, size: 42, color: AppColors.warningRed),
                            const SizedBox(height: 12),
                            Text(
                              'Không thể tải lịch sử chi tiêu. Vui lòng thử lại.',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodyMedium(color: AppColors.textPrimary),
                            ),
                            const SizedBox(height: 12),
                            Center(
                              child: TextButton.icon(
                                onPressed: () => ref
                                    .read(historyTimelineControllerProvider.notifier)
                                    .loadHistory(_selectedMonth.month, _selectedMonth.year),
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Thử lại'),
                              ),
                            ),
                          ],
                        )
                  : historyList.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                            Center(
                              child: Text(
                                'Chưa có dữ liệu lịch sử cho Tháng ${_selectedMonth.month}/${_selectedMonth.year}.',
                                style: AppTextStyles.bodyMedium(color: AppColors.textSecondary),
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(20),
                          itemCount: historyList.length,
              itemBuilder: (context, index) {
                final item = historyList[index];
                final cat = item.categoryInfo;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12.0),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: context.borderCol, width: 0.8),
                    ),
                    child: Row(
                      children: [
                        // Status Badge with Category Color
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: item.isUnexpected
                                ? const Color(0xFFFFEDD5)
                                : (item.isSkipped ? const Color(0xFFF3F4F6) : cat.backgroundColor),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            item.isUnexpected ? Icons.add_circle_outline_rounded : cat.icon,
                            color: item.isUnexpected
                                ? AppColors.orangeTag
                                : (item.isSkipped ? AppColors.textMuted : cat.color),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 14),

                        // Info
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.name,
                                style: AppTextStyles.bodyLarge(color: context.textPrimary).copyWith(
                                  fontWeight: FontWeight.bold,
                                  decoration: item.isSkipped ? TextDecoration.lineThrough : null,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: cat.backgroundColor,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      cat.name,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: cat.color,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      '${DateHelper.formatShortDay(item.date)} • ${item.isUnexpected ? "Phát sinh" : (item.isSkipped ? "Đã bỏ qua" : (item.isCompleted ? "Đã tiêu" : "Chưa check-in"))}',
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodyMedium(color: AppColors.textSecondary).copyWith(
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // Amount
                        Text(
                          CurrencyFormatter.formatVND(item.amount),
                          style: AppTextStyles.bodyLarge(
                            color: item.isSkipped ? AppColors.textMuted : context.textPrimary,
                          ).copyWith(
                            fontWeight: FontWeight.bold,
                            decoration: item.isSkipped ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    ),
  );
}
}
