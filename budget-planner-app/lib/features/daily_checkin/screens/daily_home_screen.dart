import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/services/app_time_service.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_helper.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../budget_setup/screens/plan_overview_screen.dart';
import '../../reports/screens/monthly_report_screen.dart';
import '../../reports/screens/history_timeline_screen.dart';
import '../controllers/daily_checkin_controller.dart';
import '../controllers/savings_goals_controller.dart';
import '../widgets/expandable_expense_card.dart';
import '../widgets/unexpected_expense_sheet.dart';
import '../widgets/smart_receipt_scanner_sheet.dart';
import '../widgets/piggy_bank_card.dart';
import '../widgets/remaining_days_budget_card.dart';
import '../widgets/daily_checkin_header.dart';
import '../../../core/widgets/app_drawer.dart';
import '../../budget_setup/controllers/budget_plan_controller.dart';
import '../../reports/controllers/report_controller.dart';
import '../../profile/screens/profile_screen.dart';

class MainShellScreen extends ConsumerWidget {
  const MainShellScreen({super.key});

  static const List<Widget> _screens = [
    DailyHomeScreen(),
    PlanOverviewScreen(),
    MonthlyReportScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = ref.watch(mainNavIndexProvider);

    return Scaffold(
      body: IndexedStack(
        index: currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: context.cardBg,
          border: context.isDark
              ? Border(top: BorderSide(color: context.borderCol, width: 0.8))
              : null,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: context.isDark ? 0.25 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: currentIndex,
          onTap: (index) {
            ref.read(mainNavIndexProvider.notifier).state = index;
            final appTime = ref.read(appTimeProvider);
            if (index == 0) {
              ref.read(dailyCheckInControllerProvider.notifier).loadTodayData();
            } else if (index == 1) {
              ref.read(budgetPlanControllerProvider.notifier).fetchCurrentPlan();
            } else if (index == 2) {
              ref.read(monthlyReportControllerProvider.notifier).loadReport(appTime.month, appTime.year);
            }
          },
          items: [
            BottomNavigationBarItem(
              icon: const Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home_rounded, color: context.brandText),
              label: 'Trang chủ',
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.account_balance_wallet_outlined),
              activeIcon: Icon(Icons.account_balance_wallet_rounded, color: context.brandText),
              label: 'Ngân sách',
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.pie_chart_outline_rounded),
              activeIcon: Icon(Icons.pie_chart_rounded, color: context.brandText),
              label: 'Báo cáo',
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.person_outline_rounded),
              activeIcon: Icon(Icons.person_rounded, color: context.brandText),
              label: 'Hồ sơ',
            ),
          ],
        ),
      ),
    );
  }
}

class DailyHomeScreen extends ConsumerStatefulWidget {
  const DailyHomeScreen({super.key});

  @override
  ConsumerState<DailyHomeScreen> createState() => _DailyHomeScreenState();
}

