import 'package:flutter_test/flutter_test.dart';
import 'package:flux/app/core/services/notification_service.dart';
import 'package:flux/app/routes/app_pages.dart';

void main() {
  test('each push type opens its screen with the right id', () {
    final sub = routeForNotification({'type': 'subscription_reminder', 'subscription_id': 's1'});
    expect(sub.route, Routes.SUBSCRIPTION_DETAIL);
    expect(sub.arguments, 's1');

    final budget = routeForNotification({'type': 'budget_exceeded', 'category_id': 'c1'});
    expect(budget.route, Routes.ANALYTICS_CATEGORY_DETAIL);
    expect((budget.arguments as Map)['categoryId'], 'c1');

    expect(routeForNotification({'type': 'low_balance'}).route, Routes.WALLETS);
    expect(routeForNotification({'type': 'expense_saved', 'expense_id': 'e1'}).arguments, 'e1');
    expect(routeForNotification({'type': 'sms_failed', 'contact_id': 'k1'}).route, Routes.CONTACT_LEDGER);
    expect(routeForNotification({'type': 'daily_summary'}).route, Routes.TRANSACTIONS);
    expect(routeForNotification({'type': 'security_pin_changed'}).route, Routes.SETTINGS);
  });

  test('a missing id or unknown type falls back to a list', () {
    expect(routeForNotification({'type': 'subscription_reminder'}).route, Routes.SUBSCRIPTIONS);
    expect(routeForNotification({'type': 'loan_due'}).route, Routes.BORROW_LEND);
    expect(routeForNotification({'type': 'something_new'}).route, Routes.NOTIFICATIONS);
    expect(routeForNotification({}).route, Routes.NOTIFICATIONS);
  });
}
