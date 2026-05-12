import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../../data/services/subscription_api_service.dart';
import '../../../data/providers/subscriptions_provider.dart';
import '../../../data/repositories/subscriptions_repository.dart';
import '../../budget/bindings/budget_binding.dart';
import '../controllers/subscriptions_controller.dart';
import '../controllers/add_subscription_controller.dart';
import '../controllers/edit_subscription_controller.dart';
import '../../budget/controllers/budget_controller.dart';

import '../../../core/services/connectivity_service.dart';
import '../../../core/services/sync_service.dart';

class SubscriptionsBinding extends Bindings {
  @override
  void dependencies() {
    BudgetBinding().dependencies();

    if (!Get.isRegistered<SubscriptionsProvider>()) {
      Get.lazyPut<SubscriptionsProvider>(
        () => SubscriptionsProvider(Get.find<Dio>()),
        fenix: true,
      );
      Get.lazyPut<SubscriptionApiService>(
        () => Get.find<SubscriptionsProvider>(),
        fenix: true,
      );
    }

    if (!Get.isRegistered<SubscriptionsRepository>()) {
      Get.lazyPut<SubscriptionsRepository>(
        () => SubscriptionsRepository(
          provider: Get.find<SubscriptionsProvider>(),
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
        categoryController: Get.find<CategoryController>(),
      ),
    );
  }
}
