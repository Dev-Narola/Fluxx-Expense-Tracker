import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../../auth/controllers/auth_controller.dart';

class EditProfileController extends GetxController {
  final AuthController authController;

  EditProfileController({required this.authController});

  final nameController = TextEditingController();
  final phoneController = TextEditingController();
  final ImagePicker picker = ImagePicker();

  @override
  void onInit() {
    super.onInit();
    nameController.text = authController.userName.value;
    phoneController.text = authController.userPhone.value;
  }

  @override
  void onClose() {
    nameController.dispose();
    phoneController.dispose();
    super.onClose();
  }

  Future<void> pickImage(ImageSource source) async {
    try {
      final XFile? image = await picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (image != null) {
        await authController.uploadAvatar(image.path);
      }
    } catch (e) {
      Get.snackbar('Error', 'Failed to pick image: $e');
    }
  }

  Future<void> updateProfile() async {
    final name = nameController.text.trim();
    final phone = phoneController.text.trim();

    if (name.isEmpty) {
      Get.snackbar('Error', 'Name cannot be empty');
      return;
    }

    await authController.updateProfile(
      name: name,
      phone: phone,
    );
  }
}
