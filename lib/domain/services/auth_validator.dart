/// Pure-Dart validation helpers for registration and login forms.
class AuthValidator {
  const AuthValidator._();

  static String normalizePhone(String phone) =>
      phone.replaceAll(RegExp(r'[\s\-]'), '').trim();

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
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(cleanEmail)) {
      return 'Email không hợp lệ.';
    }
    final cleanPhone = normalizePhone(phone);
    if (!RegExp(r'^0\d{9,10}$').hasMatch(cleanPhone)) {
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
}
