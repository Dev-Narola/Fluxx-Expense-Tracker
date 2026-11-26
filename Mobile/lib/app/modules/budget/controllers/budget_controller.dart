import 'package:get/get.dart';
import 'package:flutter/material.dart';

import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/repository/budget_repository.dart';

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

  /// Creates a category, or edits the one with [id]. Null fields are left as they are
  /// (built-in categories only take a budget). A budget of 0 removes it.
  Future<bool> saveCategory({
    String? id,
    String? name,
    String? icon,
    String? color,
    double budget = 0,
  }) async {
    final data = <String, dynamic>{
      'name': ?name,
      'icon': ?icon,
      'color': ?color,
      'budget': budget,
    };
    try {
      if (id == null) {
        categories.add(await repository.createCategory(data));
      } else {
        await repository.updateCategory(id, data);
      }
      await fetchCategories(); // spending and budget totals come from the server
      Get.snackbar('Saved', id == null ? 'Category created.' : 'Category updated.');
      return true;
    } catch (e) {
      Get.snackbar('Error', apiErrorMessage(e, fallback: 'Could not save the category.'));
      return false;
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
