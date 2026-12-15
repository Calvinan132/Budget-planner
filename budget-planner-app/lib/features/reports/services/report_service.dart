import '../../../core/constants/api_endpoints.dart';
import '../../../core/constants/expense_categories.dart';
import '../../../core/network/dio_client.dart';
import '../../../models/daily_expense_model.dart';
import '../../../models/report_model.dart';

/// Service báo cáo — gọi API thật, KHÔNG giả lập mock khi lỗi mạng.
/// Lỗi sẽ được đẩy lên controller để hiển thị trạng thái lỗi cho người dùng.
class ReportService {
  final DioClient _dioClient;

  ReportService(this._dioClient);

  Future<MonthlyReportModel> getMonthlyReport(int month, int year) async {
    final response = await _dioClient.dio.get(
      ApiEndpoints.monthlyReport,
      queryParameters: {'month': month, 'year': year},
    );
    return MonthlyReportModel.fromJson(
      Map<String, dynamic>.from(response.data['data'] as Map),
    );
  }

  /// Backend trả về { month, year, daysCount, logs: DailyLog[] } — cần bung
  /// mỗi DailyLog thành danh sách chi tiêu phẳng theo ngày.
  Future<List<DailyExpenseModel>> getHistoryTimeline(int month, int year) async {
    final response = await _dioClient.dio.get(
      ApiEndpoints.historyReport,
      queryParameters: {'month': month, 'year': year},
    );
    return _parseHistoryLogs(response.data['data']);
  }

  /// Lấy danh sách chi tiêu trong một khoảng ngày [start, end] (hỗ trợ Tuần/Tháng/Năm).
  Future<List<DailyExpenseModel>> getHistoryByDateRange(
    DateTime start,
    DateTime end,
  ) async {
    final startStr = _toIsoDate(start);
    final endStr = _toIsoDate(end);
    final sameMonth = start.year == end.year && start.month == end.month;

    if (sameMonth) {
      return getHistoryTimeline(start.month, start.year);
    }

    final response = await _dioClient.dio.get(
      ApiEndpoints.historyReport,
      queryParameters: {
        'startDate': startStr,
        'endDate': endStr,
        'month': end.month,
        'year': end.year,
      },
    );
    return _parseHistoryLogs(response.data['data']);
  }

  String _toIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  List<DailyExpenseModel> _parseHistoryLogs(dynamic data) {
    final List<dynamic> logs = data is Map && data['logs'] is List
        ? data['logs'] as List<dynamic>
        : (data is List ? data : const <dynamic>[]);

    final list = <DailyExpenseModel>[];
    for (final log in logs) {
      final logMap = Map<String, dynamic>.from(log as Map);
      final DateTime logDate = DateTime.tryParse('${logMap['date']}') ?? DateTime.now();

      for (final item in (logMap['items'] as List<dynamic>? ?? const <dynamic>[])) {
        final m = Map<String, dynamic>.from(item as Map);
        list.add(DailyExpenseModel.fromJson({
          ...m,
          'date': logDate.toIso8601String(),
        }));
      }

      for (final exp in (logMap['unexpectedExpenses'] as List<dynamic>? ?? const <dynamic>[])) {
        final m = Map<String, dynamic>.from(exp as Map);
        final reason = (m['reason'] ?? 'Phát sinh') as String;
        final rawCat = (m['category'] as String?)?.trim() ?? '';
        final resolvedCat = (rawCat.isEmpty || rawCat == 'general' || rawCat == 'unexpected')
            ? ExpenseCategory.detect(reason).id
            : rawCat;
        list.add(DailyExpenseModel(
          id: (m['id'] ?? m['_id'] ?? '').toString(),
          name: reason,
          amount: (m['amount'] as num?)?.toDouble() ?? 0.0,
          category: resolvedCat,
          status: 'completed',
          isUnexpected: true,
          date: logDate,
        ));
      }
    }

    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }
}
