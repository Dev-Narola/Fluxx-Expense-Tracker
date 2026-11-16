import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/app/core/constants/colors.dart';

import '../controllers/budget_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

class CategoryListScreen extends GetView<CategoryController> {
  const CategoryListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Categories'),
      body: Obx(() {
        if (controller.isLoading.value && controller.categories.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        final defaultCats = controller.categories
            .where((c) => c['is_default'] == true)
            .toList();
        final customCats = controller.categories
            .where((c) => c['is_default'] != true)
            .toList();

        return RefreshIndicator(
          onRefresh: controller.fetchCategories,
          backgroundColor: isDark
              ? AppColors.darkSurfaceContainer
              : AppColors.lightSurface,
          color: AppColors.primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(isDark),
                const SizedBox(height: 32),

                // DEFAULT CATEGORIES
                _buildSectionHeader('DEFAULT', defaultCats.length, isDark),
                const SizedBox(height: 16),
                _buildCategoryGrid(context, defaultCats, controller, isDark),
                const SizedBox(height: 32),

                // CUSTOM CATEGORIES
                _buildSectionHeader(
                  'YOUR CATEGORIES',
                  customCats.length,
                  isDark,
                  isCustom: true,
                ),
                const SizedBox(height: 16),
                _buildCategoryGrid(
                  context,
                  customCats,
                  controller,
                  isDark,
                  showAddButton: true,
                ),

                const SizedBox(height: 40),

                // PROMOTIONAL BANNER
                _buildIntelligenceBanner(isDark),
                const SizedBox(height: 40),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildHeader(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'The Ledger',
          style: GoogleFonts.manrope(
            color: isDark
                ? AppColors.textDarkPrimary
                : AppColors.textLightPrimary,
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        Text(
          'Taxonomy',
          style: GoogleFonts.manrope(
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Organize your flow. High-precision\ncategorization for the architectural mind.',
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            fontSize: 14,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(
    String title,
    int count,
    bool isDark, {
    bool isCustom = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.spaceGrotesk(
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            fontSize: 14,
            fontWeight: FontWeight.bold,
            letterSpacing: 2.0,
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.lightBackground,
            borderRadius: BorderRadius.circular(4),
            border: isDark
                ? null
                : Border.all(color: AppColors.lightOutline.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              if (!isCustom)
                Icon(
                  Icons.category_rounded,
                  size: 12,
                  color: AppColors.primary,
                ),
              if (!isCustom) const SizedBox(width: 4),
              Text(
                isCustom ? 'CUSTOM' : '$count TOTAL',
                style: GoogleFonts.plusJakartaSans(
                  color: AppColors.primary,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryGrid(
    BuildContext context,
    List<dynamic> categories,
    CategoryController controller,
    bool isDark, {
    bool showAddButton = false,
  }) {
    // Total items to display in this grid
    int itemCount = categories.length + (showAddButton ? 1 : 0);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.95,
      ),
      itemBuilder: (context, index) {
        if (showAddButton && index == categories.length) {
          return _buildAddCategoryCard(context, controller, isDark);
        }
        final cat = categories[index];
        return _buildCategoryCard(context, cat, controller, isDark);
      },
    );
  }

  Widget _buildCategoryCard(
    BuildContext context,
    dynamic cat,
    CategoryController controller,
    bool isDark,
  ) {
    double budget = cat['monthly_budget'] != null
        ? double.tryParse(cat['monthly_budget'].toString()) ?? 0
        : 0;
    double spent = (cat['spent_amount'] ?? 0).toDouble();

    double percent = budget > 0 ? (spent / budget) : 0;
    bool isOverBudget = percent >= 0.9;
    bool isIncome = cat['name'].toString().toLowerCase().contains('freelance');

    String formattedSpent = _formatAmount(spent);
    String formattedBudget = budget >= 1000
        ? '${(budget / 1000).toStringAsFixed(0)}k'
        : budget.toStringAsFixed(0);

    final catId = cat['id']?.toString() ?? cat['_id']?.toString() ?? '';
    final colorStr = cat['color']?.toString() ?? '#C6F135';
    Color color;
    try {
      final hex = colorStr.replaceFirst('#', '');
      color = Color(int.parse(hex.length == 6 ? '0xFF$hex' : '0x$hex'));
    } catch (_) {
      color = AppColors.primary;
    }

    return InkWell(
      onTap: () => Get.toNamed(
        Routes.ANALYTICS_CATEGORY_DETAIL,
        arguments: {
          'categoryId': catId,
          'categoryName': cat['name'] ?? 'Category',
          'categoryColor': color,
        },
      ),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceContainer
              : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(20),
          border: isDark
              ? null
              : Border.all(color: AppColors.lightOutline.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  _getIcon(cat['icon']),
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                  size: 24,
                ),
                InkWell(
                  onTap: () {
                    final catId =
                        cat['id']?.toString() ?? cat['_id']?.toString();
                    if (catId != null) {
                      _confirmDelete(context, controller, catId);
                    }
                  },
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textLightSecondary,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              cat['name'],
              style: GoogleFonts.manrope(
                color: isDark
                    ? AppColors.textDarkPrimary
                    : AppColors.textLightPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    '${Get.find<SettingsService>().symbol}$formattedSpent  /  $formattedBudget',
                    style: GoogleFonts.dmMono(
                      color: isDark
                          ? AppColors.textDarkSecondary
                          : AppColors.textLightSecondary,
                      fontSize: 11,
                      letterSpacing: -0.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isIncome)
                  Text(
                    '[INCOME]',
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark
                          ? AppColors.textDarkSecondary
                          : AppColors.textLightSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                else
                  Text(
                    '${(percent * 100).toInt()}%',
                    style: GoogleFonts.dmMono(
                      color: isOverBudget ? AppColors.error : AppColors.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: percent.clamp(0.0, 1.0),
              backgroundColor: isDark
                  ? AppColors.darkSurface
                  : AppColors.lightBackground,
              valueColor: AlwaysStoppedAnimation<Color>(
                isIncome
                    ? AppColors.textDarkSecondary
                    : (isOverBudget ? AppColors.error : AppColors.primary),
              ),
              borderRadius: BorderRadius.circular(4),
              minHeight: 4,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddCategoryCard(
    BuildContext context,
    CategoryController controller,
    bool isDark,
  ) {
    return GestureDetector(
      onTap: () => _showAddCategorySheet(context, controller, isDark),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark
                ? AppColors.textDarkSecondary.withValues(alpha: 0.3)
                : AppColors.textLightSecondary.withValues(alpha: 0.3),
            width: 1.5,
            style: BorderStyle
                .solid, // Flutter doesn't support dashed border natively on Container, using solid for now.
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_rounded, color: AppColors.primary, size: 28),
            const SizedBox(height: 12),
            Text(
              'ADD CATEGORY',
              style: GoogleFonts.spaceGrotesk(
                color: isDark
                    ? AppColors.textDarkPrimary
                    : AppColors.textLightPrimary,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIntelligenceBanner(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        image: const DecorationImage(
          image: AssetImage('assets/images/flux_intelligence.png'),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(Colors.black54, BlendMode.darken),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'FLUX INTELLIGENCE',
                style: GoogleFonts.spaceGrotesk(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2.0,
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.arrow_forward_rounded,
                color: AppColors.primary,
                size: 14,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Automated classification enabled for 84% of your transactions.',
            style: GoogleFonts.plusJakartaSans(
              color: Colors.white,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // --- Helpers & Modals ---

  String _formatAmount(double amount) {
    if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '')}k';
    }
    return amount.toStringAsFixed(0);
  }

  IconData _getIcon(String? iconName) {
    switch (iconName) {
      case 'restaurant':
        return Icons.restaurant_rounded;
      case 'directions_car':
        return Icons.directions_car_rounded;
      case 'shopping_cart':
        return Icons.shopping_cart_rounded;
      case 'medical_services':
        return Icons.medical_services_rounded;
      case 'movie':
        return Icons.movie_rounded;
      case 'receipt':
        return Icons.receipt_long_rounded;
      case 'school':
        return Icons.school_rounded;
      case 'category':
        return Icons.category_rounded;
      case 'fitness_center':
        return Icons.fitness_center_rounded;
      case 'laptop_mac':
        return Icons.laptop_mac_rounded;
      default:
        return Icons.category_rounded;
    }
  }

  void _confirmDelete(
    BuildContext context,
    CategoryController controller,
    String id,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Get.defaultDialog(
      backgroundColor: isDark
          ? AppColors.darkSurfaceContainer
          : AppColors.lightSurface,
      title: "Remove Category",
      titleStyle: GoogleFonts.manrope(
        color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
        fontWeight: FontWeight.bold,
      ),
      middleText: "Are you sure you want to remove this category?",
      middleTextStyle: GoogleFonts.plusJakartaSans(
        color: isDark
            ? AppColors.textDarkSecondary
            : AppColors.textLightSecondary,
      ),
      textCancel: "Cancel",
      cancelTextColor: isDark
          ? AppColors.textDarkSecondary
          : AppColors.textLightSecondary,
      textConfirm: "Remove",
      confirmTextColor: AppColors.darkBackground,
      buttonColor: AppColors.primary,
      onConfirm: () {
        controller.deleteCategory(id);
        Get.back();
      },
    );
  }

  void _showAddCategorySheet(
    BuildContext context,
    CategoryController controller,
    bool isDark,
  ) {
    String name = "";
    double? budget = 0;
    String selectedIcon = "🍔";
    String selectedColor = "#C6F135";

    final List<String> icons = [
      "🍔",
      "🚗",
      "🛍️",
      "🏠",
      "🍿",
      "💊",
      "🎓",
      "💡",
      "📦",
      "✈️",
      "🎮",
      "🏋️",
    ];
    final List<String> colors = [
      "#C6F135",
      "#FF5C5C",
      "#5C7CFF",
      "#FFC45C",
      "#C65CFF",
      "#5CFF9D",
      "#FF5CC6",
    ];

    Get.bottomSheet(
      StatefulBuilder(
        builder: (context, setSheetState) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceContainer
                  : AppColors.lightSurface,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "New Category",
                    style: GoogleFonts.manrope(
                      color: isDark
                          ? AppColors.textDarkPrimary
                          : AppColors.textLightPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    decoration: InputDecoration(
                      hintText: "Category Name",
                      hintStyle: GoogleFonts.plusJakartaSans(
                        color: isDark
                            ? AppColors.textDarkSecondary
                            : AppColors.textLightSecondary,
                      ),
                      filled: true,
                      fillColor: isDark
                          ? AppColors.darkSurface
                          : AppColors.lightBackground,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark
                          ? AppColors.textDarkPrimary
                          : AppColors.textLightPrimary,
                    ),
                    onChanged: (v) => name = v,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    enableInteractiveSelection: false, // S2: no copy/paste of amounts
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: "Monthly Budget (Optional)",
                      hintStyle: GoogleFonts.plusJakartaSans(
                        color: isDark
                            ? AppColors.textDarkSecondary
                            : AppColors.textLightSecondary,
                      ),
                      filled: true,
                      fillColor: isDark
                          ? AppColors.darkSurface
                          : AppColors.lightBackground,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark
                          ? AppColors.textDarkPrimary
                          : AppColors.textLightPrimary,
                    ),
                    onChanged: (v) => budget = double.tryParse(v),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    "Select Icon",
                    style: GoogleFonts.manrope(
                      color: isDark
                          ? AppColors.textDarkSecondary
                          : AppColors.textLightSecondary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 50,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: icons.length,
                      itemBuilder: (context, index) {
                        final icon = icons[index];
                        final isSelected = selectedIcon == icon;
                        return GestureDetector(
                          onTap: () => setSheetState(() => selectedIcon = icon),
                          child: Container(
                            width: 50,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : (isDark
                                        ? AppColors.darkSurface
                                        : AppColors.lightBackground),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Text(
                                icon,
                                style: const TextStyle(fontSize: 20),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    "Select Color",
                    style: GoogleFonts.manrope(
                      color: isDark
                          ? AppColors.textDarkSecondary
                          : AppColors.textLightSecondary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 40,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: colors.length,
                      itemBuilder: (context, index) {
                        final colorHex = colors[index];
                        final color = Color(
                          int.parse(colorHex.replaceFirst('#', '0xFF')),
                        );
                        final isSelected = selectedColor == colorHex;
                        return GestureDetector(
                          onTap: () =>
                              setSheetState(() => selectedColor = colorHex),
                          child: Container(
                            width: 40,
                            margin: const EdgeInsets.only(right: 12),
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: isSelected
                                  ? Border.all(
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black,
                                      width: 2,
                                    )
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 32),
                  AppButton(
                    label: 'Create Category',
                    onPressed: name.isNotEmpty
                        ? () {
                            controller.addCategory(
                              name,
                              selectedIcon,
                              selectedColor,
                              budget,
                            );
                          }
                        : null,
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          );
        },
      ),
      isScrollControlled: true,
    );
  }
}

