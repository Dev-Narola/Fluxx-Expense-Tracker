@Tags(['network'])
library;

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flux/app/core/network/pinned_dio.dart';

/// Real connections, so this needs the internet. Run alone with:
/// flutter test test/pinned_dio_test.dart
void main() {
  final context = pinnedSecurityContext(File('assets/certs/api_roots.crt').readAsBytesSync());

  Future<Object?> fetch(String url) async {
    final dio = createApiDio(
      BaseOptions(baseUrl: url, connectTimeout: const Duration(seconds: 20)),
      context: context,
    );
    try {
      await dio.get('/', options: Options(validateStatus: (_) => true));
      return null;
    } on DioException catch (e) {
      return e.error;
    }
  }

  test('hosts under the pinned roots connect', () async {
    expect(await fetch('https://letsencrypt.org'), isNull); // Let's Encrypt
    expect(await fetch('https://www.google.com'), isNull); // Google Trust Services
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('a host under any other root is refused', () async {
    expect(await fetch('https://www.digicert.com'), isA<HandshakeException>());
  }, timeout: const Timeout(Duration(minutes: 1)));
}
