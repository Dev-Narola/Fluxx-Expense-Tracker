import 'package:flutter/material.dart';
import 'package:get/get.dart';

enum SnackType { success, error, warning, info }

class _SnackConfig {
  final Color background;
  final Color textColor;
  final IconData icon;

  const _SnackConfig({
    required this.background,
    required this.textColor,
    required this.icon,
  });
}

class AppSnackbar {
  static void show({
    required String title,
    required String message,
    SnackType type = SnackType.info,
    Duration duration = const Duration(seconds: 3),
  }) {
    final config = _config[type]!;
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.TOP,
      backgroundColor: config.background,
      colorText: config.textColor,
      icon: Icon(config.icon, color: config.textColor, size: 24),
      borderRadius: 14,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      duration: duration,
      isDismissible: true,
      forwardAnimationCurve: Curves.easeOutCubic,
      reverseAnimationCurve: Curves.easeInCubic,
      boxShadows: [
        BoxShadow(
          color: config.background.withValues(alpha: 0.4),
          blurRadius: 12,
          offset: const Offset(0, 4),
        )
      ],
    );
  }

  static const _config = {
    SnackType.success: _SnackConfig(
      background: Color(0xFF1DB954),
      textColor: Colors.white,
      icon: Icons.check_circle_rounded,
    ),
    SnackType.error: _SnackConfig(
      background: Color(0xFFE53935),
      textColor: Colors.white,
      icon: Icons.error_rounded,
    ),
    SnackType.warning: _SnackConfig(
      background: Color(0xFFFFA000),
      textColor: Colors.white,
      icon: Icons.warning_rounded,
    ),
    SnackType.info: _SnackConfig(
      background: Color(0xFF1565C0),
      textColor: Colors.white,
      icon: Icons.info_rounded,
    ),
  };
}
