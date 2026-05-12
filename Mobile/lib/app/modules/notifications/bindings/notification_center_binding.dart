import 'package:flux/app/core/services/notification_service.dart';
import 'package:get/get.dart';

import '../controllers/notification_center_controller.dart';

class NotificationCenterBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<NotificationCenterController>(
      () => NotificationCenterController(
        notificationService: Get.find<NotificationService>(),
      ),
    );
  }
}
