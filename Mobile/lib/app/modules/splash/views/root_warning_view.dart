import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Shown instead of the app on a rooted or jailbroken phone (S1, PRD 4.9.1):
/// balances and the PIN screen stay hidden. Nothing about the phone is sent anywhere.
class RootWarningScreen extends StatelessWidget {
  const RootWarningScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF131313),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: [
                const Spacer(),
                const Icon(Icons.gpp_maybe_rounded, size: 72, color: Color(0xFFFFB4AB)),
                const SizedBox(height: 24),
                Text(
                  'This phone is rooted',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.manrope(color: const Color(0xFFFEFFEC), fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Text(
                  'On a rooted or jailbroken phone, other apps can read Flux\'s data and your PIN. '
                  'To protect your money, Flux doesn\'t open here. Use Flux on a phone that isn\'t rooted.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(color: const Color(0xFF8E937B), fontSize: 15, height: 1.5),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => SystemNavigator.pop(),
                    child: const Text('Close Flux'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
