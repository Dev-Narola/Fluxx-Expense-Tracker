import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/repository/subscriptions_repository.dart';

class SubscriptionsController extends GetxController {
  SubscriptionsController({required this.repository});

  final SubscriptionsRepository repository;
  final subscriptions = <dynamic>[].obs;
  final isLoading = false.obs;
  final monthlyBurn = 0.0.obs;
  final annualProjection = 0.0.obs;
  final activeCount = 0.obs;
  /// From GET /v1/subscriptions/summary (E3).
  final dueThisWeek = <dynamic>[].obs;
  final mostExpensive = Rxn<Map<String, dynamic>>();
  final selectedSubscription = Rxn<Map<String, dynamic>>();
  @override
  void onInit() {
    debugPrint('⚡ SubscriptionsController: onInit');
    super.onInit();
  }

  @override
  void onReady() {
    debugPrint('✨ SubscriptionsController: onReady');
    super.onReady();
    fetchAll();
  }

  Future<void> fetchAll() async {
    isLoading.value = true;
    try {
      await Future.wait([
        fetchSubscriptions(),
        fetchSummary(),
      ]);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchSubscriptions() async {
    try {
      subscriptions.value = await repository.getSubscriptions();
    } catch (_) {
      Get.snackbar('Error', 'Failed to load subscriptions');
    }
  }

  Future<void> fetchSummary() async {
    try {
      final data = await repository.getSummary();
      monthlyBurn.value = (data['monthly_burn'] ?? 0).toDouble();
      annualProjection.value = (data['annual_projection'] ?? 0).toDouble();
      activeCount.value = data['active_count'] ?? 0;
      dueThisWeek.assignAll((data['due_this_week'] as List?) ?? const []);
      final top = data['most_expensive'];
      mostExpensive.value = top is Map ? Map<String, dynamic>.from(top) : null;
    } catch (_) {}
  }

  Future<void> getSubscription(String id) async {
    try {
      selectedSubscription.value = await repository.getSubscription(id);
    } catch (_) {
      Get.snackbar('Error', 'Failed to load subscription details');
    }
  }

  Future<void> addSubscription(Map<String, dynamic> data) async {
    isLoading.value = true;
    try {
      await repository.createSubscription(data);
      await fetchAll();
      Get.back();
      Get.snackbar('Success', 'Subscription added');
    } catch (e) {
      Get.snackbar('Error', apiErrorMessage(e, fallback: 'Failed to add subscription'));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> updateSubscription(String id, Map<String, dynamic> data) async {
    isLoading.value = true;
    try {
      await repository.updateSubscription(id, data);
      await fetchAll();
      Get.back();
      Get.snackbar('Success', 'Subscription updated');
    } catch (e) {
      Get.snackbar('Error', apiErrorMessage(e, fallback: 'Failed to update subscription'));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> changeStatus(String id, String newStatus) async {
    try {
      await repository.changeStatus(id, newStatus);
      await fetchAll();
      Get.snackbar('Success', 'Status updated');
    } catch (_) {
      Get.snackbar('Error', 'Failed to update status');
    }
  }

  Future<void> deleteSubscription(String id) async {
    try {
      await repository.deleteSubscription(id);
      subscriptions.removeWhere((item) => item['_id'] == id);
      await fetchSummary();
      Get.snackbar('Success', 'Subscription removed');
    } catch (_) {
      Get.snackbar('Error', 'Failed to delete subscription');
    }
  }

  void confirmDeleteSubscription(String id) {
    Get.defaultDialog(
      title: 'Delete Subscription',
      middleText: 'Are you sure you want to remove this subscription?',
      textCancel: 'Cancel',
      textConfirm: 'Delete',
      onConfirm: () async {
        Get.back();
        await deleteSubscription(id);
        Get.back();
      },
    );
  }

  @override
  void onClose() {
    debugPrint('🗑️ SubscriptionsController: onClose');
    subscriptions.clear();
    selectedSubscription.value = null;
    super.onClose();
  }
}

typedef SubscriptionController = SubscriptionsController;
