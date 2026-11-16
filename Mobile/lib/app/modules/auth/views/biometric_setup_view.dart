import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/services/security_service.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/routes/app_pages.dart';

/// Onboarding step after the PIN (B1): offer fingerprint/face unlock.
/// Only shown when the phone has a biometric sensor set up.
class BiometricSetupScreen extends StatefulWidget {
  const BiometricSetupScreen({super.key});

  @override
  State<BiometricSetupScreen> createState() => _BiometricSetupScreenState();
}

class _BiometricSetupScreenState extends State<BiometricSetupScreen> {
  final _security = Get.find<SecurityService>();
  bool _busy = false;

  Future<void> _enable() async {
    setState(() => _busy = true);
    final ok = await _security.authenticateWithBiometric(
      localizedReason: 'Confirm to unlock Flux with ${_security.biometricName}',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      Get.snackbar('Not enabled', 'You can turn it on later in Settings → Security.');
      return;
    }
    await _security.setBiometric(true);
    Get.offNamed(Routes.BALANCE_SETUP);
  }

  Future<void> _skip() async {
    await _security.setBiometric(false);
    Get.offNamed(Routes.BALANCE_SETUP);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF131313),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFC6F135).withValues(alpha: 0.12),
                ),
                child: Icon(_security.biometricIcon, size: 56, color: const Color(0xFFC6F135)),
              ),
              const SizedBox(height: 32),
              Text(
                'Unlock with ${_security.biometricName}?',
                textAlign: TextAlign.center,
                style: GoogleFonts.manrope(
                  color: const Color(0xFFFEFFEC),
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Open Flux with a touch instead of typing your PIN. Your PIN still works, '
                'and you can change this in Settings → Security.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFF8E937B),
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
              const Spacer(),
              AppButton(
                label: 'Enable ${_security.biometricName}',
                isLoading: _busy,
                onPressed: _enable,
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _busy ? null : _skip,
                child: Text(
                  'Skip',
                  style: GoogleFonts.plusJakartaSans(
                    color: const Color(0xFF8E937B),
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
