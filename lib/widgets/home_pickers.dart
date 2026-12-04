import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import 'app_icon.dart';

/// Shows a 3-column modal bottom sheet for picking an [AccountModel],
/// with optional support for a "without account" action card at the top.
void showAccountPickerSheet({
  required BuildContext context,
  required String title,
  required List<AccountModel> accounts,
  required String selectedAccountName,
  required ValueChanged<AccountModel> onSelectAccount,
  bool showWithoutAccountOption = false,
  bool isWithoutAccountSelected = false,
  VoidCallback? onSelectWithoutAccount,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF1E293B),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSheetHandle(),
              _buildSheetHeader(
                title: title,
                onClose: () => Navigator.pop(ctx),
              ),
              SizedBox(height: showWithoutAccountOption ? 8 : 12),
              if (showWithoutAccountOption) ...[
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: isWithoutAccountSelected ? const Color(0xFF3B82F6) : Colors.white12,
                      width: isWithoutAccountSelected ? 2 : 1,
                    ),
                  ),
                  tileColor: isWithoutAccountSelected
                      ? const Color(0xFF3B82F6).withValues(alpha: 0.18)
                      : const Color(0xFF0F172A),
                  leading: const Icon(Icons.block, color: Colors.amberAccent),
                  title: Text(
                    'without_account_card'.tr(),
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  subtitle: Text(
                    'without_account_desc'.tr(),
                    style: const TextStyle(fontSize: 11, color: Colors.white54),
                  ),
                  onTap: () {
                    onSelectWithoutAccount?.call();
                    Navigator.pop(ctx);
                  },
                ),
                const SizedBox(height: 12),
              ],
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  itemCount: accounts.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 2.1,
                  ),
                  itemBuilder: (context, index) {
                    final acc = accounts[index];
                    final isSelected = selectedAccountName == acc.name;
                    final accColor = acc.isCredit
                        ? const Color(0xFFF59E0B)
                        : (acc.isPaymentSystem
                            ? const Color(0xFFA78BFA)
                            : (acc.isCash ? const Color(0xFF10B981) : const Color(0xFF38BDF8)));
                    final accIconId = acc.icon != null && acc.icon!.isNotEmpty
                        ? acc.icon!
                        : IconCatalog.suggestIconForName(acc.name);

                    return InkWell(
                      onTap: () {
                        onSelectAccount(acc);
                        Navigator.pop(ctx);
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected ? accColor.withValues(alpha: 0.25) : const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected ? accColor : accColor.withValues(alpha: 0.3),
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppIcon(iconId: accIconId, size: 14, color: isSelected ? Colors.white : accColor),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                acc.name,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  fontSize: 12.0,
                                  color: isSelected ? Colors.white : Colors.white70,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Shows a 4-column modal bottom sheet for picking a [CategoryModel] and optionally
/// drilling down into its subcategories, supporting inline creation of both.
void showCategoryPickerSheet({
  required BuildContext context,
  required String rootTitle,
  required Color themeColor,
  required List<CategoryModel> Function() getCategories,
  required String selectedCategoryName,
  required bool Function(CategoryModel category) isWithoutSubcategorySelected,
  required bool Function(CategoryModel category, SubcategoryModel sub) isSubcategorySelected,
  required String Function(CategoryModel category) resolveCategoryIcon,
  required String Function(CategoryModel category, SubcategoryModel sub) resolveSubcategoryIcon,
  required IconData? categoryFallbackIcon,
  required Future<CategoryModel?> Function() onCreateCategory,
  required Future<CategoryModel?> Function(CategoryModel category) onCreateSubcategory,
  required ValueChanged<CategoryModel> onSelectCategory,
  required void Function(CategoryModel category, SubcategoryModel sub) onSelectSubcategory,
  CategoryModel? initialCategory,
  double addSubcategoryFontSize = 10.0,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF1E293B),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      CategoryModel? selectedCategoryForSub = initialCategory;

      return StatefulBuilder(
        builder: (context, setSheetState) {
          final availableCategories = getCategories();

          return PopScope(
            canPop: selectedCategoryForSub == null,
            onPopInvokedWithResult: (didPop, result) {
              if (!didPop && selectedCategoryForSub != null) {
                setSheetState(() {
                  selectedCategoryForSub = null;
                });
              }
            },
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.85,
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSheetHandle(),
                      _buildSheetHeader(
                        title: selectedCategoryForSub == null
                            ? rootTitle
                            : '${'subcategory_prefix'.tr()}: ${selectedCategoryForSub!.name}',
                        showBack: selectedCategoryForSub != null,
                        onBack: () {
                          setSheetState(() {
                            selectedCategoryForSub = null;
                          });
                        },
                        onClose: () => Navigator.pop(ctx),
                      ),
                      const SizedBox(height: 12),
                      if (selectedCategoryForSub == null)
                        Flexible(
                          child: GridView.builder(
                            shrinkWrap: true,
                            itemCount: availableCategories.length + 1,
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                              childAspectRatio: 1.0,
                            ),
                            itemBuilder: (context, index) {
                              if (index == availableCategories.length) {
                                return _buildAddGridTile(
                                  tileKey: const ValueKey('add_category_grid_tile'),
                                  label: 'add_category_tile'.tr(),
                                  themeColor: themeColor,
                                  fontSize: 10.5,
                                  onTap: () async {
                                    final newCat = await onCreateCategory();
                                    if (newCat != null) {
                                      setSheetState(() {});
                                    }
                                  },
                                );
                              }

                              final cat = availableCategories[index];
                              final isSelected = selectedCategoryName == cat.name;
                              final catIconId = resolveCategoryIcon(cat);

                              return InkWell(
                                onTap: () {
                                  if (cat.subcategories.isNotEmpty) {
                                    setSheetState(() {
                                      selectedCategoryForSub = cat;
                                    });
                                  } else {
                                    onSelectCategory(cat);
                                    Navigator.pop(ctx);
                                  }
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? themeColor.withValues(alpha: 0.25)
                                        : const Color(0xFF0F172A),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected
                                          ? themeColor
                                          : themeColor.withValues(alpha: 0.3),
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Stack(
                                    children: [
                                      Center(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              AppIcon(
                                                iconId: catIconId,
                                                size: 22,
                                                color: themeColor,
                                                fallback: categoryFallbackIcon ?? Icons.category,
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                cat.name,
                                                textAlign: TextAlign.center,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                                  fontSize: 11.0,
                                                  color: isSelected ? Colors.white : Colors.white70,
                                                  height: 1.1,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      if (cat.subcategories.isNotEmpty)
                                        Positioned(
                                          right: 0,
                                          bottom: -2,
                                          child: Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            key: ValueKey('category_has_subcategories_${cat.name}'),
                                            size: 26,
                                            color: isSelected
                                                ? themeColor
                                                : themeColor.withValues(alpha: 0.3),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        )
                      else
                        Flexible(
                          child: GridView.builder(
                            shrinkWrap: true,
                            itemCount: selectedCategoryForSub!.subcategoryItems.length + 2,
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                              childAspectRatio: 1.0,
                            ),
                            itemBuilder: (context, index) {
                              final parentCat = selectedCategoryForSub!;
                              if (index == 0) {
                                final isSelected = isWithoutSubcategorySelected(parentCat);
                                return InkWell(
                                  onTap: () {
                                    onSelectCategory(parentCat);
                                    Navigator.pop(ctx);
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? themeColor.withValues(alpha: 0.25)
                                          : const Color(0xFF0F172A),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isSelected ? themeColor : Colors.white24,
                                        width: isSelected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.remove_circle_outline,
                                          size: 22,
                                          color: isSelected ? themeColor : Colors.white60,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'without_subcat'.tr(),
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                            fontSize: 10.5,
                                            color: isSelected ? Colors.white : Colors.white70,
                                            height: 1.1,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }

                              if (index == parentCat.subcategoryItems.length + 1) {
                                return _buildAddGridTile(
                                  tileKey: const ValueKey('add_subcategory_grid_tile'),
                                  label: 'add_subcategory_tile'.tr(),
                                  themeColor: themeColor,
                                  fontSize: addSubcategoryFontSize,
                                  onTap: () async {
                                    final updatedCat = await onCreateSubcategory(parentCat);
                                    if (updatedCat != null) {
                                      setSheetState(() {
                                        selectedCategoryForSub = updatedCat;
                                      });
                                    }
                                  },
                                );
                              }

                              final sub = parentCat.subcategoryItems[index - 1];
                              final isSelected = isSubcategorySelected(parentCat, sub);
                              final subIconId = resolveSubcategoryIcon(parentCat, sub);

                              return InkWell(
                                onTap: () {
                                  onSelectSubcategory(parentCat, sub);
                                  Navigator.pop(ctx);
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? themeColor.withValues(alpha: 0.25)
                                        : const Color(0xFF0F172A),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected
                                          ? themeColor
                                          : themeColor.withValues(alpha: 0.3),
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Center(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          AppIcon(iconId: subIconId, size: 22, color: themeColor),
                                          const SizedBox(height: 4),
                                          Text(
                                            sub.name,
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                              fontSize: 11.0,
                                              color: isSelected ? Colors.white : Colors.white70,
                                              height: 1.1,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

Widget _buildSheetHandle() {
  return Center(
    child: Container(
      width: 36,
      height: 4,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white24,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

Widget _buildSheetHeader({
  required String title,
  required VoidCallback onClose,
  bool showBack = false,
  VoidCallback? onBack,
}) {
  return Stack(
    alignment: Alignment.center,
    children: [
      if (showBack)
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            key: const ValueKey('subcategory_picker_back_button'),
            icon: const Icon(Icons.arrow_back, color: Colors.white70),
            onPressed: onBack,
          ),
        ),
      Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: showBack ? 48.0 : 40.0),
          child: Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: IconButton(
          icon: const Icon(Icons.close, color: Colors.white70),
          onPressed: onClose,
        ),
      ),
    ],
  );
}

Widget _buildAddGridTile({
  required Key tileKey,
  required String label,
  required Color themeColor,
  required double fontSize,
  required VoidCallback onTap,
}) {
  return InkWell(
    key: tileKey,
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: themeColor.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_rounded, size: 24, color: themeColor),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: fontSize,
                color: Colors.white70,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
