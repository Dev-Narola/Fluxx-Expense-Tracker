import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:flux/app/core/services/settings_service.dart';

/// A number format for the user's currency. Patterns are written the Indian way
/// ('#,##,##0.##' for 1,50,000); other currencies get thousands grouping (150,000).
NumberFormat moneyFormat(String indianPattern) {
  final code = Get.isRegistered<SettingsService>() ? Get.find<SettingsService>().code : 'INR';
  if (code == 'INR') return NumberFormat(indianPattern, 'en_IN');
  return NumberFormat(indianPattern.replaceAll('#,##,', '#,'), 'en_US');
}
