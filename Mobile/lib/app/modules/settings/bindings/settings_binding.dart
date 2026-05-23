import 'package:get/get.dart';

import '../../../core/services/security_service.dart';
import '../../../core/services/settings_service.dart';
import '../../auth/controllers/auth_controller.dart';
import '../controllers/settings_controller.dart';
import '../controllers/edit_profile_controller.dart';

class SettingsBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<SettingsController>()) {
      Get.lazyPut<SettingsController>(
        () => SettingsController(
          authController: Get.find<AuthController>(),
          securityService: Get.find<SecurityService>(),
          settingsService: Get.find<SettingsService>(),
        ),
      );
    }
    Get.lazyPut<EditProfileController>(
      () => EditProfileController(
        authController: Get.find<AuthController>(),
      ),
    );
  }
}
