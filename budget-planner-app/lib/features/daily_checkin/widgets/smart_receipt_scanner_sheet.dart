import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/expense_categories.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/services/smart_expense_parser_service.dart';
import '../../../core/utils/currency_formatter.dart';

class SmartReceiptScannerSheet extends StatefulWidget {
  final Function(double amount, String reason, ExpenseCategory category) onApply;

  const SmartReceiptScannerSheet({
    super.key,
    required this.onApply,
  });

  @override
  State<SmartReceiptScannerSheet> createState() => _SmartReceiptScannerSheetState();
}

class _SmartReceiptScannerSheetState extends State<SmartReceiptScannerSheet> {
  final _textController = TextEditingController();
  final _imagePicker = ImagePicker();
  TextRecognizer? _textRecognizer;
  ParsedExpenseResult? _parsedResult;
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
    _checkClipboard();
  }

  @override
  void dispose() {
    _textController.dispose();
    _textRecognizer?.close();
    super.dispose();
  }

  Future<void> _scanReceiptFrom(ImageSource source) async {
    if (_isScanning) return;
    setState(() => _isScanning = true);
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      _textRecognizer ??= TextRecognizer(script: TextRecognitionScript.latin);
      final recognized = await _textRecognizer!.processImage(
        InputImage.fromFilePath(picked.path),
      );
      if (!mounted) return;
      final extracted = recognized.text.trim();
      if (extracted.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không nhận diện được chữ trên ảnh. Hãy thử chụp rõ hơn.'),
          ),
        );
        return;
      }
      _textController.text = extracted;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể quét ảnh hóa đơn trên thiết bị này.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _checkClipboard() async {
    try {
      final clipData = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      final text = clipData?.text?.trim() ?? '';
      if (text.isNotEmpty && (text.contains('VND') || text.contains('GD:') || text.contains('k') || text.contains('đ'))) {
        _textController.text = text;
      }
    } catch (_) {}
  }

  void _onTextChanged() {
    final text = _textController.text;
    if (text.trim().isEmpty) {
      setState(() => _parsedResult = null);
    } else {
      final res = SmartExpenseParserService.parse(text);
      setState(() => _parsedResult = res);
    }
  }

  void _applyQuickSample(String sample) {
    _textController.text = sample;
  }

  void _confirmAndApply() {
    if (_parsedResult == null || !_parsedResult!.hasValidData) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập hoặc dán nội dung chứa số tiền hợp lệ.')),
      );
      return;
    }

    final amount = _parsedResult!.amount ?? 0.0;
    final reason = (_parsedResult!.name != null && _parsedResult!.name!.isNotEmpty)
        ? _parsedResult!.name!
        : 'Phát sinh';
    final category = _parsedResult!.category;

    widget.onApply(amount, reason, category);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final res = _parsedResult;

    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderLight,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Title Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.document_scanner_rounded, size: 20, color: AppColors.primaryDark),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Quét hóa đơn / Nhập nhanh SMS',
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.headingMedium(color: context.textPrimary).copyWith(
                              fontSize: 17,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Nút quét OCR từ Camera hoặc Thư viện ảnh
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isScanning
                          ? null
                          : () => _scanReceiptFrom(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_rounded, size: 18),
                      label: const Text('Chụp hóa đơn'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.brandText,
                        side: BorderSide(color: context.borderCol),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isScanning
                          ? null
                          : () => _scanReceiptFrom(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_rounded, size: 18),
                      label: const Text('Chọn ảnh'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.brandText,
                        side: BorderSide(color: context.borderCol),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_isScanning) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(color: AppColors.primary),
              ],
              const SizedBox(height: 12),

              Text(
                'Chụp hóa đơn, dán tin nhắn SMS ngân hàng (VCB, TCB, MB, MoMo...) hoặc gõ tự nhiên (VD: "ăn trưa 45k"):',
                style: AppTextStyles.bodyMedium(color: AppColors.textSecondary).copyWith(
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 12),

              // Input Box
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: TextField(
                  controller: _textController,
                  maxLines: 3,
                  autofocus: true,
                  style: TextStyle(fontSize: 14, color: context.textPrimary),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Dán nội dung tin nhắn hoặc hóa đơn tại đây...',
                    hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                    suffixIcon: _textController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () => _textController.clear(),
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Quick Sample Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildSampleChip('Ăn trưa 45k'),
                    _buildSampleChip('Đổ xăng 60k'),
                    _buildSampleChip('Cà phê Highlands 39k'),
                    _buildSampleChip('Tiền điện 450k'),
                    _buildSampleChip('Siêu thị WinMart 230k'),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Live Detection Result Card
              if (res != null && res.hasValidData) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF16A34A)),
                              SizedBox(width: 6),
                              Text(
                                'Đã nhận diện thành công',
                                style: TextStyle(
                                  color: Color(0xFF15803D),
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: res.category.backgroundColor,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(res.category.icon, size: 12, color: res.category.color),
                                const SizedBox(width: 4),
                                Text(
                                  res.category.name,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: res.category.color,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                res.name ?? 'Phát sinh',
                                style: AppTextStyles.bodyLarge(color: AppColors.textPrimary).copyWith(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Lý do phát sinh',
                                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                          Text(
                            CurrencyFormatter.formatVND(res.amount ?? 0),
                            style: AppTextStyles.headingMedium(color: AppColors.primaryDark).copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Apply Button
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _confirmAndApply,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.bolt_rounded, size: 20, color: Colors.white),
                    SizedBox(width: 8),
                    Text(
                      'Áp dụng khoản chi ngay',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSampleChip(String text) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ActionChip(
        label: Text(text, style: const TextStyle(fontSize: 12, color: AppColors.textPrimary)),
        backgroundColor: const Color(0xFFF1F5F9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onPressed: () => _applyQuickSample(text),
      ),
    );
  }
}

