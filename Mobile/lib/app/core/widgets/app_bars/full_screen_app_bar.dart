import 'package:flutter/material.dart';
import 'package:get/get.dart';

class FullScreenAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  final String title;

  const FullScreenAppBar({
    super.key,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final appBarTheme = Theme.of(context).appBarTheme;

    return AppBar(
      automaticallyImplyLeading: false,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: Get.back,
      ),
      centerTitle: true,
      elevation: 0,
      title: Text(
        title,
        style: appBarTheme.titleTextStyle,
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
