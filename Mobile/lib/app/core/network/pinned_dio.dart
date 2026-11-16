import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/services.dart';

SecurityContext? _pinnedContext;

/// Call once during startup, before any Dio is created (S5). The app then trusts
/// only the roots in assets/certs/api_roots.crt: Google Trust Services R1-R4 and
/// Let's Encrypt X1/X2, which Render issues from. Roots survive Render's 90-day
/// certificate renewals; pinning the certificate itself would not.
Future<void> loadCertificatePins({required bool enabled}) async {
  if (!enabled) return;
  final data = await rootBundle.load('assets/certs/api_roots.crt');
  _pinnedContext = pinnedSecurityContext(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
}

/// A context that trusts only [pemRoots], not the phone's built-in list.
SecurityContext pinnedSecurityContext(List<int> pemRoots) =>
    SecurityContext(withTrustedRoots: false)..setTrustedCertificatesBytes(pemRoots);

/// Every Dio that talks to our API must come from here, including the ones that
/// send the refresh token.
Dio createApiDio(BaseOptions options, {SecurityContext? context}) {
  final dio = Dio(options);
  final pinned = context ?? _pinnedContext;
  if (pinned != null && options.baseUrl.startsWith('https://')) {
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () => HttpClient(context: pinned),
    );
  }
  dio.interceptors.add(InterceptorsWrapper(onError: (error, handler) {
    if (error.error is HandshakeException) {
      // Tells you if Render ever moves to a certificate authority we don't trust.
      try {
        FirebaseCrashlytics.instance.recordError(
          error.error,
          error.stackTrace,
          reason: 'certificate pin failed',
        );
      } catch (_) {}
    }
    handler.next(error);
  }));
  return dio;
}
