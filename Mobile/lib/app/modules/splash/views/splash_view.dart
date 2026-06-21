import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../controllers/splash_controller.dart';

class SplashScreen extends GetView<SplashController> {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF131313),
      body: Stack(
        children: [
          // Ambient background glow
          AnimatedBuilder(
            animation: controller.logoController,
            builder: (context, child) {
              return Positioned(
                top: MediaQuery.of(context).size.height * 0.25,
                left: 0,
                right: 0,
                child: Opacity(
                  opacity: controller.glowOpacity.value,
                  child: Container(
                    height: 280,
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFFC6F135).withValues(alpha: 0.12),
                          const Color(0xFFC6F135).withValues(alpha: 0.04),
                          Colors.transparent,
                        ],
                        radius: 0.8,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),

          // Main content
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo icon
                AnimatedBuilder(
                  animation: controller.logoController,
                  builder: (context, child) {
                    return Opacity(
                      opacity: controller.logoOpacity.value,
                      child: Transform.scale(
                        scale: controller.logoScale.value,
                        child: Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFC6F135).withValues(alpha: 0.3),
                                blurRadius: 40,
                                spreadRadius: -5,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.asset(
                            'assets/images/flux_logo.png',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 40),

                // App name
                AnimatedBuilder(
                  animation: controller.contentController,
                  builder: (context, child) {
                    return FadeTransition(
                      opacity: controller.titleOpacity,
                      child: SlideTransition(
                        position: controller.titleSlide,
                        child: Text(
                          'Flux',
                          style: GoogleFonts.manrope(
                            fontSize: 52,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFFFEFFEC),
                            letterSpacing: -2,
                            height: 1.0,
                          ),
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 16),

                // Accent line
                AnimatedBuilder(
                  animation: controller.contentController,
                  builder: (context, child) {
                    return Container(
                      width: controller.accentLineWidth.value,
                      height: 3,
                      decoration: BoxDecoration(
                        color: const Color(0xFFC6F135),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 20),

                // Tagline
                AnimatedBuilder(
                  animation: controller.contentController,
                  builder: (context, child) {
                    return FadeTransition(
                      opacity: controller.taglineOpacity,
                      child: SlideTransition(
                        position: controller.taglineSlide,
                        child: Text(
                          'Every rupee, tracked.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            color: const Color(0xFFC5C9AE),
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // Bottom version text
          Positioned(
            bottom: 48,
            left: 0,
            right: 0,
            child: AnimatedBuilder(
              animation: controller.contentController,
              builder: (context, child) {
                return Opacity(
                  opacity: controller.taglineOpacity.value * 0.5,
                  child: Text(
                    'v1.0',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 12,
                      color: const Color(0xFF8E937B),
                      letterSpacing: 2,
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
}
