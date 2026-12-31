/// Pure-Dart validation helpers for registration, login, and profile updates.
class AuthValidator {
  const AuthValidator._();

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _vnPhoneRegex = RegExp(r'^0\d{9,10}$');

  /// Normalizes Vietnamese phone numbers, converting `+84` or `84` prefixes
  /// into local `0xxxxxxxxx` format and stripping spaces/dashes/dots.
  static String normalizePhone(String phone) {
    var cleaned = phone.replaceAll(RegExp(r'[\s\-\.\(\)]'), '').trim();
    if (cleaned.startsWith('+84')) {
      cleaned = '0${cleaned.substring(3)}';
    } else if (cleaned.startsWith('84') && cleaned.length >= 11) {
      cleaned = '0${cleaned.substring(2)}';
    }
    return cleaned;
  }

  /// Returns true when [identifier] looks like an email address rather than a phone number.
  static bool isEmailIdentifier(String identifier) =>
      identifier.trim().contains('@');

  static String? validateLogin({
    required String identifier,
    required String password,
  }) {
    final trimmed = identifier.trim();
    if (trimmed.isEmpty) {
      return 'Vui lòng nhập Email hoặc Số điện thoại.';
    }
    if (isEmailIdentifier(trimmed)) {
      if (!_emailRegex.hasMatch(trimmed.toLowerCase())) {
        return 'Email không hợp lệ.';
      }
    } else {
      final cleanPhone = normalizePhone(trimmed);
      if (!_vnPhoneRegex.hasMatch(cleanPhone)) {
        return 'Số điện thoại Việt Nam cần 10–11 chữ số bắt đầu bằng 0.';
      }
    }
    if (password.length < 6) {
      return 'Mật khẩu cần ít nhất 6 ký tự.';
    }
    return null;
  }

  static String? validateRegistration({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String confirmPassword,
  }) {
    if (fullName.trim().length < 2) {
      return 'Vui lòng nhập họ tên (ít nhất 2 ký tự).';
    }
    final cleanEmail = email.trim().toLowerCase();
    if (!_emailRegex.hasMatch(cleanEmail)) {
      return 'Email không hợp lệ.';
    }
    final cleanPhone = normalizePhone(phone);
    if (!_vnPhoneRegex.hasMatch(cleanPhone)) {
      return 'Số điện thoại Việt Nam cần 10–11 chữ số bắt đầu bằng 0.';
    }
    if (password.length < 6) {
      return 'Mật khẩu cần ít nhất 6 ký tự.';
    }
    if (password != confirmPassword) {
      return 'Mật khẩu xác nhận không khớp.';
    }
    return null;
  }

  static String? validatePasswordChange({
    required String currentPassword,
    required String newPassword,
    required String confirmNewPassword,
  }) {
    if (currentPassword.length < 6) {
      return 'Mật khẩu hiện tại không hợp lệ.';
    }
    if (newPassword.length < 6) {
      return 'Mật khẩu mới cần ít nhất 6 ký tự.';
    }
    if (newPassword == currentPassword) {
      return 'Mật khẩu mới phải khác mật khẩu hiện tại.';
    }
    if (newPassword != confirmNewPassword) {
      return 'Mật khẩu xác nhận không khớp.';
    }
    return null;
  }

  static String? validateProfileUpdate({
    required String fullName,
    required String phone,
  }) {
    if (fullName.trim().length < 2) {
      return 'Vui lòng nhập họ tên (ít nhất 2 ký tự).';
    }
    final cleanPhone = normalizePhone(phone);
    if (!_vnPhoneRegex.hasMatch(cleanPhone)) {
      return 'Số điện thoại Việt Nam cần 10–11 chữ số bắt đầu bằng 0.';
    }
    return null;
  }
}
