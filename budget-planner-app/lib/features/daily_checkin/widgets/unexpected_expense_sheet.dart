import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/expense_categories.dart';
import '../../../core/services/custom_categories_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/manage_categories_sheet.dart';
import '../../../models/daily_expense_model.dart';
import '../controllers/daily_checkin_controller.dart';
import '../../budget_setup/controllers/budget_plan_controller.dart';
import 'smart_receipt_scanner_sheet.dart';

class UnexpectedExpenseSheet extends ConsumerStatefulWidget {
  /// Truyền vào khoản chi phát sinh cần SỬA; null = thêm mới.
  final DailyExpenseModel? editingExpense;

  const UnexpectedExpenseSheet({super.key, this.editingExpense});

  @override
  ConsumerState<UnexpectedExpenseSheet> createState() => _UnexpectedExpenseSheetState();
}

class _UnexpectedExpenseSheetState extends ConsumerState<UnexpectedExpenseSheet> {
  String _amountStr = '0';
  final _reasonController = TextEditingController();
  late ExpenseCategory _selectedCategory;
  bool _isSubmitting = false;

  bool get _isEdit => widget.editingExpense != null;

  @override
  void initState() {
    super.initState();
    final expense = widget.editingExpense;
    if (expense != null) {
      _amountStr = expense.amount.toStringAsFixed(0);
      _reasonController.text = expense.name;
      _selectedCategory = expense.categoryInfo;
    } else {
      _selectedCategory = ExpenseCategory.other;
    }

    _reasonController.addListener(_onReasonChanged);
  }

  void _onReasonChanged() {
    final text = _reasonController.text.trim();
    if (text.isNotEmpty && !_isEdit) {
      final detected = ExpenseCategory.detect(text);
      if (detected.id != _selectedCategory.id) {
        setState(() => _selectedCategory = detected);
      }
    }
  }

  @override
  void dispose() {
    _reasonController.removeListener(_onReasonChanged);
    _reasonController.dispose();
    super.dispose();
  }

  void _onKeyPress(String key) {
    setState(() {
      if (key == 'back') {
        if (_amountStr.length > 1) {
          _amountStr = _amountStr.substring(0, _amountStr.length - 1);
        } else {
          _amountStr = '0';
        }
      } else if (key == '000') {
        if (_amountStr != '0' && _amountStr.length + 3 <= 12) {
          _amountStr += '000';
        }
      } else {
        if (_amountStr == '0') {
          _amountStr = key;
        } else if (_amountStr.length < 12) {
          _amountStr += key;
        }
      }
    });
  }

