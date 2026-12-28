// Simple exception types. Their `message` is always safe to show to the user.
class AppException implements Exception {
  final String message;
  const AppException(this.message);
  @override
  String toString() => message;
}

/// Thrown by the domain layer when a status change is not allowed.
class InvalidTransitionException extends AppException {
  const InvalidTransitionException(super.message);
}

/// Thrown when user input fails business validation.
class ValidationException extends AppException {
  const ValidationException(super.message);
}
