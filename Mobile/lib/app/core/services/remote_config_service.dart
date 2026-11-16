import 'dart:async';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

/// Switches you can flip in the Firebase console without an app update (S3).
/// A change reaches a phone on its second launch after the fetch.
class RemoteConfigService {
  static bool smsDetectionEnabled = true;
  static bool statementImportEnabled = true;
  static bool sslPinningEnabled = true;

  static Future<void> init() async {
    try {
      final rc = FirebaseRemoteConfig.instance;
      await rc.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: const Duration(hours: 1),
      ));
      await rc.setDefaults(const {
        'sms_detection_enabled': true,
        'statement_import_enabled': true,
        'ssl_pinning_enabled': true,
      });
      await rc.activate(); // last fetched values straight away, so startup never waits
      unawaited(rc.fetch().catchError((_) {})); // new values apply on the next launch
      smsDetectionEnabled = rc.getBool('sms_detection_enabled');
      statementImportEnabled = rc.getBool('statement_import_enabled');
      sslPinningEnabled = rc.getBool('ssl_pinning_enabled');
    } catch (e) {
      // No Firebase config yet: keep the defaults.
      debugPrint('RemoteConfigService: using defaults ($e)');
    }
  }
}
