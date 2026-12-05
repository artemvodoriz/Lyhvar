/// Pure Dart constants for the 3 primary application colors.
/// Safe to import in console applications and server-side Dart without Flutter dependencies.
class AppColors {
  /// Red for Expenses
  static const String expenseHex = '#EF4444';

  /// Green for Income
  static const String incomeHex = '#10B981';

  /// Blue for Transfers
  static const String transferHex = '#3B82F6';

  /// Luminescent Sky Blue for Accounts
  static const String accountHex = '#38BDF8';

  /// Returns the standardized hex string for a category based on whether it is income, expense, or transfer.
  static String hexForCategory({required bool isIncome, bool isTransfer = false}) {
    if (isTransfer) return transferHex;
    return isIncome ? incomeHex : expenseHex;
  }

  /// Returns the standardized hex string for transfers.
  static String hexForTransfer() => transferHex;

  /// Returns the standardized hex string for accounts.
  static String hexForAccount() => accountHex;
}