  void _openSmartScanner() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SmartReceiptScannerSheet(
        onApply: (amount, reason, category) {
          setState(() {
            _amountStr = amount.toStringAsFixed(0);
            _reasonController.text = reason;
            _selectedCategory = category;
          });
        },
      ),
    );
  }

  void _submit() async {
    if (_isSubmitting) return;
    final double amount = double.tryParse(_amountStr) ?? 0;
    final String reason = _reasonController.text.trim();

    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập số tiền hợp lệ.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    // Optimistic UI for Budget Plan (thêm: += amount; sửa: += chênh lệch)
    final budgetNotifier = ref.read(budgetPlanControllerProvider.notifier);
    final double delta = _isEdit ? amount - widget.editingExpense!.amount : amount;
    budgetNotifier.incrementActualSpent(delta);

    final controller = ref.read(dailyCheckInControllerProvider.notifier);
    final bool success;
    try {
      if (_isEdit) {
        final expense = widget.editingExpense!;
        success = await controller.updateUnexpectedExpense(
          expense.id,
          expense.amount,
          amount,
          reason.isEmpty ? 'Phát sinh' : reason,
          category: _selectedCategory.id,
        );
      } else {
        success = await controller.addUnexpectedExpense(
          amount,
          reason.isEmpty ? 'Phát sinh' : reason,
          category: _selectedCategory.id,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }

    if (success && mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isEdit
              ? 'Đã cập nhật khoản chi phát sinh!'
              : 'Đã ghi nhận khoản chi phát sinh!'),
          backgroundColor: AppColors.successGreen,
        ),
      );
    } else if (!success && mounted) {
      // Rollback
      budgetNotifier.incrementActualSpent(-delta);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lỗi hệ thống, đã hoàn tác khoản chi.'),
          backgroundColor: AppColors.warningRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(customCategoriesProvider);
    final allCategories = ExpenseCategory.all;
    final double currentAmount = double.tryParse(_amountStr) ?? 0;
    final plan = ref.watch(budgetPlanControllerProvider).plan;
    final buffer = plan?.contingencyBuffer ?? 0.0;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag Handle
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderLight,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),

              // Title and Actions Header
              Row(
                children: [
                  // Smart scan button
                  InkWell(
                    onTap: _openSmartScanner,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: context.softPrimaryBg,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.document_scanner_rounded, size: 15, color: context.brandText),
                          const SizedBox(width: 4),
                          Text(
                            'Dán SMS',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: context.brandText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        _isEdit ? 'Chỉnh sửa khoản chi' : 'Ghi chi phát sinh',
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.headingMedium(color: context.textPrimary).copyWith(
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),

                  InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: context.inputBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.close_rounded, size: 20, color: context.textSecondary),
                    ),
                  ),
                ],
              ),

              // Contingency buffer badge if available
              if (buffer > 0) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.shield_outlined, size: 14, color: AppColors.primaryDark),
                      const SizedBox(width: 6),
                      Text(
                        'Quỹ dự phòng tháng: ${CurrencyFormatter.formatVND(buffer)}',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),
              Text(
                'Số tiền phát sinh (đ)',
                style: AppTextStyles.bodyMedium(color: AppColors.textSecondary).copyWith(
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),

              // Large formatted currency display
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'đ ',
                    style: AppTextStyles.currencyBig(color: AppColors.textMuted).copyWith(
                      fontSize: 26,
                    ),
                  ),
                  Text(
                    CurrencyFormatter.formatVND(currentAmount, showSymbol: false),
                    style: AppTextStyles.currencyBig(color: context.brandText).copyWith(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Category Selector Chips (+ nút thêm mục riêng)
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: allCategories.length + 1,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    if (index == allCategories.length) {
                      return ActionChip(
                        avatar: Icon(Icons.add_rounded,
                            size: 16, color: context.brandText),
                        label: Text(
                          'Thêm mục',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: context.brandText,
                          ),
                        ),
                        backgroundColor: context.softPrimaryBg,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        onPressed: () async {
                          final created =
                              await showManageCategoriesSheet(context);
                          if (created != null && mounted) {
                            setState(() => _selectedCategory = created);
                          }
                        },
                      );
                    }
                    final cat = allCategories[index];
                    final isSelected = cat.id == _selectedCategory.id;

                    return ChoiceChip(
                      selected: isSelected,
                      onSelected: (_) {
                        setState(() => _selectedCategory = cat);
                      },
                      avatar: Icon(cat.icon, size: 14, color: isSelected ? Colors.white : cat.color),
                      label: Text(
                        cat.name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          color: isSelected ? Colors.white : context.textPrimary,
                        ),
                      ),
                      selectedColor: AppColors.primaryDark,
                      backgroundColor: context.inputBg,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      showCheckmark: false,
                    );
                  },
                ),
              ),

              const SizedBox(height: 14),

              // Text input field: "Lý do phát sinh"
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                decoration: BoxDecoration(
                  color: context.inputBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: TextField(
                  controller: _reasonController,
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintText: 'e.g., Sửa xe, Cà phê, Mua siêu thị...',
                    labelText: 'Lý do phát sinh',
                    labelStyle: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Custom Numeric Keypad
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 3,
                childAspectRatio: 1.8,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                children: [
                  '1', '2', '3',
                  '4', '5', '6',
                  '7', '8', '9',
                  '000', '0', 'back',
                ].map((key) {
                  if (key == 'back') {
                    return _buildKeypadButton(
                      child: Icon(Icons.backspace_outlined, size: 20, color: context.textPrimary),
                      onTap: () => _onKeyPress('back'),
                    );
                  }
                  return _buildKeypadButton(
                    child: Text(
                      key,
                      style: AppTextStyles.headingSmall(color: context.textPrimary).copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onTap: () => _onKeyPress(key),
                  );
                }).toList(),
              ),

              const SizedBox(height: 16),

              // Submit Button
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_circle_rounded, size: 20, color: Colors.white),
                          const SizedBox(width: 8),
                          Text(
                            _isEdit ? 'Cập nhật khoản chi' : 'Lưu khoản chi',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildKeypadButton({required Widget child, required VoidCallback onTap}) {
    return Material(
      color: context.inputBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Center(child: child),
      ),
    );
  }
}
