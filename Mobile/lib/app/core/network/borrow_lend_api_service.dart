import 'package:dio/dio.dart';

class BorrowLendApiService {
  final Dio dio;

  BorrowLendApiService(this.dio);

  Future<Map<String, dynamic>> getSummary() async {
    final response = await dio.get('/v1/ledger/summary');
    return Map<String, dynamic>.from(response.data);
  }

  Future<List<dynamic>> getContacts({String? search}) async {
    final response = await dio.get(
      '/v1/contacts',
      queryParameters: search != null && search.trim().isNotEmpty
          ? {'search': search.trim()}
          : null,
    );
    return List<dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> createContact({
    required String name,
    required String phone,
    String? photoPath,
  }) async {
    final formData = FormData.fromMap({
      'name': name,
      'phone': phone,
      if (photoPath != null) 'photo': await _filePart(photoPath),
    });

    final response = await dio.post('/v1/contacts', data: formData);
    return Map<String, dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> updateContact(
    String id, {
    String? name,
    String? phone,
    String? photoPath,
    bool? autoSms,
  }) async {
    final formData = FormData.fromMap({
      'name': ?name,
      'phone': ?phone,
      if (autoSms != null) 'auto_sms': autoSms.toString(),
      if (photoPath != null) 'photo': await _filePart(photoPath),
    });

    final response = await dio.put('/v1/contacts/$id', data: formData);
    return Map<String, dynamic>.from(response.data);
  }

  /// Up to 500 at a time; returns created, skipped_invalid and skipped_duplicate (F4).
  Future<Map<String, dynamic>> importContacts(List<Map<String, String>> contacts) async {
    final response = await dio.post('/v1/contacts/import', data: {'contacts': contacts});
    return Map<String, dynamic>.from(response.data);
  }

  Future<void> deleteContact(String id) async {
    await dio.delete('/v1/contacts/$id');
  }

  Future<Map<String, dynamic>> getContactLedger(String id) async {
    final response = await dio.get('/v1/contacts/$id/ledger');
    return Map<String, dynamic>.from(response.data);
  }

  Future<List<dynamic>> getEntries({
    int skip = 0,
    int limit = 20,
    String? contactId,
    String? status,
  }) async {
    final response = await dio.get(
      '/v1/ledger',
      queryParameters: {
        'skip': skip,
        'limit': limit,
        'contact_id': ?contactId,
        'status': ?status,
      },
    );
    return List<dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> addEntry(
    Map<String, dynamic> data, {
    bool sendSms = true,
  }) async {
    final response = await dio.post(
      '/v1/ledger',
      queryParameters: {'send_sms': sendSms},
      data: data,
    );
    return Map<String, dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> updateEntry(
    String id,
    Map<String, dynamic> data,
  ) async {
    final response = await dio.put('/v1/ledger/$id', data: data);
    return Map<String, dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> settleEntry(
    String id,
    Map<String, dynamic> data, {
    bool sendSms = true,
  }) async {
    final response = await dio.post(
      '/v1/ledger/$id/settle',
      queryParameters: {'send_sms': sendSms},
      data: data,
    );
    return Map<String, dynamic>.from(response.data);
  }

  Future<void> deleteEntry(String id) async {
    await dio.delete('/v1/ledger/$id');
  }

  Future<Map<String, dynamic>> sendSms(String id) async {
    final response = await dio.post('/v1/ledger/$id/sms');
    return Map<String, dynamic>.from(response.data);
  }

  Future<MultipartFile> _filePart(String path) async {
    final segments = path.split(RegExp(r'[\\/]'));
    final filename = segments.isNotEmpty ? segments.last : 'upload.jpg';
    return MultipartFile.fromFile(path, filename: filename);
  }
}
