import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/network/subscription_api_service.dart';
import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/sync_service.dart';
import 'package:flux/repository/subscriptions_repository.dart';
import '../../budget/bindings/budget_binding.dart';
import '../../budget/controllers/budget_controller.dart';
import '../controllers/subscriptions_controller.dart';
import '../controllers/add_subscription_controller.dart';
import '../controllers/edit_subscription_controller.dart';

class SubscriptionsBinding extends Bindings {
  @override
  void dependencies() {
    BudgetBinding().dependencies();

    if (!Get.isRegistered<SubscriptionApiService>()) {
      Get.lazyPut<SubscriptionApiService>(
        () => SubscriptionApiService(Get.find<Dio>()),
        fenix: true,
      );
    }

    if (!Get.isRegistered<SubscriptionsRepository>()) {
      Get.lazyPut<SubscriptionsRepository>(
        () => SubscriptionsRepository(
          apiService: Get.find<SubscriptionApiService>(),
          connectivity: Get.find<ConnectivityService>(),
          syncService: Get.find<SyncService>(),
        ),
        fenix: true,
      );
    }

    if (!Get.isRegistered<SubscriptionsController>()) {
      Get.lazyPut<SubscriptionsController>(
        () => SubscriptionsController(
          repository: Get.find<SubscriptionsRepository>(),
        ),
        fenix: true,
      );
    }

    Get.lazyPut<AddSubscriptionController>(
      () => AddSubscriptionController(
        subscriptionsController: Get.find<SubscriptionsController>(),
        budgetController: Get.find<BudgetController>(),
      ),
    );

    Get.lazyPut<EditSubscriptionController>(
      () => EditSubscriptionController(
        subscriptionController: Get.find<SubscriptionsController>(),
        categoryController: Get.find<BudgetController>(),
      ),
    );
  }
}
