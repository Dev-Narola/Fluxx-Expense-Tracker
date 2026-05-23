import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/routes/app_pages.dart';
import '../controllers/transactions_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

class ExpenseListScreen extends GetView<ExpenseController> {
  const ExpenseListScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: const FullScreenAppBar(title: 'Expenses'),
      body: SafeArea(
        child: Column(
          children: [
            // Sync Status Bar
            Obx(() {
              if (controller.syncService.isSyncing.value) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  color: Colors.blue.withOpacity(0.2),
                  child: Center(
                    child: Text(
                      'Syncing with server...',
                      style: GoogleFonts.inter(
                        color: Colors.blue,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            }),

            // Search Bar Placeholder
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: TextField(
                style: GoogleFonts.inter(color: Colors.white),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search, color: Color(0xFF64748B)),
                  hintText: "Search expenses...",
                  hintStyle: GoogleFonts.inter(color: const Color(0xFF475569)),
                  filled: true,
                  fillColor: const Color(0xFF1E293B),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
                onChanged: (value) {
                  controller.searchQuery.value = value;
                },
              ),
            ),
            
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => controller.fetchExpenses(reset: true),
                backgroundColor: const Color(0xFF1E293B),
                color: const Color(0xFFEF4444),
                child: Obx(() {
                  if (controller.isLoading.value && controller.filteredExpenses.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (controller.filteredExpenses.isEmpty) {
                    return Center(
                      child: Text(
                        controller.searchQuery.value.isNotEmpty ? "No expenses match your search." : "No expenses recorded yet.",
                        style: GoogleFonts.inter(color: const Color(0xFF475569)),
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    itemCount: controller.filteredExpenses.length + 1,
                    itemBuilder: (context, index) {
                      if (index == controller.filteredExpenses.length) {
                        return Center(
                          child: SizedBox(
                            width: 140,
                            child: AppOutlineButton(
                              label: 'Load More',
                              onPressed: () => controller.fetchExpenses(reset: false),
                            ),
                          ),
                        );
                      }

                      final exp = controller.filteredExpenses[index];
                      return _buildExpenseItem(exp);
                    },
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpenseItem(dynamic exp) {
    return GestureDetector(
      onTap: () {
        final id = (exp['_id'] ?? exp['id'])?.toString();
        if (id != null) {
          Get.toNamed(Routes.TRANSACTION_DETAIL, arguments: id);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.fastfood, color: Color(0xFFEF4444)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exp['title'] ?? 'Expense',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    exp['payment_method'] ?? 'CARD',
                    style: GoogleFonts.inter(
                      color: const Color(0xFF64748B),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  "-${Get.find<SettingsService>().symbol}${exp['amount'].toStringAsFixed(2)}",
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Obx(() {
                  final id = (exp['_id'] ?? exp['id'])?.toString();
                  if (controller.isSyncing(id)) {
                    return const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
                      ),
                    );
                  }
                  if (controller.isPending(exp)) {
                    return const Icon(
                      Icons.cloud_upload_outlined,
                      color: Color(0xFF64748B),
                      size: 14,
                    );
                  }
                  return const Icon(
                    Icons.cloud_done_outlined,
                    color: Colors.green,
                    size: 14,
                  );
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

