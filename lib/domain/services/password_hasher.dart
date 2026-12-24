import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Salted PBKDF2-HMAC-SHA256 password hasher (pure Dart, zero plaintext storage).
class PasswordHasher {
  const PasswordHasher({this.iterations = 10000});

  final int iterations;

  String generateSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  /// Returns `pbkdf2$<iterations>$<salt>$<hashBase64>`.
  String hashPassword(String password, {String? salt}) {
    final useSalt = salt ?? generateSalt();
    final derived = _pbkdf2HmacSha256(
      password: utf8.encode(password),
      salt: utf8.encode(useSalt),
      iterations: iterations,
      keyLength: 32,
    );
    return 'pbkdf2\$$iterations\$$useSalt\$${base64UrlEncode(derived)}';
  }

  bool verifyPassword(String password, String storedHash) {
    final parts = storedHash.split(r'$');
    if (parts.length != 4 || parts[0] != 'pbkdf2') return false;
    final parsedIterations = int.tryParse(parts[1]);
    if (parsedIterations == null || parsedIterations <= 0) return false;
    final salt = parts[2];
    final expected = parts[3];
    final actualBytes = _pbkdf2HmacSha256(
      password: utf8.encode(password),
      salt: utf8.encode(salt),
      iterations: parsedIterations,
      keyLength: 32,
    );
    return _constantTimeEquals(base64UrlEncode(actualBytes), expected);
  }

  Uint8List _pbkdf2HmacSha256({
    required List<int> password,
    required List<int> salt,
    required int iterations,
    required int keyLength,
  }) {
    final hmac = Hmac(sha256, password);
    const hashLen = 32;
    final blocks = (keyLength + hashLen - 1) ~/ hashLen;
    final out = BytesBuilder(copy: false);

    for (var block = 1; block <= blocks; block++) {
      final saltWithIndex = Uint8List(salt.length + 4)
        ..setRange(0, salt.length, salt)
        ..[salt.length] = (block >> 24) & 0xff
        ..[salt.length + 1] = (block >> 16) & 0xff
        ..[salt.length + 2] = (block >> 8) & 0xff
        ..[salt.length + 3] = block & 0xff;

      var u = Uint8List.fromList(hmac.convert(saltWithIndex).bytes);
      final t = Uint8List.fromList(u);

      for (var i = 1; i < iterations; i++) {
        u = Uint8List.fromList(hmac.convert(u).bytes);
        for (var j = 0; j < hashLen; j++) {
          t[j] ^= u[j];
        }
      }
      out.add(t);
    }

    return Uint8List.sublistView(out.toBytes(), 0, keyLength);
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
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
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(cleanEmail)) {
      return 'Email không hợp lệ.';
    }
    final cleanPhone = phone.replaceAll(RegExp(r'[\s\-]'), '');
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

