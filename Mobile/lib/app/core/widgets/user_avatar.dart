import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/modules/auth/controllers/auth_controller.dart';

/// The signed-in user's photo, or their first initial when there's no photo
/// (or it can't load).
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, this.radius = 18});

  final double radius;

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    return Obx(() {
      final name = auth.userName.value.trim();
      final url = auth.userAvatar.value;
      return CircleAvatar(
        radius: radius,
        backgroundColor: AppColors.primary.withValues(alpha: 0.12),
        foregroundImage: url.isEmpty ? null : CachedNetworkImageProvider(url),
        onForegroundImageError: url.isEmpty ? null : (_, _) {},
        child: Text(
          name.isEmpty ? 'F' : name.substring(0, 1).toUpperCase(),
          style: GoogleFonts.plusJakartaSans(
            color: AppColors.primary,
            fontSize: radius * 0.8,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    });
  }
}
