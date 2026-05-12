import 'package:uuid/uuid.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/sync_service.dart';
import '../models/sync_operation.dart';
import '../providers/borrow_lend_provider.dart';

class BorrowLendRepository {
  BorrowLendRepository({
    required this.provider,
    required this.connectivity,
    required this.syncService,
  });

  final BorrowLendProvider provider;
  final ConnectivityService connectivity;
  final SyncService syncService;

  Future<Map<String, dynamic>> getSummary() {
    return provider.getSummary();
  }

  Future<List<dynamic>> getContacts({String? search}) {
    return provider.getContacts(search: search);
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
    return provider.createContact(
      name: name,
      phone: phone,
      photoPath: photoPath,
    );
  }

  Future<Map<String, dynamic>> updateContact(
    String id, {
    String? name,
    String? phone,
    String? photoPath,
  }) async {
    if (!connectivity.isConnected.value) {
      final opId = const Uuid().v4();
      final body = <String, dynamic>{};
      if (name != null) body['name'] = name;
      if (phone != null) body['phone'] = phone;
      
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
    return provider.updateContact(
      id,
      name: name,
      phone: phone,
      photoPath: photoPath,
    );
  }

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
    return provider.deleteContact(id);
  }

  Future<Map<String, dynamic>> getContactLedger(String id) {
    return provider.getContactLedger(id);
  }

  Future<List<dynamic>> getEntries({int skip = 0, int limit = 20}) {
    return provider.getEntries(skip: skip, limit: limit);
  }

  Future<Map<String, dynamic>> addEntry(
    Map<String, dynamic> data, {
    bool sendSms = true,
  }) async {
    if (!connectivity.isConnected.value) {
      final id = const Uuid().v4();
      final operation = SyncOperation(
        id: id,
        path: '/v1/ledger',
        method: 'POST',
        body: data,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return {'id': id, ...data, 'synced': false};
    }
    return provider.addEntry(data, sendSms: sendSms);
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
        path: '/v1/ledger/$id/settle',
        method: 'POST',
        body: data,
        createdAt: DateTime.now(),
      );
      await syncService.enqueue(operation);
      return {'id': id, ...data, 'synced': false};
    }
    return provider.settleEntry(id, data, sendSms: sendSms);
  }

  Future<Map<String, dynamic>> sendSms(String id) {
    return provider.sendSms(id);
  }
}
