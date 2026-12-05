import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/currency_catalog.dart';
import '../services/localization_service.dart';

/// Form view for adding or editing a Tax / Operational Allowance.
/// Visual styling of fields is identical to the Add Account dialog.
class AddTaxAllowanceView extends StatelessWidget {
  final TextEditingController titleController;
  final TextEditingController quantityController;
  final TextEditingController rateController;
  final TextEditingController noteController;
  final String unitType;
  final String unitLabel;
  final String currency;
  final ValueChanged<String> onUnitTypeChanged;
  final ValueChanged<String> onCurrencyChanged;
  final VoidCallback onChanged;

  const AddTaxAllowanceView({
    super.key,
    required this.titleController,
    required this.quantityController,
    required this.rateController,
    required this.noteController,
    required this.unitType,
    required this.unitLabel,
    required this.currency,
    required this.onUnitTypeChanged,
    required this.onCurrencyChanged,
    required this.onChanged,
  });

  static const Color _accentColor = Color(0xFF38BDF8); // Cyan
  static const Color _fieldFillColor = Color(0xFF0F172A);

  InputDecoration _buildInputDecoration({
    required String hintText,
    String? suffixText,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
      filled: true,
      fillColor: _fieldFillColor,
      suffixText: suffixText,
      suffixStyle: const TextStyle(color: _accentColor, fontWeight: FontWeight.bold, fontSize: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white12),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _accentColor, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = CurrencyCatalog.getSymbol(currency);

    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Unit Type Selector (without country specific tags)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: _fieldFillColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    children: [
                      _buildTypeSegment(
                        label: 'unit_days'.tr(),
                        type: 'days',
                        isSelected: unitType == 'days',
                      ),
                      _buildTypeSegment(
                        label: 'unit_distance'.tr(),
                        type: 'distance',
                        isSelected: unitType == 'distance',
                      ),
                      _buildTypeSegment(
                        label: 'unit_hours'.tr(),
                        type: 'hours',
                        isSelected: unitType == 'hours',
                      ),
                      _buildTypeSegment(
                        label: 'unit_flat'.tr(),
                        type: 'flat',
                        isSelected: unitType == 'flat',
                      ),
                    ],
                  ),
                ),

                // Title field (starts blank with hint disappearing on focus/type)
                Text(
                  'allowance_title_label'.tr(),
                  style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: titleController,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  onChanged: (_) => onChanged(),
                  decoration: _buildInputDecoration(hintText: 'allowance_title_hint'.tr()),
                ),
                const SizedBox(height: 14),

                // Quantity, Rate, and Currency row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Quantity
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'quantity_label'.tr(),
                            style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: quantityController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'^\d*[\.,]?\d*')),
                            ],
                            style: const TextStyle(color: Colors.white, fontSize: 15),
                            onChanged: (_) => onChanged(),
                            decoration: _buildInputDecoration(
                              hintText: unitType == 'days' ? '18' : '10',
                              suffixText: unitLabel,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Rate
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'rate_label'.tr(),
                            style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: rateController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'^\d*[\.,]?\d*')),
                            ],
                            style: const TextStyle(color: Colors.white, fontSize: 15),
                            onChanged: (_) => onChanged(),
                            decoration: _buildInputDecoration(
                              hintText: '6.00',
                              suffixText: currencySymbol,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Currency Dropdown
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'currency_label'.tr(),
                            style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            initialValue: currency,
                            dropdownColor: const Color(0xFF1E293B),
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                            icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: _fieldFillColor,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.white12),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.white12),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: _accentColor, width: 1.5),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                            ),
                            items: CurrencyCatalog.majorCurrencies.map((c) {
                              final code = c['code']!;
                              return DropdownMenuItem<String>(
                                value: code,
                                child: Text(
                                  code,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                onCurrencyChanged(val);
                                onChanged();
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Notes field
                Text(
                  'notes_optional_label'.tr(),
                  style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: noteController,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  onChanged: (_) => onChanged(),
                  decoration: _buildInputDecoration(hintText: 'allowance_notes_hint'.tr()),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTypeSegment({
    required String label,
    required String type,
    required bool isSelected,
  }) {
    return Expanded(
      child: InkWell(
        onTap: () => onUnitTypeChanged(type),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? _accentColor.withValues(alpha: 0.2) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: isSelected ? Border.all(color: _accentColor, width: 1.5) : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? Colors.white : Colors.white60,
            ),
          ),
        ),
      ),
    );
  }
}
