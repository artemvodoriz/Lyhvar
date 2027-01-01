import 'package:flutter/material.dart';
import '../services/app_update_service.dart';
import '../services/business_feature_service.dart';
import '../services/currency_catalog.dart';
import '../services/currency_rate_service.dart';
import '../services/localization_service.dart';
import '../services/theme_service.dart';
import 'custom_business_switch.dart';
import 'lyhvar_logo.dart';

/// Main navigation drawer for [HomeScreen].
class HomeDrawer extends StatelessWidget {
  final VoidCallback onOpenAccounts;
  final VoidCallback onOpenCategories;
  final VoidCallback onOpenCharts;
  final VoidCallback onOpenExport;
  final VoidCallback onOpenBusinessHub;
  final VoidCallback onSelectFolder;
  final VoidCallback onRefreshData;
  final VoidCallback onSelectLanguage;
  final VoidCallback onSelectMainCurrency;
  final VoidCallback? onSelectTheme;
  final VoidCallback? onTapVersion;
  final bool showDebugSection;

  const HomeDrawer({
    super.key,
    required this.onOpenAccounts,
    required this.onOpenCategories,
    required this.onOpenCharts,
    required this.onOpenExport,
    required this.onOpenBusinessHub,
    required this.onSelectFolder,
    required this.onRefreshData,
    required this.onSelectLanguage,
    required this.onSelectMainCurrency,
    this.onSelectTheme,
    this.onTapVersion,
    this.showDebugSection = false,
  });

  @override
  Widget build(BuildContext context) {
    final currentLanguage = LocalizationService.instance.currentLanguage;

    return Drawer(
      backgroundColor: const Color(0xFF0F172A),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drawer Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF10B981).withValues(alpha: 0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: LyhvarLogo(size: 26),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'app_name'.tr(),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'app_subtitle'.tr(),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const Divider(color: Colors.white10, height: 1, thickness: 1),

            // Scrollable Menu List
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                children: [
                  // SECTION 1: MAIN
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: Text(
                      'section_main'.tr().toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: Color(0xFF818CF8),
                      ),
                    ),
                  ),
                  _buildDrawerItem(
                    icon: Icons.account_balance_outlined,
                    iconColor: const Color(0xFF38BDF8),
                    title: 'menu_accounts'.tr(),
                    onTap: onOpenAccounts,
                  ),
                  _buildDrawerItem(
                    icon: Icons.category_outlined,
                    iconColor: const Color(0xFF10B981),
                    title: 'menu_categories'.tr(),
                    onTap: onOpenCategories,
                  ),
                  _buildDrawerItem(
                    icon: Icons.show_chart,
                    iconColor: const Color(0xFF38BDF8),
                    title: 'menu_charts'.tr(),
                    onTap: onOpenCharts,
                  ),
                  _buildDrawerItem(
                    icon: Icons.table_view_outlined,
                    iconColor: const Color(0xFF10B981),
                    title: 'menu_export'.tr(),
                    onTap: onOpenExport,
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: BusinessFeatureService.isEnabled,
                    builder: (context, enabled, _) {
                      if (!enabled) return const SizedBox.shrink();
                      return _buildDrawerItem(
                        icon: Icons.work_outline,
                        iconColor: const Color(0xFF38BDF8),
                        title: 'menu_business_tax'.tr(),
                        onTap: onOpenBusinessHub,
                      );
                    },
                  ),

                  const SizedBox(height: 12),
                  const Divider(color: Colors.white10, height: 1, thickness: 1),
                  const SizedBox(height: 12),

                  // SECTION 2: SETTINGS
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: Text(
                      'section_settings'.tr().toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: Colors.white38,
                      ),
                    ),
                  ),
                  _buildDrawerItem(
                    icon: Icons.storage_rounded,
                    iconColor: const Color(0xFFA855F7),
                    title: 'menu_select_folder'.tr(),
                    onTap: onSelectFolder,
                  ),
                  _buildDrawerItem(
                    icon: Icons.refresh,
                    iconColor: const Color(0xFF34D399),
                    title: 'menu_refresh_data'.tr(),
                    onTap: onRefreshData,
                  ),
                  _buildDrawerItem(
                    icon: Icons.language,
                    iconColor: const Color(0xFF6366F1),
                    title: 'menu_select_language'.tr(),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Text(
                        currentLanguage.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF818CF8),
                        ),
                      ),
                    ),
                    onTap: onSelectLanguage,
                  ),
                  _buildDrawerItem(
                    icon: Icons.currency_exchange_rounded,
                    iconColor: const Color(0xFF38BDF8),
                    title: 'menu_main_currency'.tr(),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Text(
                        '${CurrencyRateService.instance.mainCurrency} (${CurrencyCatalog.getSymbol(CurrencyRateService.instance.mainCurrency)})',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF38BDF8),
                        ),
                      ),
                    ),
                    onTap: onSelectMainCurrency,
                  ),
                  ValueListenableBuilder<AppThemePreset>(
                    valueListenable: ThemeService.currentTheme,
                    builder: (context, theme, _) {
                      return _buildDrawerItem(
                        icon: Icons.palette_outlined,
                        iconColor: const Color(0xFFF59E0B),
                        title: 'menu_theme'.tr(),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E293B),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: Text(
                            theme.nameKey.tr(),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFF59E0B),
                            ),
                          ),
                        ),
                        onTap: onSelectTheme ?? () {},
                      );
                    },
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: BusinessFeatureService.isEnabled,
                    builder: (context, enabled, _) {
                      return _buildDrawerItem(
                        icon: Icons.business_center_outlined,
                        iconColor: const Color(0xFF10B981),
                        title: 'business_feature_pro'.tr(),
                        trailing: CustomBusinessSwitch(
                          value: enabled,
                          activeColor: const Color(0xFF10B981),
                          onChanged: (val) async {
                            await BusinessFeatureService.setEnabled(val);
                          },
                        ),
                        onTap: () async {
                          await BusinessFeatureService.setEnabled(!enabled);
                        },
                      );
                    },
                  ),

                  // SECTION 3: DEBUG
                  if (showDebugSection) ...[
                    const SizedBox(height: 12),
                    const Divider(color: Colors.white10, height: 1, thickness: 1),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                      child: Text(
                        'section_debug'.tr().toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                          color: Colors.white38,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Footer (clickable version label to manually check for updates)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: ValueListenableBuilder<AppVersionInfo>(
                valueListenable: AppUpdateService.instance.currentVersion,
                builder: (context, version, _) {
                  return ValueListenableBuilder<AppUpdateInfo?>(
                    valueListenable: AppUpdateService.instance.availableUpdate,
                    builder: (context, pendingUpdate, _) {
                      return InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: onTapVersion,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${'app_name'.tr()} ${version.displayVersion}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: pendingUpdate != null
                                      ? Colors.white70
                                      : Colors.white24,
                                ),
                              ),
                              if (pendingUpdate != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF10B981),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required Color iconColor,
    required String title,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: iconColor, size: 19),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
      ),
      trailing: trailing,
      onTap: onTap,
    );
  }
}
