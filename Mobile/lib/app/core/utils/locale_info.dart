import 'dart:io';
import 'dart:ui';

import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';

/// The phone's IANA time zone, e.g. Asia/Kolkata. Reminders are sent at the user's local time.
Future<String?> deviceTimeZone() async {
  try {
    return (await FlutterTimezone.getLocalTimezone()).identifier;
  } catch (_) {
    return null;
  }
}

/// ISO country code for the phone. Many phones in India are set to English (US), so an
/// Indian time zone wins over the language setting.
String deviceCountry(String? timeZone) {
  if (timeZone == 'Asia/Kolkata' || timeZone == 'Asia/Calcutta') return 'IN';
  final code = PlatformDispatcher.instance.locale.countryCode?.toUpperCase();
  return (code != null && RegExp(r'^[A-Z]{2}$').hasMatch(code)) ? code : 'IN';
}

/// Currency code and symbol most people in [country] use, or null when unknown.
({String code, String symbol})? currencyFor(String country) {
  if (country == 'IN') return (code: 'INR', symbol: '₹');
  try {
    final format = NumberFormat.simpleCurrency(locale: Platform.localeName);
    final code = format.currencyName;
    if (code == null || code.length != 3) return null;
    return (code: code, symbol: format.currencySymbol);
  } catch (_) {
    return null;
  }
}

/// EU, EEA and UK: analytics there needs an opt-in (GDPR, ePrivacy).
const optInAnalyticsCountries = {
  'AT', 'BE', 'BG', 'HR', 'CY', 'CZ', 'DK', 'EE', 'FI', 'FR', 'DE', 'GR', 'HU', 'IE', 'IT',
  'LV', 'LT', 'LU', 'MT', 'NL', 'PL', 'PT', 'RO', 'SK', 'SI', 'ES', 'SE', 'IS', 'LI', 'NO',
  'GB', 'CH',
};
