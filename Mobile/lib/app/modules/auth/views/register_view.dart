import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/core/utils/legal_links.dart';
import 'package:flux/app/routes/app_pages.dart';
import '../controllers/register_controller.dart';

class RegisterScreen extends GetView<RegisterController> {
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF131313), // bg-background
      appBar: const FullScreenAppBar(title: 'Create account'),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 16.0,
              ),
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 32,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),

                      // Hero Typography
                      Text(
                        "Create account",
                        style: GoogleFonts.manrope(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFFEFFEC),
                          letterSpacing: -0.5,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Start your architectural financial journey today.",
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFC5C9AE),
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 48),

                      // Full Name
                      _buildTextField(
                        controller: controller.nameController,
                        label: "Full Name",
                        hint: "Arjun Sharma",
                      ),
                      const SizedBox(height: 20),

                      // Phone Number
                      _buildTextField(
                        controller: controller.phoneController,
                        label: "Mobile Number",
                        hint: "98765 43210 or +44 7911 123456",
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 20),

                      // Email Address
                      _buildTextField(
                        controller: controller.emailController,
                        label: "Email Address",
                        hint: "arjun@ledger.com",
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 20),

                      // Password
                      Obx(
                        () => _buildPasswordField(
                          controller: controller.passwordController,
                          label: "Password",
                          hint: "••••••••",
                          isObscure: controller.obscurePassword.value,
                          onToggle: controller.toggleObscurePassword,
                          showError: false,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Confirm Password
                      Obx(
                        () => _buildPasswordField(
                          controller: controller.confirmPasswordController,
                          label: "Confirm Password",
                          hint: "••••••••",
                          isObscure: controller.obscureConfirmPassword.value,
                          onToggle: controller.toggleObscureConfirmPassword,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Consent: a box the user ticks, not a notice
                      Obx(
                        () => Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Checkbox(
                              value: controller.agreed.value,
                              onChanged: (v) => controller.agreed.value = v ?? false,
                              activeColor: const Color(0xFFC6F135),
                              checkColor: Colors.black,
                            ),
                            Expanded(
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    "I'm 18 or older and agree to the ",
                                    style: GoogleFonts.plusJakartaSans(color: Colors.grey, fontSize: 12),
                                  ),
                                  _legalLink('Terms', privacy: false),
                                  Text(' and ', style: GoogleFonts.plusJakartaSans(color: Colors.grey, fontSize: 12)),
                                  _legalLink('Privacy Policy', privacy: true),
                                  Text('.', style: GoogleFonts.plusJakartaSans(color: Colors.grey, fontSize: 12)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Create Account Button
                      Obx(
                        () => SizedBox(
                          width: double.infinity,
                          child: AppButton(
                            label: 'Create Account',
                            onPressed: controller.isLoading.value
                                ? null
                                : controller.register,
                            isLoading: controller.isLoading.value,
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Social Auth Divider
                      Row(
                        children: [
                          Expanded(
                            child: Divider(
                              color: const Color(0xFF353534).withValues(alpha: 0.3),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              "or continue with",
                              style: GoogleFonts.spaceGrotesk(
                                color: const Color(0xFFC5C9AE),
                                fontSize: 10,
                                letterSpacing: 2.0,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Divider(
                              color: const Color(0xFF353534).withValues(alpha: 0.3),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),

                      // Social Auth Buttons
                      Row(
                        children: [
                          Expanded(
                            child: _buildSocialButton(
                              icon: Icons.g_mobiledata,
                              text: "Google",
                              onPressed:
                                  controller.authController.signInWithGoogle,
                            ),
                          ),
                        ],
                      ),

                      const Spacer(),

                      // Login Link
                      Padding(
                        padding: const EdgeInsets.only(top: 48, bottom: 24),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              "Already have an account? ",
                              style: GoogleFonts.plusJakartaSans(
                                color: const Color(0xFFC5C9AE),
                                fontSize: 14,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => Get.offNamed(Routes.LOGIN),
                              child: Text(
                                "Sign in",
                                style: GoogleFonts.plusJakartaSans(
                                  color: const Color(0xFFC6F135),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  decoration: TextDecoration.underline,
                                  decorationColor: const Color(
                                    0xFFC6F135,
                                  ).withValues(alpha: 0.3),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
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
            ).copyWith(textBaseline: TextBaseline.alphabetic),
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
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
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

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required bool isObscure,
    required VoidCallback onToggle,
    bool showError = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            label.toUpperCase(),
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
          obscureText: isObscure,
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFFFEFFEC),
            fontSize: 16,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.plusJakartaSans(
              color: const Color(0xFFC5C9AE).withValues(alpha: 0.3),
            ),
            suffixIcon: IconButton(
              icon: Icon(
                isObscure ? Icons.visibility_off : Icons.visibility,
                color: const Color(0xFFC5C9AE).withValues(alpha: 0.5),
              ),
              onPressed: onToggle,
            ),
            filled: true,
            fillColor: const Color(0xFF1A1A1A),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: showError
                    ? const Color(0xFFFFB4AB).withValues(alpha: 0.5)
                    : const Color(0xFF111111),
                width: 2,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: showError
                    ? const Color(0xFFFFB4AB).withValues(alpha: 0.5)
                    : const Color(0xFFC6F135),
                width: 2,
              ),
            ),
          ),
        ),
        if (showError)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 4),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Color(0xFFFFB4AB),
                  size: 14,
                ),
                const SizedBox(width: 4),
                Text(
                  "Password must be at least 8 characters",
                  style: GoogleFonts.dmMono(
                    color: const Color(0xFFFFB4AB),
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSocialButton({
    required IconData icon,
    required String text,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 52,
      child: AppIconButton(icon: icon, label: text, onPressed: onPressed),
    );
  }

  Widget _legalLink(String label, {required bool privacy}) => GestureDetector(
        onTap: () => openLegalPage(privacy: privacy),
        child: Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFFC6F135),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            decoration: TextDecoration.underline,
            decorationColor: const Color(0xFFC6F135),
          ),
        ),
      );
}
