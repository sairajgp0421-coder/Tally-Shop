/// Centralized Error Handling Foundation
/// Converts low-level exceptions into human-readable messages for the UI.
abstract class AppException implements Exception {
  final String message;
  final String? code;
  final dynamic originalError;

  const AppException(this.message, {this.code, this.originalError});

  @override
  String toString() => message;
}

class NetworkException extends AppException {
  const NetworkException([
    super.message = 'Unable to connect to the server. Please check your network connection.',
  ]);
}

class DatabaseException extends AppException {
  const DatabaseException(super.message, {super.code, super.originalError});
}

class ValidationException extends AppException {
  const ValidationException(super.message);
}

class AuthenticationException extends AppException {
  const AuthenticationException([
    super.message = 'Authentication failed or session expired. Please sign in again.',
  ]);
}

class UnknownException extends AppException {
  const UnknownException([
    super.message = 'An unexpected system error occurred. Please try again.',
  ]);
}
