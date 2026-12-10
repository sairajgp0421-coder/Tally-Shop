/// Centralized form validation logic
class Validators {
  static String? required(String? value, [String message = 'This field is required']) {
    if (value == null || value.trim().isEmpty) {
      return message;
    }
    return null;
  }

  static String? positiveAmount(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter an amount';
    }
    final cleaned = value.replaceAll('₹', '').replaceAll(',', '').trim();
    final amount = double.tryParse(cleaned);
    if (amount == null) {
      return 'Enter a valid numeric amount';
    }
    if (amount <= 0) {
      return 'Amount must be greater than 0';
    }
    return null;
  }

  /// 15-character GSTIN validator (e.g. 27AAAAA0000A1Z5)
  static String? gstin(String? value) {
    if (value == null || value.trim().isEmpty) return null; // Optional
    final clean = value.trim().toUpperCase();
    final regex = RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$');
    if (!regex.hasMatch(clean)) {
      return 'Enter a valid 15-digit GSTIN (e.g. 27AAAAA0000A1Z5)';
    }
    return null;
  }

  /// Indian Mobile Number Validator (10 digits starting with 6,7,8,9)
  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) return null; // Optional
    final clean = value.replaceAll(RegExp(r'[\s\-+]'), '');
    final tenDigit = clean.length > 10 ? clean.substring(clean.length - 10) : clean;
    final regex = RegExp(r'^[6-9]\d{9}$');
    if (!regex.hasMatch(tenDigit)) {
      return 'Enter a valid 10-digit mobile number';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) return null; // Optional
    final regex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!regex.hasMatch(value.trim())) {
      return 'Enter a valid email address';
    }
    return null;
  }
}
