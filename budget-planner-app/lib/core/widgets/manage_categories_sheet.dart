import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';
import '../constants/expense_categories.dart';
import '../services/custom_categories_controller.dart';
import '../theme/app_theme.dart';

/// Mở bottom sheet chọn 1 mục chi tiêu (gồm cả mục mặc định + mục tự tạo + nút thêm mới).
Future<ExpenseCategory?> showCategoryPickerSheet(
  BuildContext context, {
  String? selectedId,
}) {
  return showModalBottomSheet<ExpenseCategory>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CategoryPickerSheet(selectedId: selectedId),
  );
}

/// Mở bottom sheet tạo / quản lý mục chi tiêu riêng.
Future<ExpenseCategory?> showManageCategoriesSheet(BuildContext context) {
  return showModalBottomSheet<ExpenseCategory>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const ManageCategoriesSheet(),
  );
}

class _CategoryPickerSheet extends ConsumerWidget {
  final String? selectedId;

  const _CategoryPickerSheet({this.selectedId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customCats = ref.watch(customCategoriesProvider);
    final allCats = [...ExpenseCategory.defaults, ...customCats];

    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.borderCol,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Chọn mục chi tiêu',
                    style: AppTextStyles.headingSmall(color: context.textPrimary)
                        .copyWith(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final created = await showManageCategoriesSheet(context);
                      if (created != null && context.mounted) {
                        Navigator.pop(context, created);
                      }
                    },
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                    label: const Text('Tạo mục mới'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: allCats.map((cat) {
                  final isSelected = cat.id == selectedId;
                  return ChoiceChip(
                    selected: isSelected,
                    showCheckmark: false,
                    avatar: Icon(
                      cat.icon,
                      size: 16,
                      color: isSelected ? Colors.white : cat.color,
                    ),
                    label: Text(
                      cat.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: isSelected ? Colors.white : context.textPrimary,
                      ),
                    ),
                    selectedColor: cat.color,
                    backgroundColor: context.inputBg,
                    onSelected: (_) => Navigator.pop(context, cat),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ManageCategoriesSheet extends ConsumerStatefulWidget {
  const ManageCategoriesSheet({super.key});

  @override
  ConsumerState<ManageCategoriesSheet> createState() =>
      _ManageCategoriesSheetState();
}

class _ManageCategoriesSheetState extends ConsumerState<ManageCategoriesSheet> {
  final _nameController = TextEditingController();
  String _selectedIconKey = 'pets';
  Color _selectedColor = ExpenseCategory.colorChoices.first;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _createCategory() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Nhập tên mục chi tiêu.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final created = await ref
        .read(customCategoriesProvider.notifier)
        .addCategory(
          name: name,
          iconKey: _selectedIconKey,
          colorValue: _selectedColor.toARGB32(),
        );
    if (!mounted) return;
    Navigator.pop(context, created);
  }

  @override
  Widget build(BuildContext context) {
    final customCats = ref.watch(customCategoriesProvider);

    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.borderCol,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Mục chi tiêu của riêng bạn',
                    style: AppTextStyles.headingSmall(color: context.textPrimary)
                        .copyWith(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameController,
                enabled: !_saving,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: InputDecoration(
                  labelText: 'Tên mục mới (VD: Thú cưng, Đầu tư...)',
                  errorText: _error,
                  filled: true,
                  fillColor: context.inputBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Chọn biểu tượng',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: context.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ExpenseCategory.iconChoices.entries.map((entry) {
                  final selected = entry.key == _selectedIconKey;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _selectedIconKey = entry.key),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: selected
                            ? _selectedColor
                            : context.inputBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        entry.value,
                        size: 20,
                        color: selected ? Colors.white : context.textPrimary,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text(
                'Chọn màu sắc',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: context.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: ExpenseCategory.colorChoices.map((color) {
                  final selected =
                      color.toARGB32() == _selectedColor.toARGB32();
                  return GestureDetector(
                    onTap: () => setState(() => _selectedColor = color),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: selected
                            ? Border.all(
                                color: context.textPrimary,
                                width: 2.5,
                              )
                            : null,
                      ),
                      child: selected
                          ? const Icon(Icons.check_rounded,
                              color: Colors.white, size: 16)
                          : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _saving ? null : _createCategory,
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: Text(_saving ? 'Đang lưu…' : 'Thêm mục chi tiêu'),
                ),
              ),
              if (customCats.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  'Mục đã tạo (${customCats.length})',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                ...customCats.map(
                  (cat) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: cat.backgroundColor,
                      child: Icon(cat.icon, size: 16, color: cat.color),
                    ),
                    title: Text(
                      cat.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: context.textPrimary,
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: AppColors.warningRed, size: 20),
                      onPressed: () => ref
                          .read(customCategoriesProvider.notifier)
                          .deleteCategory(cat.id),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
