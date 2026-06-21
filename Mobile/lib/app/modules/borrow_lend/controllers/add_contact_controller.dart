import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../controllers/borrow_lend_controller.dart';
import 'package:flux/app/core/utils/id_utils.dart';
import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/app/core/utils/nav.dart';

class AddContactController extends GetxController {
  final BorrowLendController borrowLendController;

  AddContactController({required this.borrowLendController});

  final nameController = TextEditingController();
  final phoneController = TextEditingController();
  final localPhotoPath = RxnString();

  @override
  void onClose() {
    nameController.dispose();
    phoneController.dispose();
    super.onClose();
  }

  Future<void> pickImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 60,
    );
    if (image != null) {
      localPhotoPath.value = image.path;
    }
  }

  Future<void> save() async {
    final trimmedName = nameController.text.trim();
    final trimmedPhone = phoneController.text.trim();

    if (trimmedName.isEmpty || trimmedPhone.isEmpty) {
      Get.snackbar(
        'Missing details',
        'Please enter both name and phone number.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final created = await borrowLendController.addContact(
      name: trimmedName,
      phone: trimmedPhone,
      photoPath: localPhotoPath.value,
    );

    if (created == null) return;

    Nav.offNamed(
      Routes.CONTACT_LEDGER,
      arguments: IdUtils.safeId(created),
    );
  }
}
