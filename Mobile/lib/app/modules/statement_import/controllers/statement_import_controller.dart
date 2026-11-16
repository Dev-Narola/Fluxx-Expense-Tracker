import 'package:dio/dio.dart';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart' hide FormData, MultipartFile;

import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/app/modules/wallets/controllers/wallets_controller.dart';
import 'package:flux/repository/transactions_repository.dart';

/// Bank statement import (K1). The server reads the file, so the app only
/// uploads it, shows the lines for review, and sends back the ticked ones.
class StatementImportController extends GetxController {
  StatementImportController({required this.repository});

  final TransactionsRepository repository;

  /// Lines from the server: type, title, amount, date, payment_method, note,
  /// external_id, suggested_category_id, suggested_category, already_imported,
  /// possible_duplicate.
  final items = <Map<String, dynamic>>[].obs;
  final summary = <String, dynamic>{}.obs;
  final selectedIndices = <int>{}.obs;
  /// The user's category choice per line, by index.
  final categoryOverrides = <int, String>{}.obs;
  final categories = <Map<String, dynamic>>[].obs;
  /// The wallet the lines go into. Starts on the active wallet.
  final walletId = RxnString(WalletPicker.initialWalletId);
  final isLoading = false.obs;
  final isParsing = false.obs;
  final fileName = ''.obs;
  final parseError = RxnString();

  Dio get _dio => Get.find<Dio>();

  int get selectedCount => selectedIndices.length;

  bool get isAllSelected {
    final selectable = [for (var i = 0; i < items.length; i++) if (items[i]['already_imported'] != true) i];
    return selectable.isNotEmpty && selectable.every(selectedIndices.contains);
  }

  @override
  void onInit() {
    super.onInit();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final data = await repository.getCategories();
      categories.assignAll(data.map((c) => Map<String, dynamic>.from(c as Map)));
    } catch (_) {}
  }

  Future<void> pickFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'xlsx'],
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.single;
    if (file.path == null) return;

    fileName.value = file.name;
    parseError.value = null;
    isParsing.value = true;
    try {
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(file.path!, filename: file.name),
      });
      final r = await _dio.post('/v1/imports/statement/preview', data: form);
      final data = Map<String, dynamic>.from(r.data as Map);
      items.assignAll(((data['items'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)));
      summary.assignAll(Map<String, dynamic>.from((data['summary'] as Map?) ?? const {}));
      categoryOverrides.clear();
      // Lines already imported start unticked; possible duplicates are left to the user.
      selectedIndices
        ..clear()
        ..addAll([for (var i = 0; i < items.length; i++) if (items[i]['already_imported'] != true) i]);
      if (items.isEmpty) parseError.value = 'No transactions were found in that file.';
    } catch (e) {
      // A 422 message is written for the user (unsupported format, too big, etc.).
      parseError.value = apiErrorMessage(e, fallback: 'Could not read that file.');
      items.clear();
    } finally {
      isParsing.value = false;
    }
  }

  void toggleSelection(int index) {
    if (items[index]['already_imported'] == true) return;
    if (!selectedIndices.remove(index)) selectedIndices.add(index);
    selectedIndices.refresh();
  }

  void toggleSelectAll() {
    if (isAllSelected) {
      selectedIndices.clear();
    } else {
      selectedIndices.addAll([for (var i = 0; i < items.length; i++) if (items[i]['already_imported'] != true) i]);
    }
    selectedIndices.refresh();
  }

  String? categoryIdFor(int index) => categoryOverrides[index] ?? items[index]['suggested_category_id']?.toString();

  String categoryNameFor(int index) {
    final id = categoryIdFor(index);
    final match = categories.firstWhereOrNull((c) => (c['_id'] ?? c['id']).toString() == id);
    return match?['name']?.toString() ?? items[index]['suggested_category']?.toString() ?? 'Uncategorised';
  }

  void setCategory(int index, String categoryId) {
    categoryOverrides[index] = categoryId;
    categoryOverrides.refresh();
  }

  Future<void> confirmImport() async {
    if (selectedIndices.isEmpty) return;
    isLoading.value = true;
    try {
      final picked = selectedIndices.toList()..sort();
      final payload = [
        for (final i in picked)
          {
            'type': items[i]['type'],
            'title': items[i]['title'],
            'amount': items[i]['amount'],
            'date': items[i]['date'],
            'category_id': ?(items[i]['type'] == 'expense' ? categoryIdFor(i) : null),
            'payment_method': ?items[i]['payment_method'],
            'note': ?items[i]['note'],
            'external_id': items[i]['external_id'],
          },
      ];
      final r = await _dio.post('/v1/imports/commit', data: {
        'source': 'statement',
        'items': payload,
        'wallet_id': ?WalletPicker.chosen(walletId),
      });
      final result = Map<String, dynamic>.from(r.data as Map);
      if (Get.isRegistered<WalletsController>()) {
        await Get.find<WalletsController>().fetchWallets();
      }
      Get.back();
      final skipped = result['skipped_duplicates'] ?? 0;
      Get.snackbar(
        'Import complete',
        '${result['created_expenses'] ?? 0} expenses and ${result['created_income'] ?? 0} income added'
            '${skipped is num && skipped > 0 ? ', $skipped already there' : ''}.',
      );
    } catch (e) {
      Get.snackbar('Import failed', apiErrorMessage(e, fallback: 'Could not import these lines.'));
    } finally {
      isLoading.value = false;
    }
  }
}
