import 'package:currency_text_input_formatter/currency_text_input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../models/daily_expense_model.dart';

class ExpandableExpenseCard extends StatefulWidget {
  final DailyExpenseModel expense;
  final void Function(String status, double? actualAmount) onStatusChange;

  /// Chỉ dùng cho khoản chi phát sinh (isUnexpected): mở sheet Sửa / Xóa.
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const ExpandableExpenseCard({
    super.key,
    required this.expense,
    required this.onStatusChange,
    this.onEdit,
    this.onDelete,
  });

  @override
  State<ExpandableExpenseCard> createState() => _ExpandableExpenseCardState();
}

class _ExpandableExpenseCardState extends State<ExpandableExpenseCard> {
  late final TextEditingController _amountController;
  bool _isExpanded = false;
  bool _isDismissing = false;
  String? _amountError;

  String get _initialAmount =>
      CurrencyFormatter.formatVND(widget.expense.displayAmount, showSymbol: false);

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(text: _initialAmount);
  }

  @override
  void didUpdateWidget(covariant ExpandableExpenseCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expense.id != widget.expense.id ||
        oldWidget.expense.displayAmount != widget.expense.displayAmount ||
        oldWidget.expense.status != widget.expense.status) {
      _amountController.text = _initialAmount;
      _amountError = null;
      _isDismissing = false;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _handleAction(String status) async {
    if (_isDismissing) return;
    double? actualAmount;
    if (status == 'completed') {
      final input = _amountController.text;
      final digitsOnly = input.replaceAll(RegExp(r'[^\d]'), '');
      actualAmount = input == _initialAmount
          ? widget.expense.displayAmount
          : (digitsOnly.isEmpty ? null : double.tryParse(digitsOnly));
      if (actualAmount == null || !actualAmount.isFinite || actualAmount < 0) {
        setState(() => _amountError = 'Nhập số tiền hợp lệ.');
        return;
      }
    }
    FocusScope.of(context).unfocus();

    // Haptic Feedback
    if (status == 'skipped') {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }

    // 1. Collapse card & start dismiss animation
    setState(() {
      _isExpanded = false;
      _isDismissing = true;
    });

    // 2. Chờ animation hoàn thành rồi mới gọi callback
    await Future.delayed(const Duration(milliseconds: 320));
    if (!mounted) return;

    // 3. Notify parent — triggers Riverpod state update
    widget.onStatusChange(status, actualAmount);
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'completed':
        return const Color(0xFFDCFCE7);
      case 'skipped':
        return const Color(0xFFF0FDF4);
      default:
        return Colors.transparent;
    }
  }

  Widget _buildStatusBadge(String status) {
    if (status == 'pending') return const SizedBox.shrink();
    final isCompleted = status == 'completed';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isCompleted ? const Color(0xFFD1FAE5) : const Color(0xFFE5E7EB),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isCompleted ? Icons.check_circle_rounded : Icons.cancel_rounded,
            size: 12,
            color:
                isCompleted ? AppColors.primaryDark : AppColors.textSecondary,
          ),
          const SizedBox(width: 4),
          Text(
            isCompleted ? 'Đã tiêu' : 'Không tiêu',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color:
                  isCompleted ? AppColors.primaryDark : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.expense.status;
    final isDone = status == 'completed' || status == 'skipped';

    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      child: _isDismissing
          ? const SizedBox.shrink()
          : _buildCard(context, status, isDone),
    );
  }

  Widget _buildCard(BuildContext context, String status, bool isDone) {
    final cat = widget.expense.categoryInfo;

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 12.0),
      decoration: BoxDecoration(
        color: isDone
            ? (context.isDark ? context.softPrimaryBg : _getStatusColor(status))
            : context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDone
              ? (status == 'completed'
                  ? (context.isDark
                      ? AppColors.primary.withValues(alpha: 0.5)
                      : const Color(0xFFBBF7D0))
                  : context.borderCol)
              : context.borderCol,
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            setState(() {
              _isExpanded = !_isExpanded;
            });
          },
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Row(
                  children: [
                    // Dynamic Category Icon badge
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: widget.expense.isUnexpected
                            ? const Color(0xFFFFEDD5)
                            : (status == 'skipped'
                                ? const Color(0xFFE5E7EB)
                                : cat.backgroundColor),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        widget.expense.isUnexpected
                            ? Icons.add_circle_outline_rounded
                            : cat.icon,
                        color: widget.expense.isUnexpected
                            ? AppColors.orangeTag
                            : (status == 'skipped'
                                ? AppColors.textSecondary
                                : cat.color),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Name & Short Amount & Category Tag
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.expense.name,
                            style: AppTextStyles.bodyLarge(
                                    color: context.textPrimary)
                                .copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              decoration: status == 'skipped'
                                  ? TextDecoration.lineThrough
                                  : null,
                              decorationColor: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Text(
                                CurrencyFormatter.formatShort(
                                    widget.expense.displayAmount),
                                style: AppTextStyles.bodyMedium(
                                        color: AppColors.textSecondary)
                                    .copyWith(
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: cat.backgroundColor,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  cat.name,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: cat.color,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              _buildStatusBadge(status),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Chevron indicator arrow
                    Icon(
                      _isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: AppColors.textMuted,
                      size: 24,
                    ),
                  ],
                ),

                // Expanded Action Buttons
                if (_isExpanded) ...[
                  const SizedBox(height: 16),
                  if (widget.expense.isUnexpected)
                    // Khoản chi phát sinh: cho phép Sửa / Xóa
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryDark,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () {
                              setState(() => _isExpanded = false);
                              widget.onEdit?.call();
                            },
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.edit_rounded, size: 18),
                                SizedBox(width: 6),
                                Text('Sửa',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFEF2F2),
                              foregroundColor: AppColors.warningRed,
                              elevation: 0,
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () {
                              setState(() => _isExpanded = false);
                              widget.onDelete?.call();
                            },
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.delete_outline_rounded, size: 18),
                                SizedBox(width: 6),
                                Text('Xóa',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  else ...[
                    if (status != 'completed') ...[
                      TextField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          CurrencyTextInputFormatter.currency(
                            locale: 'vi_VN',
                            symbol: '',
                            decimalDigits: 0,
                          ),
                        ],
                        onChanged: (_) {
                          if (_amountError != null) {
                            setState(() => _amountError = null);
                          }
                        },
                        decoration: InputDecoration(
                          labelText: 'Số tiền thực chi',
                          suffixText: 'đ',
                          errorText: _amountError,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      children: [
                        // Green button [Có tiêu]
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: status == 'completed'
                                  ? AppColors.primaryDark.withValues(alpha: 0.5)
                                  : AppColors.primaryDark,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => _handleAction(status == 'completed'
                                ? 'pending'
                                : 'completed'),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.check_rounded, size: 18),
                                const SizedBox(width: 6),
                                Text(
                                  status == 'completed'
                                      ? 'Hoàn tác'
                                      : 'Có tiêu',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Gray button [Không tiêu]
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: status == 'skipped'
                                  ? const Color(0xFFD1D5DB)
                                  : const Color(0xFFE5E7EB),
                              foregroundColor: AppColors.textPrimary,
                              elevation: 0,
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => _handleAction(
                                status == 'skipped' ? 'pending' : 'skipped'),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.close_rounded,
                                    size: 18, color: AppColors.textSecondary),
                                const SizedBox(width: 6),
                                Text(
                                  status == 'skipped'
                                      ? 'Hoàn tác'
                                      : 'Không tiêu',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );

    if (widget.expense.isUnexpected) {
      return card;
    }

    return Slidable(
      key: ValueKey('slidable_${widget.expense.id}'),
      startActionPane: ActionPane(
        motion: const DrawerMotion(),
        extentRatio: 0.28,
        children: [
          SlidableAction(
            onPressed: (_) =>
                _handleAction(status == 'completed' ? 'pending' : 'completed'),
            backgroundColor: AppColors.primaryDark,
            foregroundColor: Colors.white,
            icon: status == 'completed'
                ? Icons.undo_rounded
                : Icons.check_rounded,
            label: status == 'completed' ? 'Hoàn tác' : 'Đã tiêu',
            borderRadius: BorderRadius.circular(18),
          ),
        ],
      ),
      endActionPane: ActionPane(
        motion: const DrawerMotion(),
        extentRatio: 0.30,
        children: [
          SlidableAction(
            onPressed: (_) =>
                _handleAction(status == 'skipped' ? 'pending' : 'skipped'),
            backgroundColor: AppColors.successGreen,
            foregroundColor: Colors.white,
            icon: status == 'skipped'
                ? Icons.undo_rounded
                : Icons.savings_rounded,
            label: status == 'skipped' ? 'Hoàn tác' : 'Không tiêu',
            borderRadius: BorderRadius.circular(18),
          ),
        ],
      ),
      child: card,
    );
  }
}
