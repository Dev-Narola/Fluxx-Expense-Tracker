import 'package:get/get.dart';
import 'package:flutter/material.dart';

import 'package:flux/repository/analytics_repository.dart';

class AnalyticsController extends GetxController {
  AnalyticsController({required this.repository});

  final AnalyticsRepository repository;

  final isLoading = false.obs;
  /// True once data has arrived, so a refresh doesn't blank the screen.
  final hasLoaded = false.obs;
  final selectedFilter = 'This Month'.obs;
  final selectedMonth = DateTime.now().month.obs;
  final selectedYear = DateTime.now().year.obs;
  final totalSpent = 0.0.obs;
  final totalIncome = 0.0.obs;
  final netBalance = 0.0.obs;
  final expenseCount = 0.obs;
  final prevMonthSpent = 0.0.obs;
  final changePct = 0.0.obs;
  final grandTotal = 0.0.obs;
  final categories = <Map<String, dynamic>>[].obs;
  final dailySpending = <Map<String, dynamic>>[].obs;
  final trends = <Map<String, dynamic>>[].obs;
  final categoryTrends = <Map<String, dynamic>>[].obs;
  final avgDailySpend = 0.0.obs;
  final overallChangePct = 0.0.obs;
  final insights = <Map<String, dynamic>>[].obs;
  /// G3: spending per payment method for the selected month.
  final paymentMethods = <Map<String, dynamic>>[].obs;
  final paymentGrandTotal = 0.0.obs;
  /// G4: e.g. {day: Saturday, total, count}; null with no data.
  final highestSpendWeekday = Rxn<Map<String, dynamic>>();
  /// G2: timeline, by_cost, renewals and monthly_total.
  final subscriptionAnalytics = Rxn<Map<String, dynamic>>();
  final categoryDetail = Rxn<Map<String, dynamic>>();
  final isDetailLoading = false.obs;

  Worker? _monthWorker;
  Worker? _yearWorker;

  @override
  void onInit() {
    debugPrint('⚡ AnalyticsController: onInit');
    super.onInit();
  }

  @override
  void onReady() {
    debugPrint('✨ AnalyticsController: onReady');
    super.onReady();
    
    // Initialize workers in onReady to avoid premature fetch
    _monthWorker = ever(selectedMonth, (_) => fetchAll());
    _yearWorker = ever(selectedYear, (_) => fetchAll());

    if (categories.isEmpty && !isLoading.value) {
      fetchAll();
    }
  }

  @override
  void onClose() {
    debugPrint('🗑️ AnalyticsController: onClose');
    _monthWorker?.dispose();
    _yearWorker?.dispose();
    super.onClose();
  }

  Future<void> fetchAll() async {
    if (isLoading.value) return; // a pull while the button's load runs
    isLoading.value = true;
    try {
      await Future.wait([
        fetchOverview(),
        fetchByCategory(),
        fetchDaily(),
        fetchTrends(),
        fetchInsights(),
        fetchPaymentMethods(),
        fetchSubscriptionAnalytics(),
      ]);
      hasLoaded.value = true;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchOverview() async {
    try {
      final data = await repository.getOverview(
        month: selectedMonth.value,
        year: selectedYear.value,
      );
      totalSpent.value = (data['total_spent'] ?? 0).toDouble();
      totalIncome.value = (data['total_income'] ?? 0).toDouble();
      netBalance.value = (data['net_balance'] ?? 0).toDouble();
      expenseCount.value = data['expense_count'] ?? 0;
      prevMonthSpent.value = (data['prev_month_spent'] ?? 0).toDouble();
      changePct.value = (data['change_pct'] ?? 0).toDouble();
    } catch (_) {}
  }

  Future<void> fetchByCategory() async {
    try {
      final data = await repository.getByCategory(
        month: selectedMonth.value,
        year: selectedYear.value,
      );
      grandTotal.value = (data['grand_total'] ?? 0).toDouble();
      categories.value = List<Map<String, dynamic>>.from(
        data['categories'] ?? [],
      );
    } catch (_) {}
  }

  Future<void> fetchDaily() async {
    try {
      final data = await repository.getDaily(
        month: selectedMonth.value,
        year: selectedYear.value,
      );
      dailySpending.value = List<Map<String, dynamic>>.from(
        data['daily'] ?? [],
      );
    } catch (_) {}
  }

  Future<void> fetchTrends() async {
    try {
      final data = await repository.getTrends();
      trends.value = List<Map<String, dynamic>>.from(data['trends'] ?? []);
      categoryTrends.value = List<Map<String, dynamic>>.from(
        data['category_trends'] ?? [],
      );
      avgDailySpend.value = (data['average_daily_spend'] ?? 0).toDouble();
      overallChangePct.value = (data['overall_change_pct'] ?? 0).toDouble();
      final weekday = data['highest_spend_weekday'];
      highestSpendWeekday.value = weekday is Map ? Map<String, dynamic>.from(weekday) : null;
    } catch (_) {}
  }

  Future<void> fetchPaymentMethods() async {
    try {
      final data = await repository.getPaymentMethods(
        month: selectedMonth.value,
        year: selectedYear.value,
      );
      paymentGrandTotal.value = ((data['grand_total'] as num?) ?? 0).toDouble();
      paymentMethods.assignAll(
        ((data['methods'] as List?) ?? const []).map((m) => Map<String, dynamic>.from(m as Map)),
      );
    } catch (_) {}
  }

  Future<void> fetchSubscriptionAnalytics() async {
    try {
      subscriptionAnalytics.value = await repository.getSubscriptionAnalytics();
    } catch (_) {}
  }

  Future<void> fetchInsights() async {
    try {
      final data = await repository.getInsights();
      insights.value = List<Map<String, dynamic>>.from(data);
    } catch (_) {}
  }

  Future<void> fetchCategoryDetail(String categoryId) async {
    isDetailLoading.value = true;
    try {
      categoryDetail.value = await repository.getCategoryDetail(categoryId);
    } catch (_) {
    } finally {
      isDetailLoading.value = false;
    }
  }

  void changeMonth(int month, int year) {
    selectedMonth.value = month;
    selectedYear.value = year;
  }

  void changeFilter(String filter) {
    if (selectedFilter.value == filter) return;
    selectedFilter.value = filter;
    
    final now = DateTime.now();
    if (filter == 'This Month' || filter == 'This Week') {
      selectedYear.value = now.year;
      selectedMonth.value = now.month;
    } else if (filter == 'Last Month') {
      if (now.month == 1) {
        selectedYear.value = now.year - 1;
        selectedMonth.value = 12;
      } else {
        selectedYear.value = now.year;
        selectedMonth.value = now.month - 1;
      }
    }
  }
}
