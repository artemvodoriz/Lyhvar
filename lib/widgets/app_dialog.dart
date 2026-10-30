import 'package:flutter/material.dart';
import '../services/localization_service.dart';

/// Centralized factory and styling for all modal dialogs and their buttons in Lyhvar.
/// Enforces the single source of truth defined in DESIGN_SYSTEM.md.
class AppDialog {
  static const Color backgroundColor = Color(0xFF1E293B);
  static const Color inputBackgroundColor = Color(0xFF0F172A);
  static const Color cancelColor = Color(0xFF334155);
  static const Color saveColor = Color(0xFF10B981);
  static const Color businessColor = Color(0xFF38BDF8);
  static const Color warningColor = Color(0xFFF59E0B);
  static const Color dangerColor = Color(0xFFEF4444);

  static final ShapeBorder shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
  );

  /// Symmetrical Cancel/Dismiss button
  static Widget cancelButton({
    String? text,
    required VoidCallback? onPressed,
    Size minimumSize = const Size(110, 42),
  }) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: cancelColor,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        minimumSize: minimumSize,
      ),
      onPressed: onPressed,
      child: Text(
        text ?? 'cancel'.tr(),
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      ),
    );
  }

  /// Symmetrical Primary/Confirm/Save button
  static Widget primaryButton({
    required String text,
    required VoidCallback? onPressed,
    Color backgroundColor = saveColor,
    Color foregroundColor = Colors.white,
    Size minimumSize = const Size(110, 42),
    Widget? icon,
  }) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: backgroundColor,
        foregroundColor: foregroundColor,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        minimumSize: minimumSize,
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            icon,
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: TextStyle(color: foregroundColor, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  /// Standard InputDecoration for dialog TextFields
  static InputDecoration inputDecoration({
    required String hintText,
    String? suffixText,
    Color focusedBorderColor = saveColor,
    Widget? prefixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
      suffixText: suffixText,
      suffixStyle: const TextStyle(color: Colors.white54, fontSize: 14),
      prefixIcon: prefixIcon,
      filled: true,
      fillColor: inputBackgroundColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
        borderSide: BorderSide(color: focusedBorderColor, width: 1.5),
      ),
    );
  }
}

