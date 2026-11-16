import 'package:uuid/uuid.dart';

import 'package:flux/app/core/network/borrow_lend_api_service.dart';
import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/sync_service.dart';
import 'package:flux/data/models/sync_operation.dart';

class BorrowLendRepository {
  BorrowLendRepository({
    required this.apiService,
    required this.connectivity,
    required this.syncService,
  });

  final BorrowLendApiService apiService;
  final ConnectivityService connectivity;
  final SyncService syncService;

  Future<Map<String, dynamic>> getSummary() {
    return apiService.getSummary();
  }

  Future<List<dynamic>> getContacts({String? search}) {
    return apiService.getContacts(search: search);
  }

  Future<Map<String, dynamic>> createContact({
    required String name,
    required String phone,
    String? photoPath,
  }) async {
    if (!connectivity.isConnected.value) {
      final id = const Uuid().v4();
      final operation = SyncOperation(
        id: id,
        path: '/v1/contacts',
        method: 'POST',
        body: {'name': name, 'phone': phone},
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return {'id': id, 'name': name, 'phone': phone, 'synced': false};
    }
    return apiService.createContact(name: name, phone: phone, photoPath: photoPath);
  }

  Future<Map<String, dynamic>> updateContact(
    String id, {
    String? name,
    String? phone,
    String? photoPath,
    bool? autoSms,
  }) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final body = <String, dynamic>{};
      if (name != null) body['name'] = name;
      if (phone != null) body['phone'] = phone;
      if (autoSms != null) body['auto_sms'] = autoSms;
      final operation = SyncOperation(
        id: opId,
        path: '/v1/contacts/$id',
        method: 'PUT',
        body: body,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return {'id': id, ...body, 'synced': false};
    }
    return apiService.updateContact(
      id,
      name: name,
      phone: phone,
      photoPath: photoPath,
      autoSms: autoSms,
    );
  }

  Future<Map<String, dynamic>> importContacts(List<Map<String, String>> contacts) =>
      apiService.importContacts(contacts);

  Future<void> deleteContact(String id) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/v1/contacts/$id',
        method: 'DELETE',
        body: {},
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return;
    }
    return apiService.deleteContact(id);
  }

  Future<Map<String, dynamic>> getContactLedger(String id) {
    return apiService.getContactLedger(id);
  }

  Future<List<dynamic>> getEntries({int skip = 0, int limit = 20}) {
    return apiService.getEntries(skip: skip, limit: limit);
  }

  Future<Map<String, dynamic>> addEntry(
    Map<String, dynamic> data, {
    bool sendSms = true,
  }) async {
    if (!connectivity.isConnected.value) {
      final id = const Uuid().v4();
      final operation = SyncOperation(
        id: id,
        path: '/v1/ledger?send_sms=$sendSms',
        method: 'POST',
        body: data,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return {'id': id, ...data, 'synced': false};
    }
    return apiService.addEntry(data, sendSms: sendSms);
  }

  Future<Map<String, dynamic>> settleEntry(
    String id,
    Map<String, dynamic> data, {
    bool sendSms = true,
  }) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final operation = SyncOperation(
        id: opId,
        path: '/v1/ledger/$id/settle?send_sms=$sendSms',
        method: 'POST',
        body: data,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return {'id': id, ...data, 'synced': false};
    }
    return apiService.settleEntry(id, data, sendSms: sendSms);
  }

  Future<Map<String, dynamic>> updateEntry(String id, Map<String, dynamic> data) {
    return apiService.updateEntry(id, data);
  }

  Future<void> deleteEntry(String id) {
    return apiService.deleteEntry(id);
  }

  Future<Map<String, dynamic>> sendSms(String id) {
    return apiService.sendSms(id);
  }
}
