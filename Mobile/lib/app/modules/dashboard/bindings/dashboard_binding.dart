import 'package:get/get.dart';

import '../../analytics/bindings/analytics_binding.dart';
import '../../borrow_lend/bindings/borrow_lend_binding.dart';
import '../../settings/bindings/settings_binding.dart';
import '../../subscriptions/bindings/subscriptions_binding.dart';
import '../../wallets/bindings/wallets_binding.dart';
import '../controllers/dashboard_controller.dart';

class DashboardBinding extends Bindings {
  @override
  void dependencies() {
    WalletsBinding().dependencies();
    SubscriptionsBinding().dependencies();
    AnalyticsBinding().dependencies();
    BorrowLendBinding().dependencies();
    SettingsBinding().dependencies();

    if (!Get.isRegistered<DashboardController>()) {
      Get.lazyPut<DashboardController>(() => DashboardController(), fenix: true);
    }
  }
}
