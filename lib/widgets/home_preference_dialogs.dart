import 'package:flutter/material.dart';
import '../services/budget_repository_interface.dart';
import '../services/currency_catalog.dart';
import '../services/currency_rate_service.dart';
import '../services/localization_service.dart';
import '../services/theme_service.dart';
import 'app_dialog.dart';

/// Shows the modal dialog for switching the active visual wallpaper theme.
void showThemePreferenceDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) {
      return ValueListenableBuilder<AppThemePreset>(
        valueListenable: ThemeService.currentTheme,
        builder: (context, activeTheme, _) {
          return _buildRadioPreferenceDialog(
            ctx: ctx,
            title: 'select_theme_title'.tr(),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: ThemeService.presets.map((preset) {
                final isSelected = preset.id == activeTheme.id;
                return _buildPreferenceOptionTile(
                  isSelected: isSelected,
                  accentColor: const Color(0xFF10B981),
                  title: preset.nameKey.tr(),
                  trailing: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      width: 40,
                      height: 28,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: isSelected ? const Color(0xFF10B981) : Colors.white12,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: Image.asset(
                          preset.wallpaperAsset,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                        ),
                      ),
                    ),
                  ),
                  onTap: () async {
                    await ThemeService.setTheme(preset.id);
                  },
                );
              }).toList(),
            ),
          );
        },
      );
    },
  );
}

/// Shows the modal dialog for switching the application UI language.
void showLanguagePreferenceDialog(BuildContext context) {
  final availableLanguages = LocalizationService.instance.availableLanguages;
  final currentLanguage = LocalizationService.instance.currentLanguage;

  showDialog(
    context: context,
    builder: (ctx) {
      return _buildRadioPreferenceDialog(
        ctx: ctx,
        title: 'select_language_title'.tr(),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: availableLanguages.map((code) {
            final isSelected = code == currentLanguage;
            final displayName = LocalizationService.instance.getLanguageDisplayName(code);
            return _buildPreferenceOptionTile(
              isSelected: isSelected,
              accentColor: const Color(0xFF10B981),
              title: displayName,
              trailing: Text(
                code.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  color: isSelected ? const Color(0xFF10B981) : Colors.white30,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onTap: () async {
                await LocalizationService.instance.setLanguage(code);
                if (ctx.mounted) Navigator.pop(ctx);
              },
            );
          }).toList(),
        ),
      );
    },
  );
}

/// Shows the modal dialog for selecting the primary display currency.
void showMainCurrencyPreferenceDialog(
  BuildContext context, {
  IBudgetRepository? repository,
}) {
  final currentCurrency = CurrencyRateService.instance.mainCurrency;
  final availableCurrencies = CurrencyCatalog.majorCurrencies;

  showDialog(
    context: context,
    builder: (ctx) {
      return _buildRadioPreferenceDialog(
        ctx: ctx,
        title: 'menu_main_currency'.tr(),
        content: SizedBox(
          width: 320,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: availableCurrencies.map((curr) {
                final code = curr['code']!;
                final symbol = curr['symbol']!;
                final label = curr['label']!;
                final isSelected = code == currentCurrency;
                return _buildPreferenceOptionTile(
                  isSelected: isSelected,
                  accentColor: const Color(0xFF38BDF8),
                  tileHighlightColor: const Color(0xFF0284C7).withValues(alpha: 0.15),
                  title: label,
                  trailing: Text(
                    symbol,
                    style: TextStyle(
                      fontSize: 14,
                      color: isSelected ? const Color(0xFF38BDF8) : Colors.white30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () async {
                    if (repository != null) {
                      await repository.setDatabaseMainCurrency(code);
                    } else {
                      await CurrencyRateService.instance.setMainCurrency(code);
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                );
              }).toList(),
            ),
          ),
        ),
      );
    },
  );
}

/// Shows a mandatory main currency picker with NO pre-selected option.
/// The confirm button stays disabled until the user explicitly chooses a currency.
/// Returns the selected uppercase ISO code, or `null` if cancelled.
Future<String?> showRequiredMainCurrencyDialog(
  BuildContext context, {
  String? confirmText,
}) {
  final availableCurrencies = CurrencyCatalog.majorCurrencies;
  String? selectedCurrency;

  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        return AlertDialog(
          backgroundColor: AppDialog.backgroundColor,
          shape: AppDialog.shape,
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          actionsAlignment: MainAxisAlignment.center,
          title: Center(
            child: Text(
              'select_main_currency_title'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          content: SizedBox(
            width: 320,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'select_main_currency_desc'.tr(),
                  style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.35),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: availableCurrencies.map((curr) {
                        final code = curr['code']!;
                        final symbol = curr['symbol']!;
                        final label = curr['label']!;
                        final isSelected = code == selectedCurrency;
                        return _buildPreferenceOptionTile(
                          isSelected: isSelected,
                          accentColor: AppDialog.saveColor,
                          tileHighlightColor: AppDialog.saveColor.withValues(alpha: 0.15),
                          title: label,
                          trailing: Text(
                            symbol,
                            style: TextStyle(
                              fontSize: 14,
                              color: isSelected ? AppDialog.saveColor : Colors.white30,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          onTap: () => setDialogState(() => selectedCurrency = code),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            AppDialog.cancelButton(onPressed: () => Navigator.pop(ctx, null)),
            AppDialog.primaryButton(
              text: confirmText ?? 'create_new_action'.tr(),
              backgroundColor: AppDialog.saveColor,
              onPressed: selectedCurrency == null
                  ? null
                  : () => Navigator.pop(ctx, selectedCurrency),
            ),
          ],
        );
      },
    ),
  );
}

Widget _buildRadioPreferenceDialog({
  required BuildContext ctx,
  required String title,
  required Widget content,
}) {
  return AlertDialog(
    backgroundColor: AppDialog.backgroundColor,
    shape: AppDialog.shape,
    titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
    actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
    actionsAlignment: MainAxisAlignment.center,
    title: Center(
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 18,
        ),
      ),
    ),
    content: content,
    actions: [
      AppDialog.cancelButton(
        text: 'close'.tr(),
        onPressed: () => Navigator.pop(ctx),
      ),
    ],
  );
}

Widget _buildPreferenceOptionTile({
  required bool isSelected,
  required Color accentColor,
  Color? tileHighlightColor,
  required String title,
  required Widget trailing,
  required VoidCallback onTap,
}) {
  return ListTile(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    tileColor: isSelected ? (tileHighlightColor ?? accentColor.withValues(alpha: 0.15)) : null,
    leading: Icon(
      isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
      color: isSelected ? accentColor : Colors.white38,
    ),
    title: Text(
      title,
      style: TextStyle(
        color: isSelected ? Colors.white : Colors.white70,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
    ),
    trailing: trailing,
    onTap: onTap,
  );
}
