import '../constants/expense_categories.dart';

class ParsedExpenseResult {
  final double? amount;
  final String? name;
  final ExpenseCategory category;
  final String rawText;
  final double confidence;

  const ParsedExpenseResult({
    this.amount,
    this.name,
    required this.category,
    required this.rawText,
    this.confidence = 0.0,
  });

  bool get hasValidData => amount != null && amount! > 0;
}

class SmartExpenseParserService {
  /// Phân tích văn bản hóa đơn, tin nhắn ngân hàng (SMS) hoặc cú pháp nhập nhanh tiếng Việt
  static ParsedExpenseResult parse(String input) {
    final rawText = input.trim();
    if (rawText.isEmpty) {
      return const ParsedExpenseResult(
        category: ExpenseCategory.other,
        rawText: '',
      );
    }

    // 1. Thử nhận diện dạng tin nhắn SMS biến động số dư ngân hàng hoặc ví điện tử (MoMo, ZaloPay...)
    final smsResult = _parseBankSms(rawText);
    if (smsResult != null) {
      return smsResult;
    }

    // 2. Thử nhận diện dạng cú pháp gõ nhanh tự nhiên tiếng Việt (VD: "ăn trưa 45k", "đổ xăng 70.000")
    final quickResult = _parseQuickText(rawText);
    if (quickResult != null) {
      return quickResult;
    }

    // 3. Fallback: Quét tổng quát số tiền và lý do
    return _parseGeneric(rawText);
  }

  /// Bóc tách SMS ngân hàng
  static ParsedExpenseResult? _parseBankSms(String text) {
    // Tìm số tiền trừ: tránh khớp nhầm ngày tháng (2026-12-08) bằng (?<!\d) trước dấu '-'
    final amountRegex = RegExp(
      r'(?:(?<![0-9])-\s*|GD:\s*-\s*|chi:\s*|thanh to[aá]n\s+)([0-9]{1,3}(?:[.,][0-9]{3})+|[0-9]{4,})\s*(?:VND|vnd|VNĐ|vnđ|đ|d)?',
      caseSensitive: false,
    );
    final match = amountRegex.firstMatch(text);
    if (match == null) return null;

    final rawAmountStr = match.group(1)!;
    final amount = _parseFormattedNumber(rawAmountStr);
    if (amount <= 0) return null;

    // Tìm lý do / Tên merchant: ND: ... hoặc tai: ... hoặc cho: ...
    String reason = 'Chi tiêu';
    final reasonPatterns = [
      RegExp(r'(?:ND|N[oộ]i dung|L[yý] do):\s*([^.\n\r]+)', caseSensitive: false),
      RegExp(r'\b(?:t[aạ]i|cho|ở)\s+([A-Za-zÀ-ỹ0-9\s/_\-]{3,35})', caseSensitive: false),
    ];

    for (final p in reasonPatterns) {
      final rm = p.firstMatch(text);
      if (rm != null && rm.group(1) != null) {
        final found = rm.group(1)!.trim();
        if (found.length >= 2 && !found.startsWith('-')) {
          reason = found;
          break;
        }
      }
    }

    final category = ExpenseCategory.detect(reason);

    return ParsedExpenseResult(
      amount: amount,
      name: reason,
      category: category,
      rawText: text,
      confidence: 0.9,
    );
  }

