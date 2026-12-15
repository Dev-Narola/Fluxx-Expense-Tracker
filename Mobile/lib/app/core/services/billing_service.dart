import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'package:flux/app/core/utils/api_error.dart';

/// Flux Pro through Google Play. Google takes the payment; the Flux server checks each
/// purchase with Google before the account gets Pro, so a forged purchase does nothing.
class BillingService extends GetxService {
  static const productIds = {'flux_pro'};

  final _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _purchases;

  final storeAvailable = false.obs;
  final products = <ProductDetails>[].obs;
  final status = Rxn<Map<String, dynamic>>();
  final busy = false.obs;

  bool get isPro => status.value?['is_pro'] == true;

  BillingService init() {
    // Listening at start also picks up a purchase that finished while the app was closed.
    _purchases = _iap.purchaseStream.listen(
      _onPurchases,
      onError: (_) => busy.value = false,
    );
    return this;
  }

  @override
  void onClose() {
    _purchases?.cancel();
    super.onClose();
  }

  Future<void> load() async {
    await refreshStatus();
    try {
      storeAvailable.value = await _iap.isAvailable();
      if (!storeAvailable.value) return;
      final result = await _iap.queryProductDetails(productIds);
      products.assignAll(result.productDetails..sort((a, b) => a.rawPrice.compareTo(b.rawPrice)));
    } catch (_) {
      storeAvailable.value = false;
    }
  }

  Future<void> refreshStatus() async {
    try {
      final r = await Get.find<Dio>().get('/v1/billing/status');
      status.value = Map<String, dynamic>.from(r.data as Map);
    } catch (_) {
      // Shown as "couldn't load"; nothing to fix here.
    }
  }

  Future<void> buy(ProductDetails product) async {
    busy.value = true;
    try {
      await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product));
    } catch (e) {
      busy.value = false;
      Get.snackbar('Purchase not started', 'Google Play could not start the purchase. Try again.');
    }
  }

  /// Pro bought on another phone, or after reinstalling.
  Future<void> restore() async {
    busy.value = true;
    try {
      await _iap.restorePurchases();
      await refreshStatus();
    } finally {
      busy.value = false;
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final purchase in list) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          Get.snackbar('Flux Pro', 'Waiting for Google Play to confirm the payment.');
          continue;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          // Only acknowledge once the server has it. An unacknowledged purchase is
          // refunded by Google after 3 days, so a payment never goes unanswered.
          if (await _verify(purchase) && purchase.pendingCompletePurchase) {
            await _iap.completePurchase(purchase);
          }
        case PurchaseStatus.error:
          Get.snackbar('Purchase failed', purchase.error?.message ?? 'Google Play could not finish the purchase.');
        case PurchaseStatus.canceled:
          break;
      }
    }
    busy.value = false;
  }

  /// True when there is nothing left to retry.
  Future<bool> _verify(PurchaseDetails purchase) async {
    try {
      final r = await Get.find<Dio>().post('/v1/billing/google/verify', data: {
        'product_id': purchase.productID,
        'purchase_token': purchase.verificationData.serverVerificationData,
      });
      status.value = Map<String, dynamic>.from(r.data as Map);
      if (purchase.status == PurchaseStatus.purchased) {
        Get.snackbar('Welcome to Flux Pro', 'Unlimited SMS and bill scans are on.');
      }
      return true;
    } catch (e) {
      final code = e is DioException ? e.response?.statusCode : null;
      // 402: an old, expired purchase. 409: Pro already belongs to another Flux account.
      final settled = code == 402 || code == 409;
      if (!(code == 402 && purchase.status == PurchaseStatus.restored)) {
        Get.snackbar('Flux Pro', apiErrorMessage(e, fallback: 'Could not confirm the purchase. It will be retried.'));
      }
      return settled;
    }
  }
}
