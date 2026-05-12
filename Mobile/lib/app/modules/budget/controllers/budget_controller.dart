import 'package:get/get.dart';
import 'package:flutter/material.dart';

import '../../../data/repositories/budget_repository.dart';

class BudgetController extends GetxController {
  BudgetController({required this.repository});

  final BudgetRepository repository;
  final categories = <dynamic>[].obs;
  final isLoading = false.obs;

  @override
  void onInit() {
    debugPrint('⚡ BudgetController: onInit');
    super.onInit();
  }

  @override
  void onReady() {
    debugPrint('✨ BudgetController: onReady');
    super.onReady();
    fetchCategories();
  }

  Future<void> fetchCategories() async {
    isLoading.value = true;
    try {
      categories.value = await repository.getCategories(summary: true);
    } catch (_) {
      Get.snackbar('Error', 'Failed to fetch categories');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> addCategory(
    String name,
    String icon,
    String color,
    double? budget,
  ) async {
    try {
      final category = await repository.createCategory({
        'name': name,
        'icon': icon,
        'color': color,
        'budget': budget,
      });
      categories.add(category);
      Get.back();
      Get.snackbar('Success', 'Category saved');
    } catch (_) {
      Get.snackbar('Error', 'Could not save category');
    }
  }

  Future<void> deleteCategory(String id) async {
    try {
      await repository.deleteCategory(id);
      categories.removeWhere((item) => (item['id'] ?? item['_id']) == id);
      Get.snackbar('Success', 'Category deleted and expenses mapped to Other');
    } catch (_) {
      Get.snackbar('Error', 'Failed to delete category');
    }
  }

  @override
  void onClose() {
    categories.clear();
    super.onClose();
  }
}

typedef CategoryController = BudgetController;
