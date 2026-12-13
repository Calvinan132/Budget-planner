import 'package:budget_planner_app/core/services/offline_cache_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('New financial version clears money data and rejects stale writes',
      () async {
    SharedPreferences.setMockInitialValues({
      'offline_current_plan': '{}',
      'offline_daily_expenses': '[]',
      'offline_piggy_savings': 20000.0,
      OfflineCacheService.savingsGoalsKey: '[]',
      'offline_pending_actions': '[{"type":"check_in"}]',
      'app_theme_mode': 'dark',
    });
    final cache = OfflineCacheService();
    final originalGeneration = cache.financialChanges.value;

    expect(
      await cache.updateFinancialVersion(
        uid: 'account',
        expected: '0',
        received: 'new-version',
      ),
      isTrue,
    );

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_theme_mode'), 'dark');
    for (final key in [
      'offline_current_plan',
      'offline_daily_expenses',
      'offline_piggy_savings',
      OfflineCacheService.savingsGoalsKey,
      'offline_pending_actions',
    ]) {
      expect(prefs.containsKey(key), isFalse);
    }
    expect(await cache.financialVersion('account'), 'new-version');
    expect(await cache.financialVersion('someone-else'), '0');
    expect(
      await cache.addPendingAction(
        {'type': 'check_in'},
        generation: originalGeneration,
      ),
      isFalse,
    );
    expect(
      await cache.updateFinancialVersion(
        uid: 'account',
        expected: '0',
        received: 'stale-version',
      ),
      isFalse,
    );
    expect(await cache.financialVersion('account'), 'new-version');
  });
}
