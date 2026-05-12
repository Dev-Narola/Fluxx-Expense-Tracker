import 'package:flutter/material.dart';
import 'package:flux/app/core/services/sync_service.dart';
import 'package:flux/app/data/models/sync_operation.dart';
import 'package:flux/core/constants/colors.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

class SyncIssuesSection extends StatelessWidget {
  const SyncIssuesSection({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final syncService = Get.find<SyncService>();

    return Obx(() {
      if (syncService.failedOperations.isEmpty) {
        return const SizedBox.shrink();
      }

      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.error.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.error.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.sync_problem, color: AppColors.error),
                const SizedBox(width: 8),
                Text(
                  'Sync Issues',
                  style: GoogleFonts.inter(
                    color: AppColors.error,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => syncService.failedOperations.clear(),
                  child: Text(
                    'Clear All',
                    style: GoogleFonts.inter(
                      color: AppColors.error,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Some transactions could not be saved to the server. They remain in your local history but may need attention.',
              style: GoogleFonts.inter(
                color: const Color(0xFF64748B),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 12),
            ...syncService.failedOperations
                .map((op) => _buildIssueItem(op))
                .toList(),
          ],
        ),
      );
    });
  }

  Widget _buildIssueItem(SyncOperation op) {
    final syncService = Get.find<SyncService>();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  op.body['description'] ?? op.body['title'] ?? 'Unknown Transaction',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  'Error: Validation failed or server rejected',
                  style: GoogleFonts.inter(
                    color: const Color(0xFF94A3B8),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.blue, size: 20),
            onPressed: () => syncService.retryFailedOperation(op),
          ),
        ],
      ),
    );
  }
}
