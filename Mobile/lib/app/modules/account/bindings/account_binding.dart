import 'package:get/get.dart';

import '../../../core/network/notification_api_service.dart';
import '../../auth/controllers/auth_controller.dart';
import '../controllers/account_controller.dart';

class AccountBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AccountController>(
      () => AccountController(
        authController: Get.find<AuthController>(),
        notificationApi: Get.find<NotificationApiService>(),
      ),
    );
  }
}
