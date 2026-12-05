import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Form view for adding or editing a Business Asset (AfA / Depreciation).
/// Visual styling of fields is identical to the Add Account dialog.
class AddBusinessAssetView extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController dateController;
  final TextEditingController costController;
  final TextEditingController monthsController;
  final TextEditingController percentController;
  final TextEditingController noteController;
  final String currency;
  final VoidCallback onPickDate;
  final VoidCallback onChanged;

  const AddBusinessAssetView({
    super.key,
    required this.nameController,
    required this.dateController,
    required this.costController,
    required this.monthsController,
    required this.percentController,
    required this.noteController,
    required this.currency,
    required this.onPickDate,
    required this.onChanged,
  });

  static const Color _accentColor = Color(0xFFF59E0B); // Amber
  static const Color _fieldFillColor = Color(0xFF0F172A);

  InputDecoration _buildInputDecoration({
    required String hintText,
    String? suffixText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
      filled: true,
      fillColor: _fieldFillColor,
      suffixText: suffixText,
      suffixIcon: suffixIcon,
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
                // Asset Name
                const Text(
                  'Назва активу',
                  style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: nameController,
                  autofocus: true,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  onChanged: (_) => onChanged(),
                  decoration: _buildInputDecoration(
                    hintText: 'наприклад: Mac Mini M4 Pro, Монітор 4K',
                  ),
                ),
                const SizedBox(height: 14),

                // Date and Cost Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Purchase Date
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Дата придбання',
                            style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          InkWell(
                            onTap: onPickDate,
                            borderRadius: BorderRadius.circular(12),
                            child: IgnorePointer(
                              child: TextField(
                                controller: dateController,
                                style: const TextStyle(color: Colors.white, fontSize: 15),
                                decoration: _buildInputDecoration(
                                  hintText: '2026-10-15',
                                  suffixIcon: const Icon(Icons.calendar_today, size: 18, color: _accentColor),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Initial Cost
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Вартість ($currency)',
                            style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: costController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'^\d*[\.,]?\d*')),
                            ],
                            style: const TextStyle(color: Colors.white, fontSize: 15),
                            onChanged: (_) => onChanged(),
                            decoration: _buildInputDecoration(
                              hintText: '0.00',
                              suffixText: currency,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Useful Life Months
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Строк амортизації (місяців)',
                      style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${(int.tryParse(monthsController.text) ?? 36) ~/ 12} роки/років',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: monthsController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  onChanged: (_) => onChanged(),
                  decoration: _buildInputDecoration(
                    hintText: '36',
                    suffixText: 'міс',
                  ),
                ),
                const SizedBox(height: 8),

                // Quick selection chips for months
                Row(
                  children: [
                    _buildQuickChip(
                      label: '12 міс (1 р)',
                      isSelected: monthsController.text == '12',
                      onTap: () {
                        monthsController.text = '12';
                        onChanged();
                      },
                    ),
                    const SizedBox(width: 6),
                    _buildQuickChip(
                      label: '24 міс (2 р)',
                      isSelected: monthsController.text == '24',
                      onTap: () {
                        monthsController.text = '24';
                        onChanged();
                      },
                    ),
                    const SizedBox(width: 6),
                    _buildQuickChip(
                      label: '36 міс (ПК)',
                      isSelected: monthsController.text == '36',
                      onTap: () {
                        monthsController.text = '36';
                        onChanged();
                      },
                    ),
                    const SizedBox(width: 6),
                    _buildQuickChip(
                      label: '60 міс (5 р)',
                      isSelected: monthsController.text == '60',
                      onTap: () {
                        monthsController.text = '60';
                        onChanged();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Business allocation percentage
                const Text(
                  'Частка використання для бізнесу (%)',
                  style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: percentController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  onChanged: (_) => onChanged(),
                  decoration: _buildInputDecoration(
                    hintText: '100',
                    suffixText: '%',
                  ),
                ),
                const SizedBox(height: 8),

                // Quick selection chips for business percentage
                Row(
                  children: [
                    _buildQuickChip(
                      label: '100% (Повністю бізнес)',
                      isSelected: percentController.text == '100',
                      onTap: () {
                        percentController.text = '100';
                        onChanged();
                      },
                    ),
                    const SizedBox(width: 6),
                    _buildQuickChip(
                      label: '80%',
                      isSelected: percentController.text == '80',
                      onTap: () {
                        percentController.text = '80';
                        onChanged();
                      },
                    ),
                    const SizedBox(width: 6),
                    _buildQuickChip(
                      label: '50% (Змішане)',
                      isSelected: percentController.text == '50',
                      onTap: () {
                        percentController.text = '50';
                        onChanged();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Notes
                const Text(
                  'Примітки (опціонально)',
                  style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: noteController,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  onChanged: (_) => onChanged(),
                  decoration: _buildInputDecoration(
                    hintText: 'Серійний номер або номер чека',
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? _accentColor.withValues(alpha: 0.2) : _fieldFillColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? _accentColor : Colors.white12,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? Colors.white : Colors.white70,
            ),
          ),
        ),
      ),
    );
  }
}
