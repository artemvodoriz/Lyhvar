/// Utility helper for budget month operations (calculating adjacent month IDs and Ukrainian titles).
class MonthHelper {
  /// Returns the chronological previous month ID in YYYY-MM format.
  /// e.g. '2026-01' -> '2025-12', '2026-10' -> '2026-09'.
  static String getPreviousMonthId(String monthId) {
    final parts = monthId.split('-');
    if (parts.length != 2) return monthId;
    int year = int.tryParse(parts[0]) ?? DateTime.now().year;
    int month = int.tryParse(parts[1]) ?? DateTime.now().month;
    if (month == 1) {
      year--;
      month = 12;
    } else {
      month--;
    }
    return '$year-${month.toString().padLeft(2, '0')}';
  }

  /// Returns the chronological next month ID in YYYY-MM format.
  /// e.g. '2025-12' -> '2026-01', '2026-10' -> '2026-11'.
  static String getNextMonthId(String monthId) {
    final parts = monthId.split('-');
    if (parts.length != 2) return monthId;
    int year = int.tryParse(parts[0]) ?? DateTime.now().year;
    int month = int.tryParse(parts[1]) ?? DateTime.now().month;
    if (month == 12) {
      year++;
      month = 1;
    } else {
      month++;
    }
    return '$year-${month.toString().padLeft(2, '0')}';
  }

  /// Returns Ukrainian title for a given month ID, e.g. 'Жовтень 2026'.
  static String getMonthTitle(String monthId) {
    const uaMonths = [
      '', 'Січень', 'Лютий', 'Березень', 'Квітень', 'Травень', 'Червень',
      'Липень', 'Серпень', 'Вересень', 'Жовтень', 'Листопад', 'Грудень'
    ];
    final parts = monthId.split('-');
    if (parts.length != 2) return monthId;
    final m = int.tryParse(parts[1]) ?? 0;
    final y = parts[0];
    if (m >= 1 && m <= 12) {
      return '${uaMonths[m]} $y';
    }
    return monthId;
  }
}

