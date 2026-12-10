import 'package:intl/intl.dart';

/// Centralized Date Utilities with Indian Fiscal Year support
class AppDateUtils {
  static final DateFormat _ddMMyyyy = DateFormat('dd-MM-yyyy');
  static final DateFormat _displayDate = DateFormat('dd MMM yyyy');
  static final DateFormat _dateTime = DateFormat('dd-MM-yyyy hh:mm a');

  static String format(DateTime date) {
    return _ddMMyyyy.format(date);
  }

  static String formatDisplay(DateTime date) {
    return _displayDate.format(date);
  }

  static String formatWithTime(DateTime date) {
    return _dateTime.format(date);
  }

  /// Indian Financial Year (April 1 to March 31): e.g. FY 2026-27
  static String getFinancialYear(DateTime date) {
    final year = date.year;
    if (date.month >= 4) {
      return 'FY $year-${(year + 1).toString().substring(2)}';
    } else {
      return 'FY ${year - 1}-${year.toString().substring(2)}';
    }
  }
}

String formatDate(DateTime date) => AppDateUtils.format(date);
String formatFinancialYear(DateTime date) => AppDateUtils.getFinancialYear(date);
