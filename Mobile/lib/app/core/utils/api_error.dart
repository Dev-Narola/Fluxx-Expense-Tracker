import 'package:dio/dio.dart';

/// The server's `detail` message when it sent one, otherwise [fallback].
String apiErrorMessage(Object error, {String fallback = 'Something went wrong. Please try again.'}) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['detail'] != null) {
      final detail = data['detail'];
      if (detail is String) return detail;
      if (detail is Map && detail['message'] is String) return detail['message'] as String;
      if (detail is List && detail.isNotEmpty && detail.first is Map) {
        return detail.first['msg']?.toString() ?? fallback;
      }
    }
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return 'No connection to the server. Check your internet and try again.';
    }
  }
  return fallback;
}

/// The machine-readable `detail.code` the server sends with some errors
/// (password_required, limit_reached, ...), or null.
String? apiErrorCode(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['detail'] is Map) return (data['detail'] as Map)['code']?.toString();
  }
  return null;
}

/// True when the request never reached the server (no network, timeout).
bool isOfflineError(Object error) =>
    error is DioException &&
    (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        (error.type == DioExceptionType.unknown && error.response == null));
