import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/core/utils/legal_links.dart';
import 'package:flux/app/routes/app_pages.dart';
import '../controllers/login_controller.dart';

class LoginScreen extends GetView<LoginController> {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF131313), // bg-background
      body: Stack(
        children: [
          // Decorative Architectural Elements (Background Glows)
          Positioned(
            top: -150,
            right: -150,
            child: Container(
              width: 500,
              height: 500,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFC6F135).withValues(alpha: 0.05),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            left: -100,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF2B7A01).withValues(alpha: 0.05),
              ),
            ),
          ),
          
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
                      child: IntrinsicHeight(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 40),
                            
                            // Header Section
                            Center(
                              child: Transform.rotate(
                                angle: 12 * 3.14159 / 180,
                                child: Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFC6F135),
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFC6F135).withValues(alpha: 0.2),
                                        blurRadius: 40,
                                        spreadRadius: 0,
                                      ),
                                    ],
                                  ),
                                  child: const Center(
                                    child: Icon(
                                      Icons.bolt,
                                      color: Color(0xFF131313),
                                      size: 36,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            
                            Text(
                              "Welcome back",
                              textAlign: TextAlign.center,
                              style: GoogleFonts.manrope(
                                fontSize: 36,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFFFEFFEC),
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "Sign in to continue",
                              textAlign: TextAlign.center,
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 14,
                                color: const Color(0xFFC5C9AE),
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 48),

                            // Form Section
                            _buildTextField(
                              controller: controller.emailController,
                              label: "IDENTIFIER",
                              icon: Icons.alternate_email,
                              hint: "email@example.com",
                              keyboardType: TextInputType.emailAddress,
                            ),
                            const SizedBox(height: 20),

                            _buildPasswordField(),
                            const SizedBox(height: 32),

                            // Sign In Button
                            Obx(() => SizedBox(
                              width: double.infinity,
                              child: AppButton(
                                label: 'Sign In',
                                onPressed: controller.isLoading.value ? null : controller.login,
                                isLoading: controller.isLoading.value,
                              ),
                            )),
                            const SizedBox(height: 32),

                            // Divider
                            Row(
                              children: [
                                Expanded(child: Divider(color: const Color(0xFF444934).withValues(alpha: 0.2))),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 24),
                                  child: Text(
                                    "OR CONNECT VIA",
                                    style: GoogleFonts.dmMono(
                                      color: const Color(0xFFC5C9AE).withValues(alpha: 0.4),
                                      fontSize: 12,
                                      letterSpacing: 2.0,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                Expanded(child: Divider(color: const Color(0xFF444934).withValues(alpha: 0.2))),
                              ],
                            ),
                            const SizedBox(height: 24),

                            // Social Auth
                            Row(
                              children: [
                                Expanded(
                                   child: _buildSocialButton(
                                    icon: Icons.g_mobiledata,
                                    text: "Google",
                                    onPressed: controller.authController.signInWithGoogle,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'New to Flux? Continuing with Google means you are 18+ and agree to the ',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.plusJakartaSans(color: Colors.grey, fontSize: 12),
                                ),
                                _legalLink('Terms', privacy: false),
                                Text(' and ', style: GoogleFonts.plusJakartaSans(color: Colors.grey, fontSize: 12)),
                                _legalLink('Privacy Policy', privacy: true),
                                Text('.', style: GoogleFonts.plusJakartaSans(color: Colors.grey, fontSize: 12)),
                              ],
                            ),
                            
                            const Spacer(),
                            
                            // Footer Register Link
                            Padding(
                              padding: const EdgeInsets.only(bottom: 32, top: 40),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    "Don't have an account? ",
                                    style: GoogleFonts.plusJakartaSans(
                                      color: const Color(0xFFC5C9AE),
                                      fontSize: 14,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => Get.toNamed(Routes.REGISTER),
                                    child: Text(
                                      "Create one",
                                      style: GoogleFonts.plusJakartaSans(
                                        color: const Color(0xFFC6F135),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        decoration: TextDecoration.underline,
                                        decorationColor: const Color(0xFFC6F135),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            
                            // Copyright at bottom
                            Text(
                              "THE DIGITAL LEDGER © 2024",
                              style: GoogleFonts.dmMono(
                                  color: const Color(0xFFC5C9AE).withValues(alpha: 0.4),
                                  fontSize: 10,
                                  letterSpacing: 3.0,
                                  fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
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
            style: GoogleFonts.dmMono(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 2.0,
              color: const Color(0xFFC5C9AE).withValues(alpha: 0.7),
            ),
          ),
        ),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          style: GoogleFonts.plusJakartaSans(color: const Color(0xFFFEFFEC), fontSize: 16),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.plusJakartaSans(color: const Color(0xFFC5C9AE).withValues(alpha: 0.3)),
            suffixIcon: Icon(icon, color: const Color(0xFFC5C9AE).withValues(alpha: 0.4)),
            filled: true,
            fillColor: const Color(0xFF1C1B1B),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFC6F135), width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "SECURITY KEY",
                style: GoogleFonts.dmMono(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 2.0,
                  color: const Color(0xFFC5C9AE).withValues(alpha: 0.7),
                ),
              ),
              GestureDetector(
                onTap: () => Get.toNamed(Routes.FORGOT_PASSWORD),
                child: Text(
                  "Forgot password?",
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 12,
                    color: const Color(0xFFC6F135),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        Obx(() => TextField(
          controller: controller.passwordController,
          obscureText: controller.obscurePassword.value,
          style: GoogleFonts.dmMono(color: const Color(0xFFFEFFEC), fontSize: 16, letterSpacing: 2.0),
          decoration: InputDecoration(
            hintText: "••••••••",
            hintStyle: GoogleFonts.dmMono(color: const Color(0xFFC5C9AE).withValues(alpha: 0.3)),
            suffixIcon: IconButton(
              icon: Icon(
                controller.obscurePassword.value ? Icons.visibility_off : Icons.visibility,
                color: const Color(0xFFC5C9AE).withValues(alpha: 0.4),
              ),
              onPressed: controller.toggleObscurePassword,
            ),
            filled: true,
            fillColor: const Color(0xFF1C1B1B),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFC6F135), width: 1.5),
            ),
          ),
        )),
      ],
    );
  }

  Widget _buildSocialButton({required IconData icon, required String text, required VoidCallback onPressed}) {
    return SizedBox(
      height: 56,
      child: AppIconButton(
        icon: icon,
        label: text,
        onPressed: onPressed,
      ),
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
