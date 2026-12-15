import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/id_utils.dart';
import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/app/modules/wallets/controllers/wallets_controller.dart';
import 'package:flux/repository/borrow_lend_repository.dart';
import 'package:flux/app/routes/app_pages.dart';

class BorrowLendController extends GetxController {
  BorrowLendController({required this.repository});

  final BorrowLendRepository repository;
  final contacts = <Map<String, dynamic>>[].obs;
  final summary = <String, dynamic>{}.obs;
  final recentEntries = <Map<String, dynamic>>[].obs;
  final selectedLedger = Rxn<Map<String, dynamic>>();
  final isHomeLoading = false.obs;
  final isLedgerLoading = false.obs;
  final isSaving = false.obs;
  final isSendingSms = false.obs;

  @override
  void onReady() {
    super.onReady();
    fetchHome();
  }

  Future<void> fetchHome({String? search}) async {
    isHomeLoading.value = true;
    try {
      await Future.wait([
        fetchSummary(),
        fetchContacts(search: search, showLoader: false),
        fetchRecentEntries(showLoader: false),
      ]);
    } finally {
      isHomeLoading.value = false;
    }
  }

  Future<void> fetchSummary() async {
    try {
      summary.assignAll(await repository.getSummary());
    } catch (error) {
      _showError('Failed to load borrow & lend summary.', error);
    }
  }

  Future<void> fetchContacts({String? search, bool showLoader = true}) async {
    if (showLoader) {
      isHomeLoading.value = true;
    }

    try {
      final data = await repository.getContacts(search: search);
      contacts.assignAll(
        data.map((item) => Map<String, dynamic>.from(item)).toList(),
      );
    } catch (error) {
      _showError('Failed to load contacts.', error);
    } finally {
      if (showLoader) {
        isHomeLoading.value = false;
      }
    }
  }

  Future<void> fetchRecentEntries({bool showLoader = true}) async {
    if (showLoader) {
      isHomeLoading.value = true;
    }
    try {
      final data = await repository.getEntries(limit: 8);
      recentEntries.assignAll(
        data.map((item) => Map<String, dynamic>.from(item)).toList(),
      );
    } catch (error) {
      _showError('Failed to load recent activities.', error);
    } finally {
      if (showLoader) {
        isHomeLoading.value = false;
      }
    }
  }

  Future<void> fetchContactLedger(
    String contactId, {
    bool showLoader = true,
  }) async {
    if (showLoader) {
      isLedgerLoading.value = true;
      selectedLedger.value = null;
    }

    try {
      final data = await repository.getContactLedger(contactId);
      selectedLedger.value = data;

      final contactData = data['contact'];
      if (contactData is Map) {
        final refreshedContact = Map<String, dynamic>.from(contactData);
        final refreshedId = IdUtils.safeId(refreshedContact);
        final index = contacts.indexWhere(
          (contact) => IdUtils.safeId(contact) == refreshedId,
        );

        if (index != -1) {
          contacts[index] = {...contacts[index], ...refreshedContact};
          contacts.refresh();
        }
      }
    } catch (error) {
      _showError('Failed to load contact ledger.', error);
    } finally {
      if (showLoader) {
        isLedgerLoading.value = false;
      }
    }
  }

