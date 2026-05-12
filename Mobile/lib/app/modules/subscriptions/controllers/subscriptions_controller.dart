import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../data/repositories/subscriptions_repository.dart';

class SubscriptionsController extends GetxController {
  SubscriptionsController({required this.repository});

  final SubscriptionsRepository repository;
  final subscriptions = <dynamic>[].obs;
  final upcomingSubs = <dynamic>[].obs;
  final isLoading = false.obs;
  final monthlyBurn = 0.0.obs;
  final annualProjection = 0.0.obs;
  final activeCount = 0.obs;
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
        fetchUpcoming(),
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

  Future<void> fetchUpcoming() async {
    try {
      upcomingSubs.value = await repository.getUpcoming();
    } catch (_) {}
  }

  Future<void> fetchSummary() async {
    try {
      final data = await repository.getSummary();
      monthlyBurn.value = (data['monthly_burn'] ?? 0).toDouble();
      annualProjection.value = (data['annual_projection'] ?? 0).toDouble();
      activeCount.value = data['active_count'] ?? 0;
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
    } catch (_) {
      Get.snackbar('Error', 'Failed to add subscription');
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
    } catch (_) {
      Get.snackbar('Error', 'Failed to update subscription');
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

  Future<void> submitSubscriptionForm({
    required String name,
    required String amountText,
    required String billingCycle,
    required String customIntervalText,
    required String customUnit,
    required DateTime startDate,
    required bool autoDeduct,
    required String? categoryId,
    required String notes,
  }) async {
    if (name.isEmpty || amountText.isEmpty || categoryId == null) {
      Get.snackbar(
        'Missing Info',
        'Please provide a name, amount, and category.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFFBA1A1A),
        colorText: Colors.white,
      );
      return;
    }

    int? cycleDays;
    if (billingCycle == 'CUSTOM') {
      final interval = int.tryParse(customIntervalText) ?? 1;
      if (customUnit == 'DAYS') {
        cycleDays = interval;
      } else if (customUnit == 'WEEKS') {
        cycleDays = interval * 7;
      } else if (customUnit == 'MONTHS') {
        cycleDays = interval * 30;
      }
    }

    await addSubscription({
      'name': name,
      'amount': double.parse(amountText),
      'cycle': billingCycle.toLowerCase(),
      'cycle_days': cycleDays,
      'start_date': startDate.toIso8601String(),
      'auto_deduct': autoDeduct,
      'category_id': categoryId,
      'notes': notes,
      'reminder_days': [3, 1],
      'status': 'active',
    });
  }

  Future<void> submitSubscriptionUpdate({
    required String subId,
    required String name,
    required String amountText,
    required String billingCycle,
    required String customIntervalText,
    required String customUnit,
    required DateTime startDate,
    required bool autoDeduct,
    required String? categoryId,
    required String notes,
  }) async {
    if (name.isEmpty || amountText.isEmpty || categoryId == null) {
      Get.snackbar(
        'Missing Info',
        'Please provide a name, amount, and category.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFFBA1A1A),
        colorText: Colors.white,
      );
      return;
    }

    int? cycleDays;
    if (billingCycle == 'CUSTOM') {
      final interval = int.tryParse(customIntervalText) ?? 1;
      if (customUnit == 'DAYS') {
        cycleDays = interval;
      } else if (customUnit == 'WEEKS') {
        cycleDays = interval * 7;
      } else if (customUnit == 'MONTHS') {
        cycleDays = interval * 30;
      }
    }

    await updateSubscription(subId, {
      'name': name,
      'amount': double.parse(amountText),
      'cycle': billingCycle.toLowerCase(),
      'cycle_days': cycleDays,
      'start_date': startDate.toIso8601String(),
      'auto_deduct': autoDeduct,
      'category_id': categoryId,
      'notes': notes,
      'status': 'active',
    });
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
    upcomingSubs.clear();
    selectedSubscription.value = null;
    super.onClose();
  }
}

typedef SubscriptionController = SubscriptionsController;
