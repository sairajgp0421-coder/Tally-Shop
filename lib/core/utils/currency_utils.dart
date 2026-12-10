import 'package:intl/intl.dart';

/// Centralized Currency Utilities for Indian Rupees (INR)
class CurrencyUtils {
  static final NumberFormat _inrFormatter = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹ ',
    decimalDigits: 2,
  );

  static final NumberFormat _compactInrFormatter = NumberFormat.compactCurrency(
    locale: 'en_IN',
    symbol: '₹ ',
    decimalDigits: 1,
  );

  /// Format as Indian Rupees: 1500 -> ₹ 1,500.00
  static String format(double amount) {
    return _inrFormatter.format(amount);
  }

  /// Alias for format
  static String formatCurrency(double amount) => format(amount);

  /// Compact representation for dashboard cards: 150000 -> ₹ 1.5 Lakh
  static String formatCompact(double amount) {
    return _compactInrFormatter.format(amount);
  }

  /// Parse user-entered string back to double
  static double parse(String value) {
    final cleaned = value.replaceAll('₹', '').replaceAll(',', '').trim();
    return double.tryParse(cleaned) ?? 0.0;
  }
}

/// Helper function directly matching spec: formatCurrency(1500) -> "₹ 1,500.00"
String formatCurrency(double amount) => CurrencyUtils.format(amount);
