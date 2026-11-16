import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:hive_ce/hive.dart';

import 'package:flux/app/core/services/hive_crypto.dart';

/// Keeps the last answer to each read-only screen request, encrypted, and serves
/// it when the phone is offline (S6). Cleared on sign-out ([clear]).
class OfflineCacheInterceptor extends Interceptor {
  static const boxName = 'http_cache';

  static const _paths = [
    '/v1/subscriptions',
    '/v1/contacts',
    '/v1/ledger',
    '/v1/analytics/home',
    '/v1/wallet',
    '/v1/categories',
    '/v1/expenses',
    '/v1/income',
  ];

  /// Dio exists before Hive's key is loaded, so open the box on first use.
  static Future<Box<String>?> _box() async {
    try {
      if (Hive.isBoxOpen(boxName)) return Hive.box<String>(boxName);
      return await Hive.openBox<String>(boxName, encryptionCipher: hiveCipher);
    } catch (_) {
      return null;
    }
  }

  /// Wipe it, or the next person to sign in on this phone sees the last one's data.
  static Future<void> clear() async => (await _box())?.clear();

  static bool cacheable(RequestOptions o) =>
      o.method == 'GET' && o.responseType == ResponseType.json && _paths.any(o.path.startsWith);

  static bool isOffline(DioException err) =>
      err.type == DioExceptionType.connectionError ||
      err.type == DioExceptionType.connectionTimeout ||
      (err.type == DioExceptionType.unknown && err.error is SocketException);

  @override
  Future<void> onResponse(Response response, ResponseInterceptorHandler handler) async {
    if (cacheable(response.requestOptions) && (response.statusCode ?? 0) < 300) {
      try {
        await (await _box())?.put(response.requestOptions.uri.toString(), jsonEncode(response.data));
      } catch (_) {}
    }
    handler.next(response);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    if (isOffline(err) && cacheable(err.requestOptions)) {
      final cached = (await _box())?.get(err.requestOptions.uri.toString());
      if (cached != null) {
        handler.resolve(Response(
          requestOptions: err.requestOptions,
          data: jsonDecode(cached),
          statusCode: 200,
          extra: {'from_offline_cache': true},
        ));
        return;
      }
    }
    handler.next(err);
  }
}
