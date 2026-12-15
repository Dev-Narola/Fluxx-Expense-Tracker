import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/routes/app_pages.dart';
import '../controllers/auth_controller.dart';

class AddMobileNumberController extends GetxController {
  final AuthController authController = Get.find<AuthController>();
  final phoneController = TextEditingController();
  final isLoading = false.obs;

  @override
  void onClose() {
    phoneController.dispose();
    super.onClose();
  }

  Future<void> submit() async {
    final phone = phoneController.text.trim();
    if (phone.isEmpty) {
      Get.snackbar('Error', 'Please enter your mobile number');
      return;
    }
    isLoading.value = true;
    try {
      await authController.updateProfile(phone: phone);
      Get.offAllNamed(Routes.PIN_SETUP);
    } finally {
      isLoading.value = false;
    }
  }
}

class AddMobileNumberScreen extends StatelessWidget {
  const AddMobileNumberScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(AddMobileNumberController());
    return Scaffold(
      backgroundColor: const Color(0xFF131313),
      appBar: const FullScreenAppBar(title: 'Complete Profile'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              Text(
                "Add your mobile number",
                style: GoogleFonts.manrope(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFFFEFFEC),
                  letterSpacing: -0.5,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Please provide your mobile number to complete your profile.",
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFFC5C9AE),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 48),
              _buildTextField(
                controller: controller.phoneController,
                label: "Mobile Number",
                hint: "98765 43210 or +44 7911 123456",
                keyboardType: TextInputType.phone,
              ),
              const Spacer(),
              Obx(
                () => SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    label: 'Continue',
                    onPressed: controller.isLoading.value ? null : controller.submit,
                    isLoading: controller.isLoading.value,
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            label,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              textStyle: const TextStyle(letterSpacing: 1.5),
              color: const Color(0xFFC5C9AE).withValues(alpha: 0.8),
            ),
          ),
        ),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFFFEFFEC),
            fontSize: 16,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.plusJakartaSans(
              color: const Color(0xFFC5C9AE).withValues(alpha: 0.3),
            ),
            filled: true,
            fillColor: const Color(0xFF1A1A1A),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF111111), width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFC6F135), width: 2),
            ),
          ),
        ),
      ],
    );
  }
}
