import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../../data/services/borrow_lend_api_service.dart';
import '../../../data/providers/borrow_lend_provider.dart';
import '../../../data/repositories/borrow_lend_repository.dart';
import '../controllers/borrow_lend_controller.dart';
import '../controllers/add_contact_controller.dart';
import '../controllers/add_entry_controller.dart';

import '../../../core/services/connectivity_service.dart';
import '../../../core/services/sync_service.dart';

class BorrowLendBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<BorrowLendProvider>()) {
      Get.lazyPut<BorrowLendProvider>(
        () => BorrowLendProvider(Get.find<Dio>()),
        fenix: true,
      );
      Get.lazyPut<BorrowLendApiService>(
        () => Get.find<BorrowLendProvider>(),
        fenix: true,
      );
    }

    if (!Get.isRegistered<BorrowLendRepository>()) {
      Get.lazyPut<BorrowLendRepository>(
        () => BorrowLendRepository(
          provider: Get.find<BorrowLendProvider>(),
          connectivity: Get.find<ConnectivityService>(),
          syncService: Get.find<SyncService>(),
        ),
        fenix: true,
      );
    }

    if (!Get.isRegistered<BorrowLendController>()) {
      Get.lazyPut<BorrowLendController>(
        () => BorrowLendController(
          repository: Get.find<BorrowLendRepository>(),
        ),
        fenix: true,
      );
    }

    Get.lazyPut<AddContactController>(
      () => AddContactController(
        borrowLendController: Get.find<BorrowLendController>(),
      ),
    );

    Get.lazyPut<AddEntryController>(
      () => AddEntryController(
        borrowLendController: Get.find<BorrowLendController>(),
      ),
    );
  }
}
