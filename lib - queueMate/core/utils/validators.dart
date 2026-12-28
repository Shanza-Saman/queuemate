// Form validators. Each returns null when the value is valid.
class Validators {
  static String? email(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return 'Email is required';
    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
    return ok ? null : 'Enter a valid email address';
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'Password is required';
    if (v.length < 6) return 'Password must be at least 6 characters';
    return null;
  }

  static String? name(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return 'Patient name is required';
    if (value.length < 2) return 'Name is too short';
    return null;
  }

  static String? age(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return 'Age is required';
    final n = int.tryParse(value);
    if (n == null) return 'Enter a valid number';
    if (n < 0 || n > 120) return 'Age must be between 0 and 120';
    return null;
  }

  /// Contact number is optional: empty is fine, otherwise 7-15 digits.
  static String? optionalPhone(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return null;
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    final onlyAllowed = RegExp(r'^[0-9+\-\s()]+$').hasMatch(value);
    if (!onlyAllowed || digits.length < 7 || digits.length > 15) {
      return 'Enter a valid phone number';
    }
    return null;
  }
}
