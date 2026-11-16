import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/utils/id_utils.dart';
import 'package:flux/app/core/utils/nav.dart';

import '../controllers/borrow_lend_controller.dart';
import 'widgets/borrow_lend_widgets.dart';

class ContactProfileScreen extends GetView<BorrowLendController> {
  const ContactProfileScreen({super.key});

  String get contactId => _resolveContactId(Get.arguments);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Trigger fetch if needed and not already loading or showing stale data
    final currentLedger = controller.selectedLedger.value;
    final isStale = _ledgerForActiveContact(currentLedger) == null;
    final isLoading = controller.isLedgerLoading.value;

    if (contactId.isNotEmpty && isStale && !isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.fetchContactLedger(contactId);
      });
    }

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackground,
      body: SafeArea(
        child: Obx(() {
          final ledger = _ledgerForActiveContact(controller.selectedLedger.value);
          final isLoading = controller.isLedgerLoading.value;

          if (isLoading && ledger == null) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          if (ledger == null) {
            return Center(
              child: Text(
                'Contact profile not available.',
                style: GoogleFonts.plusJakartaSans(
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                ),
              ),
            );
          }

          final contactData = ledger['contact'];
          final summaryData = ledger['summary'];

          if (contactData is! Map || summaryData is! Map) {
            return Center(
              child: Text(
                'Error loading contact details.',
                style: GoogleFonts.plusJakartaSans(color: AppColors.error),
              ),
            );
          }

          final contact = Map<String, dynamic>.from(contactData);
          final summary = Map<String, dynamic>.from(summaryData);
          final netBalance = (summary['net_balance'] as num?) ?? 0;
          final isPositive = netBalance >= 0;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            physics: const BouncingScrollPhysics(),
            children: [
              _buildHeader(isDark),
              const SizedBox(height: 20),
              _buildProfileHero(contact, netBalance, isPositive, isDark),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _buildPrimaryButton(
                      label: 'Open Ledger',
                      onTap: () => Nav.toNamed(
                        '/borrow-lend/contact',
                        arguments: contactId,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildSecondaryButton(
                      label: 'Send Reminder',
                      isDark: isDark,
                      onTap: () {
                        final currentLedger =
                            controller.selectedLedger.value;
                        final entries =
                            (currentLedger?['entries'] as List<dynamic>?) ??
                                [];
                        Map<String, dynamic>? targetEntry;
                        for (final rawEntry in entries) {
                          if (rawEntry is! Map) continue;
                          final entry =
                              Map<String, dynamic>.from(rawEntry);
                          if (entry['status'] != 'settled' &&
                              ((entry['remaining_amount'] as num?) ?? 0) >
                                  0) {
                            targetEntry = entry;
                            break;
                          }
                        }
                        if (targetEntry == null) return;
                        controller.sendReminder(
                          IdUtils.safeId(targetEntry) ?? '',
                          contactId: contactId,
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _ProfileStatCard(
                      title: 'Total Volume',
                      value: formatInr(
                        ((summary['total_lent'] as num?) ?? 0) +
                            ((summary['total_borrowed'] as num?) ?? 0),
                      ),
                      badge: '${summary['entry_count'] ?? 0} entries',
                      isDark: isDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ProfileStatCard(
                      title: 'Pending',
                      value: '${summary['pending_count'] ?? 0}',
                      badge: '${summary['sms_count'] ?? 0} SMS',
                      isDark: isDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Text(
                'CONTACT INFORMATION',
                style: GoogleFonts.plusJakartaSans(
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceContainer
                      : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    _InfoRow(
                      icon: Icons.phone_rounded,
                      label: 'Mobile Number',
                      value: contact['phone']?.toString() ?? '--',
                      isDark: isDark,
                    ),
                    _buildDivider(isDark),
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      secondary: Icon(
                        Icons.sms_outlined,
                        color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                      ),
                      title: Text(
                        'Auto-send SMS',
                        style: GoogleFonts.plusJakartaSans(
                          color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Text them when an entry or repayment is recorded',
                        style: GoogleFonts.plusJakartaSans(
                          color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                          fontSize: 12,
                        ),
                      ),
                      value: contact['auto_sms'] != false,
                      activeThumbColor: AppColors.primary,
                      onChanged: (value) => controller.setAutoSms(contactId, value),
                    ),
                    _buildDivider(isDark),
                    _InfoRow(
                      icon: Icons.call_made_rounded,
                      label: 'Total Lent',
                      value: formatInr(
                          (summary['total_lent'] as num?) ?? 0),
                      isDark: isDark,
                    ),
                    _buildDivider(isDark),
                    _InfoRow(
                      icon: Icons.call_received_rounded,
                      label: 'Total Borrowed',
                      value: formatInr(
                          (summary['total_borrowed'] as num?) ?? 0),
                      isDark: isDark,
                    ),
                    _buildDivider(isDark),
                    _InfoRow(
                      icon: Icons.receipt_long_rounded,
                      label: 'Payments Logged',
                      value: '${summary['total_settled'] ?? 0} settled',
                      isDark: isDark,
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  String _resolveContactId(dynamic args) {
    if (args is Map) {
      return IdUtils.safeId(args['contactId']) ??
          args['contactId']?.toString() ??
          '';
    }
    return args?.toString() ?? '';
  }

  Map<String, dynamic>? _ledgerForActiveContact(Map<String, dynamic>? ledger) {
    if (ledger == null || contactId.isEmpty) return null;

    final contactData = ledger['contact'];
    if (contactData is Map) {
      final ledgerContactId = IdUtils.safeId(contactData);
      if (ledgerContactId != null && ledgerContactId != contactId) {
        return null;
      }
    }

    return ledger;
  }

  Widget _buildHeader(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Nav.back(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark
                    ? AppColors.darkSurfaceContainer
                    : AppColors.lightSurfaceContainer,
              ),
              child: Icon(
                Icons.arrow_back_rounded,
                color: isDark
                    ? AppColors.textDarkPrimary
                    : AppColors.textLightPrimary,
                size: 20,
              ),
            ),
          ),
          const Spacer(),
          Icon(
            Icons.more_vert_rounded,
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHero(
    Map<String, dynamic> contact,
    num netBalance,
    bool isPositive,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurfaceContainer
            : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          BorrowLendAvatar(
            name: contact['name']?.toString() ?? '',
            photoUrl: contact['photo_url']?.toString(),
            size: 72,
          ),
          const SizedBox(height: 12),
          Text(
            contact['name']?.toString() ?? 'Contact',
            style: GoogleFonts.manrope(
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'NET RECEIVABLE',
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${isPositive ? '' : '-'}${formatInr(netBalance.abs())}',
            style: GoogleFonts.dmMono(
              color: isPositive ? AppColors.primary : AppColors.error,
              fontSize: 38,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isPositive ? 'Ahead of schedule' : 'Balance due from you',
            style: GoogleFonts.plusJakartaSans(
              color: isPositive ? AppColors.primary : AppColors.error,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryButton({
    required String label,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 48,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.manrope(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildSecondaryButton({
    required String label,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 48,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: isDark
              ? AppColors.darkSurfaceContainerHigh
              : AppColors.lightSurfaceContainer,
          foregroundColor: isDark
              ? AppColors.textDarkPrimary
              : AppColors.textLightPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.manrope(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildDivider(bool isDark) {
    return Divider(
      color: isDark
          ? Colors.white.withValues(alpha: 0.06)
          : AppColors.lightOutline.withValues(alpha: 0.5),
      height: 1,
      indent: 16,
      endIndent: 16,
    );
  }
}


class _ProfileStatCard extends StatelessWidget {
  final String title;
  final String value;
  final String badge;
  final bool isDark;

  const _ProfileStatCard({
    required this.title,
    required this.value,
    required this.badge,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurfaceContainer
            : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textLightSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge,
                  style: GoogleFonts.plusJakartaSans(
                    color: AppColors.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: GoogleFonts.dmMono(
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isDark;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : AppColors.lightSurfaceContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textLightSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: GoogleFonts.manrope(
                    color: isDark
                        ? AppColors.textDarkPrimary
                        : AppColors.textLightPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
