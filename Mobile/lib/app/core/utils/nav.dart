import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:flux/app/routes/app_pages.dart';

class Nav {
  /// Opens the detail screen for a wallet transaction: the expense or the income behind it.
  static void openTransaction(Map txn) {
    final refId = txn['reference_id']?.toString();
    if (refId == null || refId.isEmpty) return;
    switch (txn['source']?.toString()) {
      case 'expense':
        Get.toNamed(Routes.TRANSACTION_DETAIL, arguments: refId);
      case 'income':
        Get.toNamed(Routes.INCOME_DETAIL, arguments: refId);
    }
  }

  /// Navigates to a named route with automatic keyboard dismissal and logging.
  static Future<T?>? toNamed<T>(
    String page, {
    dynamic arguments,
    int? id,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
  }) {
    debugPrint('🚀 Navigating to: $page with args: $arguments');
    FocusScope.of(Get.context!).unfocus();
    return Get.toNamed<T>(
      page,
      arguments: arguments,
      id: id,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
    );
  }

  /// Replaces current route with automatic keyboard dismissal.
  static Future<T?>? offNamed<T, R>(
    String page, {
    dynamic arguments,
    int? id,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    dynamic result,
  }) {
    debugPrint('🔄 Replacing with: $page with args: $arguments');
    FocusScope.of(Get.context!).unfocus();
    return Get.offNamed(
          page,
          arguments: arguments,
          id: id,
          preventDuplicates: preventDuplicates,
          parameters: parameters,
        )
        as Future<T?>?;
  }

  /// Clear all routes and go to a new one.
  static Future<T?>? offAllNamed<T>(
    String page, {
    dynamic arguments,
    int? id,
    Map<String, String>? parameters,
  }) {
    debugPrint('🧹 Clearing and navigating to: $page');
    FocusScope.of(Get.context!).unfocus();
    return Get.offAllNamed<T>(
      page,
      arguments: arguments,
      id: id,
      parameters: parameters,
    );
  }

  /// Navigates back with keyboard dismissal.
  static void back<T>({
    T? result,
    bool closeOverlays = false,
    bool canPop = true,
    int? id,
  }) {
    debugPrint('⬅️ Navigating back');
    FocusScope.of(Get.context!).unfocus();
    Get.back<T>(
      result: result,
      closeOverlays: closeOverlays,
      canPop: canPop,
      id: id,
    );
  }
}