class _DailyHomeScreenState extends ConsumerState<DailyHomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final homeState = ref.watch(dailyCheckInControllerProvider);
    final user = ref.watch(authControllerProvider).user;
    final appTime = ref.watch(appTimeProvider);
    final pendingExpenses = homeState.expenses.where((e) => e.status == 'pending').toList();
    final checkedInExpenses =
        homeState.expenses.where((e) => e.status != 'pending' && !e.isUnexpected).toList();
    final unexpectedExpenses = homeState.expenses.where((e) => e.isUnexpected).toList();
    final doneCount = checkedInExpenses.length;
    final isTodaySelected = DateHelper.isSameDay(homeState.selectedDate, appTime.now);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: context.scaffoldBg,
      drawer: const AppDrawer(),
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.menu_rounded, color: context.brandText),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: Text(
          'Budget Planner',
          style: AppTextStyles.headingMedium(color: context.brandText).copyWith(
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.document_scanner_rounded, color: context.brandText),
            tooltip: 'Quét / Dán hóa đơn',
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => SmartReceiptScannerSheet(
                  onApply: (amount, reason, category) async {
                    ref.read(budgetPlanControllerProvider.notifier).incrementActualSpent(amount);
                    await ref
                        .read(dailyCheckInControllerProvider.notifier)
                        .addUnexpectedExpense(amount, reason, category: category.id);
                  },
                ),
              );
            },
          ),
          if (homeState.isSyncing)
            const Padding(
              padding: EdgeInsets.only(right: 12.0),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryDark),
                ),
              ),
            ),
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
      body: homeState.isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : RefreshIndicator(
              color: AppColors.primaryDark,
              onRefresh: () => ref.read(dailyCheckInControllerProvider.notifier).syncOfflineData(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Bộ chọn ngày xem lịch sử chi tiêu
                    DailyCheckInHeader(
                      selectedDate: homeState.selectedDate,
                      canGoNext: !isTodaySelected,
                      onPreviousDay: () {
                        final prev = homeState.selectedDate.subtract(const Duration(days: 1));
                        ref.read(dailyCheckInControllerProvider.notifier).setSelectedDate(prev);
                      },
                      onNextDay: () {
                        final next = homeState.selectedDate.add(const Duration(days: 1));
                        if (!next.isAfter(appTime.now)) {
                          ref.read(dailyCheckInControllerProvider.notifier).setSelectedDate(next);
                        }
                      },
                      onSelectDate: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: homeState.selectedDate.isAfter(appTime.now)
                              ? appTime.now
                              : homeState.selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: appTime.now,
                        );
                        if (picked != null && context.mounted) {
                          await ref
                              .read(dailyCheckInControllerProvider.notifier)
                              .setSelectedDate(picked);
                        }
                      },
                    ),
                    const SizedBox(height: 10),

                    // Piggy Bank Header Card
                    PiggyBankCard(
                      currentSavings: homeState.piggyBankSavings,
                      savingsGoal: homeState.savingsGoal,
                    ),

                    const SizedBox(height: 14),

                    // Badge thông tin số ngày còn lại & hạn mức TB mỗi ngày (Hỗ trợ Cân đối linh hoạt)
                    Builder(
                      builder: (context) {
                        final remainingDays = appTime.remainingDays;
                        final plan = ref.watch(budgetPlanControllerProvider).plan;
                        final totalBudget = plan != null && plan.initialBudget > 0
                            ? plan.initialBudget
                            : homeState.savingsGoal;
                        final actualSpent = plan?.actualSpent ?? 0.0;
                        final buffer = plan?.contingencyBuffer ?? 0.0;

                        return RemainingDaysBudgetCard(
                          remainingDays: remainingDays,
                          activeDays: plan?.activeDays ?? appTime.daysInMonth,
                          totalBudget: totalBudget,
                          actualSpent: actualSpent,
                          contingencyBuffer: buffer,
                        );
                      },
                    ),

                    const SizedBox(height: 24),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          DateHelper.isSameDay(homeState.selectedDate, appTime.now)
                              ? 'Danh sách chi tiêu hôm nay'
                              : 'Danh sách chi tiêu ${DateHelper.formatShortDay(homeState.selectedDate)}',
                          style: AppTextStyles.headingSmall(color: context.textPrimary).copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (homeState.expenses.any((e) => e.status == 'pending'))
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: context.softPrimaryBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${homeState.expenses.where((e) => e.status == "pending").length} khoản còn lại',
                              style: TextStyle(
                                color: context.brandText,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (pendingExpenses.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: context.isDark
                                ? [context.cardBg, const Color(0xFF17261F)]
                                : [
                                    Colors.white,
                                    const Color(0xFFF0FDF4).withValues(alpha: 0.8),
                                  ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: context.isDark ? context.borderCol : const Color(0xFFBBF7D0),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: context.isDark ? 0.2 : 0.03),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: context.softPrimaryBg,
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF22C55E).withValues(alpha: 0.2),
                                    blurRadius: 20,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.celebration_rounded,
                                  size: 38,
                                  color: Color(0xFF16A34A),
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              'Tuyệt vời! 🎉',
                              style: AppTextStyles.headingLarge(color: context.brandText).copyWith(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              isTodaySelected
                                  ? 'Bạn đã hoàn thành tất cả chi tiêu hôm nay'
                                  : 'Bạn đã hoàn thành tất cả chi tiêu ngày ${DateHelper.formatShortDay(homeState.selectedDate)}',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodyLarge(color: context.textPrimary).copyWith(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Mọi khoản "Không tiêu" đã được cộng dồn an toàn vào Heo đất. Xem lại các mục đã chọn trong mục "Lịch sử chi tiêu" ở thanh bên.',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodyMedium(color: context.textSecondary).copyWith(
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: context.brandText),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  ),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => const HistoryTimelineScreen()),
                                    );
                                  },
                                  icon: Icon(Icons.history_rounded, size: 18, color: context.brandText),
                                  label: Text(
                                    'Xem lịch sử ($doneCount đã chọn)',
                                    style: AppTextStyles.bodyMedium(color: context.brandText).copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: context.borderCol),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                              ),
                              onPressed: () {
                                showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (_) => const UnexpectedExpenseSheet(),
                                );
                              },
                              icon: Icon(Icons.add_rounded, size: 18, color: context.textPrimary),
                              label: Text(
                                'Có chi phí phát sinh?',
                                style: AppTextStyles.bodyMedium(color: context.textPrimary).copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: pendingExpenses.length,
                        itemBuilder: (context, index) {
                          final expense = pendingExpenses[index];
                          return ExpandableExpenseCard(
                            key: ValueKey(expense.id),
                            expense: expense,
                            onStatusChange: (status, actualAmount) async {
                              final success = await ref
                                  .read(dailyCheckInControllerProvider.notifier)
                                  .processCheckIn(
                                      date: homeState.selectedDate,
                                      itemId: expense.id,
                                      status: status,
                                      actualAmount: actualAmount);
                              
                              if (!mounted) return;
                              final messenger = ScaffoldMessenger.of(this.context);
                              if (success) {
                                messenger.hideCurrentSnackBar();
                                if (status == 'skipped') {
                                  final activeGoal = ref.read(savingsGoalsControllerProvider).activeGoal;
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Row(
                                        children: [
                                          const Icon(Icons.savings_rounded, color: Colors.white, size: 18),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'Đã rót +${CurrencyFormatter.formatVND(expense.amount)} vào ${activeGoal?.title ?? "Heo đất"} 🎉',
                                              style: const TextStyle(fontWeight: FontWeight.w600),
                                            ),
                                          ),
                                        ],
                                      ),
                                      backgroundColor: AppColors.primaryDark,
                                      behavior: SnackBarBehavior.floating,
                                      duration: const Duration(seconds: 4),
                                      action: SnackBarAction(
                                        label: 'Hoàn tác',
                                        textColor: Colors.white,
                                        onPressed: () {
                                          ref.read(dailyCheckInControllerProvider.notifier).processCheckIn(
                                                date: homeState.selectedDate,
                                                itemId: expense.id,
                                                status: 'pending',
                                              );
                                        },
                                      ),
                                    ),
                                  );
                                } else if (status == 'completed') {
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Đã ghi ${expense.name}: ${CurrencyFormatter.formatVND(actualAmount ?? expense.amount)}',
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                      duration: const Duration(seconds: 4),
                                      action: SnackBarAction(
                                        label: 'Hoàn tác',
                                        onPressed: () {
                                          ref.read(dailyCheckInControllerProvider.notifier).processCheckIn(
                                                date: homeState.selectedDate,
                                                itemId: expense.id,
                                                status: 'pending',
                                              );
                                        },
                                      ),
                                    ),
                                  );
                                }
                              } else {
                                messenger.showSnackBar(
                                  const SnackBar(
                                    content: Text('Lỗi: Không thể lưu thay đổi, hệ thống đã hoàn tác.'),
                                    backgroundColor: AppColors.warningRed,
                                  ),
                                );
                              }
                            },
                            onEdit: expense.isUnexpected
                                ? () {
                                    showModalBottomSheet(
                                      context: context,
                                      isScrollControlled: true,
                                      backgroundColor: Colors.transparent,
                                      builder: (_) => UnexpectedExpenseSheet(editingExpense: expense),
                                    );
                                  }
                                : null,
                            onDelete: expense.isUnexpected
                                ? () async {
                                    final confirmed = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        title: const Text('Xóa khoản chi phát sinh?'),
                                        content: Text(
                                          'Bạn chắc chắn muốn xóa "${expense.name}" (${CurrencyFormatter.formatVND(expense.amount)})?',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(ctx, false),
                                            child: const Text('Hủy'),
                                          ),
                                          TextButton(
                                            onPressed: () => Navigator.pop(ctx, true),
                                            child: const Text(
                                              'Xóa',
                                              style: TextStyle(color: AppColors.warningRed),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirmed == true && context.mounted) {
                                      await ref
                                          .read(dailyCheckInControllerProvider.notifier)
                                          .deleteUnexpectedExpense(expense.id);
                                    }
                                  }
                                : null,
                          );
                        },
                      ),

                    if (checkedInExpenses.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        decoration: BoxDecoration(
                          color: context.cardBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: context.borderCol, width: 0.8),
                        ),
                        child: Theme(
                          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                            tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                            leading: Icon(Icons.check_circle_outline_rounded, color: context.brandText, size: 20),
                            title: Text(
                              'Đã check-in (${checkedInExpenses.length} khoản)',
                              style: AppTextStyles.bodyLarge(color: context.textPrimary).copyWith(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            children: checkedInExpenses.map((item) {
                              final isSkipped = item.status == 'skipped';
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Row(
                                  children: [
                                    Icon(
                                      isSkipped ? Icons.savings_rounded : Icons.check_circle_rounded,
                                      size: 16,
                                      color: isSkipped ? context.brandText : AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${item.name} • ${CurrencyFormatter.formatVND(item.displayAmount)}',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: context.textPrimary,
                                          decoration: isSkipped ? TextDecoration.lineThrough : null,
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: () {
                                        ref.read(dailyCheckInControllerProvider.notifier).processCheckIn(
                                              date: homeState.selectedDate,
                                              itemId: item.id,
                                              status: 'pending',
                                            );
                                      },
                                      child: Text(
                                        'Hoàn tác',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: context.brandText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ],

                    if (unexpectedExpenses.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Chi phát sinh đã ghi nhận',
                            style: AppTextStyles.headingSmall(color: context.textPrimary),
                          ),
                          Text(
                            '${unexpectedExpenses.length} khoản',
                            style: AppTextStyles.bodyMedium(color: AppColors.orangeTag).copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: unexpectedExpenses.length,
                        itemBuilder: (context, index) {
                          final expense = unexpectedExpenses[index];
                          return ExpandableExpenseCard(
                            key: ValueKey('unexpected_${expense.id}'),
                            expense: expense,
                            onStatusChange: (_, __) {},
                            onEdit: () {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) => UnexpectedExpenseSheet(editingExpense: expense),
                              );
                            },
                            onDelete: () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  title: const Text('Xóa khoản chi phát sinh?'),
                                  content: Text(
                                    'Bạn chắc chắn muốn xóa "${expense.name}" (${CurrencyFormatter.formatVND(expense.amount)})?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, false),
                                      child: const Text('Hủy'),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: const Text(
                                        'Xóa',
                                        style: TextStyle(color: AppColors.warningRed),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed == true && context.mounted) {
                                ref
                                    .read(budgetPlanControllerProvider.notifier)
                                    .incrementActualSpent(-expense.amount);
                                await ref
                                    .read(dailyCheckInControllerProvider.notifier)
                                    .deleteUnexpectedExpense(expense.id);
                              }
                            },
                          );
                        },
                      ),
                    ],

                    const SizedBox(height: 80), // Padding for FAB
                  ],
                ),
              ),
            ),

      // Solid Emerald Green FAB [+] matching Stitch AI Image 2 (Middle)
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => const UnexpectedExpenseSheet(),
          );
        },
        backgroundColor: AppColors.primaryDark,
        child: const Icon(Icons.add_rounded, size: 30, color: Colors.white),
      ),
    );
  }
}