  Future<Map<String, dynamic>?> addContact({
    required String name,
    required String phone,
    String? photoPath,
  }) async {
    isSaving.value = true;
    try {
      final contact = await repository.createContact(
        name: name,
        phone: phone,
        photoPath: photoPath,
      );
      contacts.insert(0, contact);
      await fetchSummary();
      Get.snackbar('Saved', 'Contact added to Borrow & Lend.');
      return contact;
    } catch (error) {
      _showError('Could not save contact.', error);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  /// Per-contact SMS switch (F2): off means no automatic SMS for this contact.
  Future<void> setAutoSms(String contactId, bool value) async {
    try {
      await repository.updateContact(contactId, autoSms: value);
      await fetchContactLedger(contactId, showLoader: false);
    } catch (error) {
      _showError('Could not change the SMS setting.', error);
    }
  }

  /// Sends the picked phone contacts (F4). Returns the server's counts, or null.
  Future<Map<String, dynamic>?> importContacts(List<Map<String, String>> picked) async {
    isSaving.value = true;
    try {
      final result = <String, dynamic>{'created': 0, 'skipped_invalid': 0, 'skipped_duplicate': 0};
      for (var i = 0; i < picked.length; i += 500) {
        final batch = picked.sublist(i, i + 500 > picked.length ? picked.length : i + 500);
        final r = await repository.importContacts(batch);
        for (final key in result.keys.toList()) {
          final value = r[key];
          result[key] = (result[key] as int) + (value is List ? value.length : (value as num? ?? 0).toInt());
        }
      }
      await fetchContacts(showLoader: false);
      return result;
    } catch (error) {
      _showError('Could not import contacts.', error);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<Map<String, dynamic>?> addEntry(
    Map<String, dynamic> payload, {
    bool sendSms = true,
  }) async {
    isSaving.value = true;
    try {
      // The server sends the SMS through Twilio and logs it on the entry.
      final entry = await repository.addEntry(payload, sendSms: sendSms);
      await _refreshAfterMutation(contactId: payload['contact_id']?.toString());

      Get.snackbar('Saved', 'Ledger entry recorded successfully.');
      await _offerIfFluxCantText(entry['sms']);
      return entry;
    } catch (error) {
      _showError('Could not record ledger entry.', error);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<Map<String, dynamic>?> settleEntry(
    String entryId,
    Map<String, dynamic> payload, {
    bool sendSms = true,
    String? contactId,
  }) async {
    isSaving.value = true;
    try {
      final entry = await repository.settleEntry(
        entryId,
        payload,
        sendSms: sendSms,
      );
      await _refreshAfterMutation(contactId: contactId);

      Get.snackbar('Updated', 'Payment recorded successfully.');
      await _offerIfFluxCantText(entry['sms']);
      return entry;
    } catch (error) {
      _showError('Could not record payment.', error);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  /// Amount, date, due date or reason (F6). 422 means the amount is below what's
  /// already been repaid; the server's message says so.
  Future<Map<String, dynamic>?> updateEntry(
    String entryId,
    Map<String, dynamic> data, {
    String? contactId,
  }) async {
    isSaving.value = true;
    try {
      final entry = await repository.updateEntry(entryId, data);
      await _refreshAfterMutation(contactId: contactId);
      Get.snackbar('Updated', 'Entry updated.');
      return entry;
    } catch (error) {
      _showError('Could not update the entry.', error);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> deleteEntry(String entryId, {String? contactId}) async {
    isSaving.value = true;
    try {
      await repository.deleteEntry(entryId);
      await _refreshAfterMutation(contactId: contactId);
      Get.snackbar('Deleted', 'Ledger entry removed.');
    } catch (error) {
      _showError('Could not delete entry.', error);
    } finally {
      isSaving.value = false;
    }
  }

  /// Sends a reminder now (or retries a failed SMS). 502 means Twilio failed.
  Future<bool> sendReminder(String entryId, {String? contactId}) async {
    isSendingSms.value = true;
    try {
      await repository.sendSms(entryId);
      Get.snackbar('Reminder sent', 'The SMS is on its way.');
      if (contactId != null) await fetchContactLedger(contactId, showLoader: false);
      return true;
    } catch (error) {
      final detail = error is DioException ? error.response?.data : null;
      final code = apiErrorCode(error);
      if (detail is Map && const {'send_from_phone', 'limit_reached', 'send_failed'}.contains(code)) {
        final info = Map<String, dynamic>.from(detail['detail'] as Map);
        await _offerPhoneSms(info['phone']?.toString() ?? '', info['body']?.toString() ?? '',
            reason: code, message: info['message']?.toString());
      } else {
        _showError('Could not send the SMS.', error);
      }
      if (contactId != null) await fetchContactLedger(contactId, showLoader: false);
      return false;
    } finally {
      isSendingSms.value = false;
    }
  }

  /// Quiet reload of everything on screen: opening the tab, or a push from a linked friend.
  Future<void> refreshAll() async {
    final open = selectedLedger.value?['contact'];
    await Future.wait([
      fetchSummary(),
      fetchContacts(showLoader: false),
      fetchRecentEntries(showLoader: false),
      if (open is Map && IdUtils.safeId(open) != null)
        fetchContactLedger(IdUtils.safeId(open)!, showLoader: false),
    ]);
  }

  /// Share this ledger with the friend's Flux account: both see and edit the same entries.
  Future<bool> linkContact(String contactId) async {
    isSaving.value = true;
    try {
      await Get.find<Dio>().post('/v1/contacts/$contactId/link');
      await _refreshAfterMutation(contactId: contactId);
      Get.snackbar('Linked', 'You now share this ledger.');
      return true;
    } catch (error) {
      _showError('Could not link this contact.', error);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> unlinkContact(String contactId) async {
    isSaving.value = true;
    try {
      await Get.find<Dio>().delete('/v1/contacts/$contactId/link');
      await _refreshAfterMutation(contactId: contactId);
      Get.snackbar('Unlinked', 'You each keep your own copy of the entries.');
    } catch (error) {
      _showError('Could not unlink this contact.', error);
    } finally {
      isSaving.value = false;
    }
  }

  /// Opens the phone's SMS app with the entry's message, for when the network blocks Flux's SMS.
  Future<void> sendFromPhone(String entryId) async {
    try {
      final r = await Get.find<Dio>().get('/v1/ledger/$entryId/sms-text');
      final data = Map<String, dynamic>.from(r.data as Map);
      await _openSmsApp(data['phone']?.toString() ?? '', data['body']?.toString() ?? '');
    } catch (error) {
      _showError('Could not prepare the SMS.', error);
    }
  }

  Future<void> _openSmsApp(String phone, String body) async {
    final uri = Uri(scheme: 'sms', path: phone, queryParameters: {'body': body});
    if (!await launchUrl(uri)) {
      Get.snackbar('No SMS app', 'Could not open an SMS app on this phone.');
    }
  }

  /// The server sends `sms: {status: send_from_phone, reason, phone, body}` when it can't
  /// text the contact (no SMS service for that country yet, or the free month's SMS used up).
  Future<void> _offerIfFluxCantText(Object? sms) async {
    if (sms is! Map || sms['status'] != 'send_from_phone') return;
    await _offerPhoneSms(sms['phone']?.toString() ?? '', sms['body']?.toString() ?? '',
        reason: sms['reason']?.toString());
  }

  /// The contact still gets told: the same text, sent from the user's own phone.
  Future<void> _offerPhoneSms(String phone, String body, {String? reason, String? message}) async {
    final limit = reason == 'limit_reached';
    final send = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Send the SMS from your phone?'),
        content: Text(message ??
            (limit
                ? "You've used this month's free Flux SMS. Send this one from your phone, "
                    'or get Flux Pro for unlimited SMS.'
                : "Flux can't text this number yet. Send the same message from your phone instead.")),
        actions: [
          if (limit)
            TextButton(
              onPressed: () {
                Get.back(result: false);
                Get.toNamed(Routes.PRO);
              },
              child: const Text('Flux Pro'),
            ),
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Not now')),
          FilledButton(onPressed: () => Get.back(result: true), child: const Text('Send')),
        ],
      ),
    );
    if (send == true) await _openSmsApp(phone, body);
  }

  Future<void> _refreshAfterMutation({String? contactId}) async {
    await Future.wait([
      // Borrowing into the wallet, repaying it, or editing such an entry moves the balance.
      if (Get.isRegistered<WalletsController>()) Get.find<WalletsController>().fetchWallets(),
      fetchSummary(),
      fetchContacts(showLoader: false),
      fetchRecentEntries(showLoader: false),
      if (contactId != null) fetchContactLedger(contactId, showLoader: false),
    ]);
  }

  void _showError(String fallback, Object error) {
    Get.snackbar('Error', apiErrorMessage(error, fallback: fallback));
  }

  @override
  void onClose() {
    contacts.clear();
    summary.clear();
    recentEntries.clear();
    selectedLedger.value = null;
    super.onClose();
  }
}
