import 'package:currency_text_input_formatter/currency_text_input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:month_picker_dialog/month_picker_dialog.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/services/app_time_service.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_helper.dart';
import '../../../models/daily_expense_model.dart';
import '../../daily_checkin/services/daily_checkin_service.dart';
import '../controllers/report_controller.dart';

class HistoryTimelineScreen extends ConsumerStatefulWidget {
  const HistoryTimelineScreen({super.key});

  @override
  ConsumerState<HistoryTimelineScreen> createState() =>
      _HistoryTimelineScreenState();
}

class _HistoryTimelineScreenState extends ConsumerState<HistoryTimelineScreen> {
  DateTime _selectedMonth =
      DateTime(AppTimeService.current.year, AppTimeService.current.month);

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
    final picked = await showMonthPicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedMonth = DateTime(picked.year, picked.month);
      });
      ref
          .read(historyTimelineControllerProvider.notifier)
          .loadHistory(_selectedMonth.month, _selectedMonth.year);
    }
  }

  Future<void> _editAmount(DailyExpenseModel expense) async {
    final controller = ref.read(historyTimelineControllerProvider.notifier);
    final result = await showDialog<CheckInSaveResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _EditHistoryAmountDialog(
        expense: expense,
        onSave: (amount) => controller.editAmount(expense, amount),
      ),
    );
    if (!mounted || result != CheckInSaveResult.queued) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Đã lưu trên thiết bị. App sẽ đồng bộ khi có mạng.')),
    );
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
            icon: const Icon(Icons.chevron_left_rounded,
                color: AppColors.primaryDark),
            onPressed: () {
              setState(() {
                _selectedMonth =
                    DateTime(_selectedMonth.year, _selectedMonth.month - 1);
              });
              ref
                  .read(historyTimelineControllerProvider.notifier)
                  .loadHistory(_selectedMonth.month, _selectedMonth.year);
            },
            tooltip: 'Tháng trước',
          ),
          Flexible(
            child: InkWell(
              onTap: _pickMonth,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: 16,
                      color: AppColors.primaryDark,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Tháng ${_selectedMonth.month}/${_selectedMonth.year}',
                        style: AppTextStyles.headingSmall(
                                color: AppColors.primaryDark)
                            .copyWith(
                                fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.chevron_right_rounded,
              color:
                  isCurrentMonth ? AppColors.textMuted : AppColors.primaryDark,
            ),
            onPressed: isCurrentMonth
                ? null
                : () {
                    setState(() {
                      _selectedMonth = DateTime(
                          _selectedMonth.year, _selectedMonth.month + 1);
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
          style:
              AppTextStyles.headingMedium(color: context.textPrimary).copyWith(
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
                  ? const Center(
                      child:
                          CircularProgressIndicator(color: AppColors.primary))
                  : historyState.errorMessage != null
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(24),
                          children: [
                            SizedBox(
                                height:
                                    MediaQuery.of(context).size.height * 0.2),
                            const Icon(Icons.cloud_off_rounded,
                                size: 42, color: AppColors.warningRed),
                            const SizedBox(height: 12),
                            Text(
                              'Không thể tải lịch sử chi tiêu. Vui lòng thử lại.',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodyMedium(
                                  color: AppColors.textPrimary),
                            ),
                            const SizedBox(height: 12),
                            Center(
                              child: TextButton.icon(
                                onPressed: () => ref
                                    .read(historyTimelineControllerProvider
                                        .notifier)
                                    .loadHistory(_selectedMonth.month,
                                        _selectedMonth.year),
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
                                SizedBox(
                                    height: MediaQuery.of(context).size.height *
                                        0.25),
                                Center(
                                  child: Text(
                                    'Chưa có dữ liệu lịch sử cho Tháng ${_selectedMonth.month}/${_selectedMonth.year}.',
                                    style: AppTextStyles.bodyMedium(
                                        color: AppColors.textSecondary),
                                  ),
                                ),
                              ],
                            )
                          : _HistoryByDay(
                              expenses: historyList,
                              onEditAmount: _editAmount,
                            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryByDay extends StatelessWidget {
  const _HistoryByDay({required this.expenses, required this.onEditAmount});

  final List<DailyExpenseModel> expenses;
  final ValueChanged<DailyExpenseModel> onEditAmount;

  @override
  Widget build(BuildContext context) {
    final expensesByDay = <DateTime, List<DailyExpenseModel>>{};
    for (final expense in expenses) {
      final day = DateUtils.dateOnly(expense.date);
      (expensesByDay[day] ??= []).add(expense);
    }
    final days = expensesByDay.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      itemCount: days.length,
      itemBuilder: (context, index) {
        final day = days[index];
        final actualTotal = day.value
            .fold<double>(0, (total, item) => total + item.spentAmount);

        return Padding(
          key: ValueKey(day.key),
          padding: EdgeInsets.only(bottom: index == days.length - 1 ? 0 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        DateHelper.formatShortDay(day.key),
                        style: AppTextStyles.headingSmall(
                            color: context.textPrimary),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        'Thực chi ${CurrencyFormatter.formatVND(actualTotal)}',
                        textAlign: TextAlign.end,
                        style:
                            AppTextStyles.bodyMedium(color: context.textPrimary)
                                .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              for (final expense in day.value)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _HistoryExpenseTile(
                    expense: expense,
                    onEditAmount: expense.isCompleted &&
                            !expense.isUnexpected &&
                            expense.id.isNotEmpty
                        ? () => onEditAmount(expense)
                        : null,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _HistoryExpenseTile extends StatelessWidget {
  const _HistoryExpenseTile({required this.expense, this.onEditAmount});

  final DailyExpenseModel expense;
  final VoidCallback? onEditAmount;

  @override
  Widget build(BuildContext context) {
    final category = expense.categoryInfo;
    final skipped = expense.isSkipped;
    final unexpected = expense.isUnexpected;
    final strikeThrough = skipped ? TextDecoration.lineThrough : null;
    final status = skipped
        ? 'Đã bỏ qua'
        : unexpected
            ? 'Phát sinh'
            : expense.isCompleted
                ? 'Đã tiêu'
                : 'Chưa check-in';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.borderCol, width: 0.8),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: unexpected
                  ? const Color(0xFFFFEDD5)
                  : (skipped
                      ? const Color(0xFFF3F4F6)
                      : category.backgroundColor),
              shape: BoxShape.circle,
            ),
            child: Icon(
              unexpected ? Icons.add_circle_outline_rounded : category.icon,
              color: unexpected
                  ? AppColors.orangeTag
                  : (skipped ? AppColors.textMuted : category.color),
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  expense.name,
                  style: AppTextStyles.bodyLarge(color: context.textPrimary)
                      .copyWith(
                    fontWeight: FontWeight.bold,
                    decoration: strikeThrough,
                  ),
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 6,
                  runSpacing: 3,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: category.backgroundColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        category.name,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: category.color,
                        ),
                      ),
                    ),
                    Text(
                      status,
                      style: AppTextStyles.bodyMedium(
                              color: AppColors.textSecondary)
                          .copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            CurrencyFormatter.formatVND(expense.displayAmount),
            style: AppTextStyles.bodyLarge(
              color: skipped ? AppColors.textMuted : context.textPrimary,
            ).copyWith(
              fontWeight: FontWeight.bold,
              decoration: strikeThrough,
            ),
          ),
          if (onEditAmount != null)
            IconButton(
              tooltip: 'Sửa số tiền',
              icon:
                  Icon(Icons.edit_outlined, size: 18, color: context.brandText),
              onPressed: onEditAmount,
            ),
        ],
      ),
    );
  }
}

class _EditHistoryAmountDialog extends StatefulWidget {
  const _EditHistoryAmountDialog({required this.expense, required this.onSave});

  final DailyExpenseModel expense;
  final Future<CheckInSaveResult> Function(double) onSave;

  @override
  State<_EditHistoryAmountDialog> createState() =>
      _EditHistoryAmountDialogState();
}

class _EditHistoryAmountDialogState extends State<_EditHistoryAmountDialog> {
  late final TextEditingController _amount;
  bool _saving = false;
  String? _error;

  late final String _initialFormatted;

  @override
  void initState() {
    super.initState();
    _initialFormatted = CurrencyFormatter.formatVND(
      widget.expense.displayAmount,
      showSymbol: false,
    );
    _amount = TextEditingController(text: _initialFormatted)
      ..selection =
          TextSelection(baseOffset: 0, extentOffset: _initialFormatted.length);
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final original = widget.expense.displayAmount;
    final amount = _amount.text == _initialFormatted
        ? original
        : double.tryParse(_amount.text.replaceAll(RegExp(r'[^\d]'), ''));
    if (amount == null || !amount.isFinite || amount < 0) {
      setState(() => _error = 'Nhập số tiền hợp lệ.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final result = await widget.onSave(amount);
      if (!mounted) return;
      if (result != CheckInSaveResult.rejected) {
        Navigator.pop(context, result);
        return;
      }
    } catch (_) {
      if (!mounted) return;
    }
    setState(() {
      _saving = false;
      _error =
          'Chưa lưu được số tiền. Hãy tải lại lịch sử nếu khoản chi đã thay đổi.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        title: const Text('Sửa số tiền'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                '${widget.expense.name} · ${DateHelper.formatDayMonth(widget.expense.date)}'),
            const SizedBox(height: 16),
            TextField(
              controller: _amount,
              enabled: !_saving,
              autofocus: true,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                CurrencyTextInputFormatter.currency(
                  locale: 'vi_VN',
                  symbol: '',
                  decimalDigits: 0,
                ),
              ],
              onSubmitted: (_) => _save(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                labelText: 'Số tiền thực chi',
                suffixText: 'đ',
                errorText: _error,
                errorMaxLines: 3,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Đang lưu…' : 'Lưu'),
          ),
        ],
      ),
    );
  }
}
