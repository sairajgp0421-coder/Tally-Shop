import 'currency_utils.dart';
import 'date_utils.dart';

class AppFormatters {
  static String formatCurrency(double amount) => CurrencyUtils.format(amount);
  static String formatCompactCurrency(double amount) => CurrencyUtils.formatCompact(amount);
  static String formatDate(DateTime date) => AppDateUtils.format(date);
  static String formatDateDisplay(DateTime date) => AppDateUtils.formatDisplay(date);
  static String formatFinancialYear(DateTime date) => AppDateUtils.getFinancialYear(date);
  static String formatQuantity(double qty) {
    if (qty == qty.roundToDouble()) {
      return qty.toInt().toString();
    }
    return qty.toStringAsFixed(3).replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
}