  /// Bóc tách cú pháp nhập nhanh (VD: "ăn sáng 35k", "đổ xăng 50.000đ", "tiền nhà 3.5tr")
  static ParsedExpenseResult? _parseQuickText(String text) {
    // Pattern 1: [Tên] [Số tiền] (VD: "Cà phê 35k", "Mua sách 120.000", "Tiền nhà 3.5tr")
    final nameAmountPattern = RegExp(
      r'^(.+?)\s+([0-9]{1,3}(?:[.,][0-9]{3})+|[0-9]+(?:[.,][0-9]{1,2})?)\s*(k|tr|tri[eệ]u|d|đ|vnd)?$',
      caseSensitive: false,
    );

    // Pattern 2: [Số tiền] [Tên] (VD: "35k Cà phê", "3.5tr tiền nhà", "50000 đổ xăng")
    final amountNamePattern = RegExp(
      r'^([0-9]{1,3}(?:[.,][0-9]{3})+|[0-9]+(?:[.,][0-9]{1,2})?)\s*(k|tr|tri[eệ]u|d|đ|vnd)?\s+(.+)$',
      caseSensitive: false,
    );

    var m = nameAmountPattern.firstMatch(text);
    if (m != null) {
      final name = m.group(1)!.trim();
      final numStr = m.group(2)!;
      final unit = m.group(3)?.toLowerCase();
      final amount = _calculateWithUnit(numStr, unit);

      if (amount > 0 && name.isNotEmpty) {
        return ParsedExpenseResult(
          amount: amount,
          name: _cleanName(name),
          category: ExpenseCategory.detect(name),
          rawText: text,
          confidence: 0.85,
        );
      }
    }

    m = amountNamePattern.firstMatch(text);
    if (m != null) {
      final numStr = m.group(1)!;
      final unit = m.group(2)?.toLowerCase();
      final name = m.group(3)!.trim();
      final amount = _calculateWithUnit(numStr, unit);

      if (amount > 0 && name.isNotEmpty) {
        return ParsedExpenseResult(
          amount: amount,
          name: _cleanName(name),
          category: ExpenseCategory.detect(name),
          rawText: text,
          confidence: 0.85,
        );
      }
    }

    return null;
  }

  /// Fallback: Tìm số tiền lớn nhất hoặc từ khóa tổng tiền
  static ParsedExpenseResult _parseGeneric(String text) {
    final totalKeywords = ['TỔNG', 'TOTAL', 'THANH TOÁN', 'CỘNG', 'TỔNG CỘNG'];
    final lines = text.split('\n');

    double? foundAmount;
    String foundReason = 'Phát sinh';

    for (final line in lines) {
      final upper = line.toUpperCase();
      for (final kw in totalKeywords) {
        if (upper.contains(kw)) {
          final m = RegExp(r'([0-9]{1,3}(?:[.,][0-9]{3})*|[0-9]+)').firstMatch(line);
          if (m != null) {
            final val = _parseFormattedNumber(m.group(1)!);
            if (val > 0) {
              foundAmount = val;
              break;
            }
          }
        }
      }
      if (foundAmount != null) break;
    }

    // Nếu không thấy theo từ khóa, lấy số đầu tiên
    if (foundAmount == null) {
      final numMatch = RegExp(r'([0-9]{1,3}(?:[.,][0-9]{3})*|[0-9]+)').firstMatch(text);
      if (numMatch != null) {
        foundAmount = _parseFormattedNumber(numMatch.group(1)!);
      }
    }

    // Lấy dòng chữ đầu tiên làm lý do
    for (final line in lines) {
      final cleaned = line.trim();
      if (cleaned.length > 2 && !RegExp(r'^[0-9.,\s]+$').hasMatch(cleaned)) {
        foundReason = cleaned;
        break;
      }
    }

    return ParsedExpenseResult(
      amount: foundAmount,
      name: foundReason,
      category: ExpenseCategory.detect(foundReason),
      rawText: text,
      confidence: 0.6,
    );
  }

  static double _calculateWithUnit(String numStr, String? unit) {
    final isScaleUnit = unit == 'k' || unit == 'tr' || unit == 'trieu' || unit == 'triệu';
    double base;
    if (isScaleUnit && RegExp(r'^[0-9]+[.,][0-9]{1,2}$').hasMatch(numStr)) {
      base = double.tryParse(numStr.replaceAll(',', '.')) ?? 0.0;
    } else {
      base = _parseFormattedNumber(numStr);
    }

    if (unit == 'k') {
      base *= 1000;
    } else if (unit == 'tr' || unit == 'trieu' || unit == 'triệu') {
      base *= 1000000;
    }
    return base;
  }

  static double _parseFormattedNumber(String str) {
    final clean = str.replaceAll('.', '').replaceAll(',', '');
    return double.tryParse(clean) ?? 0.0;
  }

  static String _cleanName(String raw) {
    // Viết hoa chữ cái đầu
    if (raw.isEmpty) return raw;
    return raw[0].toUpperCase() + raw.substring(1);
  }
}

