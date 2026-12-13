import 'package:budget_planner_app/core/network/dio_client.dart';
import 'package:budget_planner_app/core/services/offline_cache_service.dart';
import 'package:budget_planner_app/features/auth/controllers/auth_controller.dart';
import 'package:budget_planner_app/features/auth/screens/auth_gate_screen.dart';
import 'package:budget_planner_app/features/auth/services/auth_service.dart';
import 'package:budget_planner_app/features/budget_setup/controllers/budget_plan_controller.dart';
import 'package:budget_planner_app/features/budget_setup/services/budget_plan_service.dart';
import 'package:budget_planner_app/models/budget_plan_model.dart';
import 'package:budget_planner_app/models/user_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SessionService extends AuthService {
  _SessionService(super.dioClient);

  UserModel? session = UserModel(
    uid: 'account',
    email: 'user@example.com',
    displayName: 'User',
  );
  bool needsVerification = false;
  int verificationEmails = 0;
  String? confirmedUsername;

  @override
  Future<UserModel?> checkAutoLogin() async => session;

  @override
  bool get requiresEmailVerification => needsVerification;

  @override
  Future<bool> sendVerificationEmail() async {
    verificationEmails++;
    return false;
  }

  @override
  Future<void> verifyEmailOtp(String username, String code) async {
    if (code != '123456') throw Exception('Mã không đúng.');
    confirmedUsername = username;
  }

  @override
  Future<bool> refreshEmailVerification() async {
    needsVerification = false;
    return true;
  }

  @override
  Future<UserModel> syncUserWithBackend(UserModel user) async => user;
}

void main() {
  late DioClient client;
  late _SessionService auth;
  int? planStatus;
  late int planRequests;
  late String planId;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final month = DateTime.now().toUtc().add(const Duration(hours: 7));
    planId = 'account_${month.year}_${month.month.toString().padLeft(2, '0')}';
    planRequests = 0;
    planStatus = null;
    client = DioClient();
    auth = _SessionService(client);
    client.dio.interceptors
      ..clear()
      ..add(InterceptorsWrapper(onRequest: (request, handler) {
        planRequests++;
        final status = planStatus;
        if (status == null) {
          handler.reject(DioException.connectionError(
            requestOptions: request,
            reason: 'Offline',
          ));
        } else if (status == 200) {
          handler.resolve(Response<dynamic>(
            requestOptions: request,
            statusCode: status,
            data: {
              'success': true,
              'data': {'id': planId}
            },
          ));
        } else {
          handler.reject(DioException.badResponse(
            requestOptions: request,
            statusCode: status,
            response: Response<dynamic>(
              requestOptions: request,
              statusCode: status,
              data: status == 404
                  ? {'message': 'No active plan found for the specified month'}
                  : null,
            ),
          ));
        }
      }));
  });

  Future<void> openGate(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authServiceProvider.overrideWithValue(auth),
        budgetPlanServiceProvider.overrideWithValue(BudgetPlanService(client)),
      ],
      child: MaterialApp(
        home: const AuthGateScreen(),
        routes: {
          '/welcome': (_) => const Scaffold(body: Text('Welcome')),
          '/setup': (_) => const Scaffold(body: Text('Setup')),
          '/home': (_) => const Scaffold(body: Text('Home')),
        },
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> cachePlan(String id) {
    return OfflineCacheService().cacheCurrentPlan(BudgetPlanModel(
      id: id,
      dailyRoutines: [],
      weeklyRoutines: [],
      monthlyFixed: [],
    ));
  }

  testWidgets('loss of connection offers retry before any plan setup',
      (tester) async {
    await cachePlan(planId.replaceFirst('account_', 'another_account_'));
    await openGate(tester);
    expect(find.text('Thử lại'), findsOneWidget);
    expect(find.text('Setup'), findsNothing);
    expect(find.text('Home'), findsNothing);

    planStatus = 404;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Setup'), findsOneWidget);
    expect(planRequests, 2);
  });

  testWidgets('offline cache opens only the current account plan',
      (tester) async {
    await cachePlan(planId);
    await openGate(tester);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets(
      'unauthorized response requires signing in even with a cached plan',
      (tester) async {
    await cachePlan(planId);
    planStatus = 401;
    await openGate(tester);
    expect(find.text('Đăng nhập lại'), findsOneWidget);
    expect(find.text('Home'), findsNothing);
    expect(find.text('Setup'), findsNothing);
  });

  testWidgets(
      'missing Firebase session routes to welcome before checking plans',
      (tester) async {
    auth.session = null;
    await cachePlan(planId);
    await openGate(tester);
    expect(find.text('Welcome'), findsOneWidget);
    expect(planRequests, 0);
  });

  testWidgets('email verification pauses plan lookup and can be retried',
      (tester) async {
    auth.needsVerification = true;
    planStatus = 200;
    await openGate(tester);
    expect(planRequests, 0);

    await tester.tap(find.text('Gửi mã OTP'));
    await tester.pumpAndSettle();
    expect(auth.verificationEmails, 1);
    expect(planRequests, 0);

    await tester.enterText(find.byType(TextField).at(0), 'budget_user');
    await tester.enterText(find.byType(TextField).at(1), '000000');
    await tester.ensureVisible(find.text('Xác nhận mã OTP'));
    await tester.tap(find.text('Xác nhận mã OTP'));
    await tester.pumpAndSettle();
    expect(find.text('Mã không đúng.'), findsOneWidget);
    expect(planRequests, 0);

    await tester.enterText(find.byType(TextField).at(1), '123456');
    await tester.ensureVisible(find.text('Xác nhận mã OTP'));
    await tester.tap(find.text('Xác nhận mã OTP'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(auth.confirmedUsername, 'budget_user');
    expect(planRequests, 1);
  });
}
