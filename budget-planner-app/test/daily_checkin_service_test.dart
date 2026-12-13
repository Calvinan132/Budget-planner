import 'package:budget_planner_app/core/network/dio_client.dart';
import 'package:budget_planner_app/core/services/offline_cache_service.dart';
import 'package:budget_planner_app/features/daily_checkin/services/daily_checkin_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Offline check-ins keep the actual amount, date and order when retried',
      () async {
    SharedPreferences.setMockInitialValues({});
    final client = DioClient(logTraffic: false);
    final service = DailyCheckInService(client);
    final date = DateTime(2026, 12, 12);
    final sent = <RequestOptions>[];
    var online = false;

    client.dio.interceptors
      ..clear()
      ..add(InterceptorsWrapper(onRequest: (request, handler) {
        if (online) {
          sent.add(request);
          handler.resolve(Response(requestOptions: request, statusCode: 200));
        } else {
          handler.reject(DioException.connectionError(
            requestOptions: request,
            reason: 'Offline',
          ));
        }
      }));

    expect(
      await service.checkInExpense(
        date,
        'breakfast',
        'completed',
        actualAmount: 22000,
      ),
      CheckInSaveResult.queued,
    );
    expect(
      await service.checkInExpense(date, 'breakfast', 'pending'),
      CheckInSaveResult.queued,
    );

    online = true;
    await service.syncPendingActions();

    expect(sent.map((request) => request.queryParameters['date']),
        everyElement('2026-12-12'));
    expect(sent.map((request) => request.data).toList(), [
      {'itemId': 'breakfast', 'status': 'completed', 'actualAmount': 22000},
      {'itemId': 'breakfast', 'status': 'pending'},
    ]);
    expect(await OfflineCacheService().getPendingActions(), isEmpty);
    client.dio.close();
  });
}
