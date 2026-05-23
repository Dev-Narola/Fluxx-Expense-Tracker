import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/widgets/app_bars/home_app_bar.dart';
import 'package:flux/core/constants/colors.dart';
import 'package:flux/core/utils/id_utils.dart';
import 'package:flux/core/utils/nav.dart';
import 'package:flux/app/routes/app_pages.dart';

import '../controllers/borrow_lend_controller.dart';
import 'widgets/borrow_lend_widgets.dart';

class BorrowLendHomeScreen extends GetView<BorrowLendController> {
  const BorrowLendHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      child: Column(
        children: [
          const HomeAppBar(),
          Expanded(
            child: Obx(
              () => RefreshIndicator(
                color: AppColors.primary,
                onRefresh: controller.fetchHome,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
                  children: [
                    _buildHeader(isDark),
                    const SizedBox(height: 20),
                    _buildSummary(isDark),
                    const SizedBox(height: 20),
                    _buildSearch(isDark),
                    const SizedBox(height: 24),
                    _buildContactsSection(isDark),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'OVERVIEW',
                style: GoogleFonts.plusJakartaSans(
                  color: AppColors.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Borrow & Lend',
                style: GoogleFonts.manrope(
                  color: isDark
                      ? AppColors.textDarkPrimary
                      : AppColors.textLightPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: () => Nav.toNamed(Routes.ADD_CONTACT),
          child: Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.person_add_alt_1_rounded,
              color: AppColors.onPrimary,
              size: 20,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummary(bool isDark) {
    final youAreOwed = (controller.summary['you_are_owed'] as num?) ?? 0;
    final youOwe = (controller.summary['you_owe'] as num?) ?? 0;
    final owedCount = controller.summary['contacts_owed_count'] ?? 0;
    final oweCount = controller.summary['contacts_owe_count'] ?? 0;

    return Row(
      children: [
        Expanded(
          child: _SummaryCard(
            title: "You're owed",
            amount: formatInr(youAreOwed),
            caption: 'from $owedCount ${owedCount == 1 ? 'person' : 'people'}',
            color: AppColors.primary,
            icon: Icons.south_west_rounded,
            isDark: isDark,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _SummaryCard(
            title: 'You owe',
            amount: formatInr(youOwe),
            caption: 'to $oweCount ${oweCount == 1 ? 'person' : 'people'}',
            color: AppColors.error,
            icon: Icons.north_east_rounded,
            isDark: isDark,
          ),
        ),
      ],
    );
  }

  Widget _buildSearch(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              onChanged: (value) =>
                  controller.fetchContacts(search: value, showLoader: false),
              style: GoogleFonts.plusJakartaSans(
                color: isDark
                    ? AppColors.textDarkPrimary
                    : AppColors.textLightPrimary,
                fontSize: 14,
              ),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Search contact or record...',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                hintStyle: GoogleFonts.plusJakartaSans(
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactsSection(bool isDark) {
    final contacts = controller.contacts;
    final isLoading = controller.isHomeLoading.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'RECENT ACTIVITIES',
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
        if (isLoading && contacts.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          )
        else if (contacts.isEmpty)
          _EmptyContactsCard(
            isDark: isDark,
            onTap: () => Nav.toNamed(Routes.ADD_CONTACT),
          )
        else
          ...contacts.map(
            (contact) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ContactTile(
                isDark: isDark,
                contact: contact,
                onTap: () {
                  final id = IdUtils.safeId(contact);
                  if (id != null && id.isNotEmpty) {
                    Nav.toNamed(Routes.CONTACT_LEDGER, arguments: id);
                  }
                },
                onAvatarTap: () {
                  final id = IdUtils.safeId(contact);
                  if (id != null && id.isNotEmpty) {
                    Nav.toNamed(Routes.CONTACT_PROFILE, arguments: id);
                  }
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String amount;
  final String caption;
  final Color color;
  final IconData icon;
  final bool isDark;

  const _SummaryCard({
    required this.title,
    required this.amount,
    required this.caption,
    required this.color,
    required this.icon,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Icon(icon, color: color.withOpacity(0.4), size: 18),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            amount,
            style: GoogleFonts.dmMono(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  caption,
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textLightSecondary,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  final Map<String, dynamic> contact;
  final VoidCallback onTap;
  final VoidCallback onAvatarTap;
  final bool isDark;

  const _ContactTile({
    required this.contact,
    required this.onTap,
    required this.onAvatarTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final name = contact['name']?.toString() ?? 'Contact';
    final phone = contact['phone']?.toString() ?? '';
    final netBalance = (contact['net_balance'] as num?) ?? 0;
    final lastEntry = contact['last_entry'] as Map<String, dynamic>?;
    final isPositive = netBalance >= 0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.darkSurface
                : AppColors.lightSurfaceContainer,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              if (!isDark)
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
            ],
            border: Border.all(
              color: isDark 
                  ? AppColors.darkOutline.withOpacity(0.3)
                  : Colors.transparent,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                BorrowLendAvatar(
                  name: name,
                  photoUrl: contact['photo_url']?.toString(),
                  size: 46,
                  onTap: onAvatarTap,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: GoogleFonts.manrope(
                          color: isDark
                              ? AppColors.textDarkPrimary
                              : AppColors.textLightPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        lastEntry != null ? _lastEntryText(lastEntry) : phone,
                        style: GoogleFonts.plusJakartaSans(
                          color: isDark
                              ? AppColors.textDarkSecondary
                              : AppColors.textLightSecondary,
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${isPositive ? '+' : '-'}${formatInr(netBalance.abs())}',
                      style: GoogleFonts.dmMono(
                        color: isPositive ? AppColors.primary : AppColors.error,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isPositive ? 'OWES YOU' : 'YOU OWE',
                      style: GoogleFonts.plusJakartaSans(
                        color: isDark
                            ? AppColors.textDarkSecondary
                            : AppColors.textLightSecondary,
                        fontSize: 10,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _lastEntryText(Map<String, dynamic> lastEntry) {
    final direction = lastEntry['direction']?.toString() ?? 'lent';
    final amount = (lastEntry['amount'] as num?) ?? 0;
    final reason = lastEntry['reason']?.toString();
    final verb = direction == 'lent' ? 'You lent' : 'You borrowed';
    final detail = reason != null && reason.isNotEmpty ? ' • $reason' : '';
    return '$verb ${formatInr(amount)}$detail';
  }
}

class _EmptyContactsCard extends StatelessWidget {
  final bool isDark;
  final VoidCallback onTap;

  const _EmptyContactsCard({required this.isDark, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.swap_horiz_rounded,
              color: AppColors.primary,
              size: 26,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'No contacts yet',
            style: GoogleFonts.manrope(
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Add a contact to start tracking money you lend or borrow.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onTap,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            child: Text(
              'Add Contact',
              style: GoogleFonts.manrope(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
