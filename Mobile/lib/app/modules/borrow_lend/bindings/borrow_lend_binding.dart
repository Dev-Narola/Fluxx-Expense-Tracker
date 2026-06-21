import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/network/borrow_lend_api_service.dart';
import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/sync_service.dart';
import 'package:flux/repository/borrow_lend_repository.dart';
import '../controllers/borrow_lend_controller.dart';
import '../controllers/add_contact_controller.dart';
import '../controllers/add_entry_controller.dart';

class BorrowLendBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<BorrowLendApiService>()) {
      Get.lazyPut<BorrowLendApiService>(
        () => BorrowLendApiService(Get.find<Dio>()),
        fenix: true,
      );
    }

    if (!Get.isRegistered<BorrowLendRepository>()) {
      Get.lazyPut<BorrowLendRepository>(
        () => BorrowLendRepository(
          apiService: Get.find<BorrowLendApiService>(),
          connectivity: Get.find<ConnectivityService>(),
          syncService: Get.find<SyncService>(),
        ),
        fenix: true,
      );
    }

    if (!Get.isRegistered<BorrowLendController>()) {
      Get.lazyPut<BorrowLendController>(
        () => BorrowLendController(repository: Get.find<BorrowLendRepository>()),
        fenix: true,
      );
    }

    Get.lazyPut<AddContactController>(
      () => AddContactController(borrowLendController: Get.find<BorrowLendController>()),
    );

    Get.lazyPut<AddEntryController>(
      () => AddEntryController(borrowLendController: Get.find<BorrowLendController>()),
    );
  }
}
