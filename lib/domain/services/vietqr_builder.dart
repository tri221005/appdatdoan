import '../models/payment.dart';

/// Builds a spec-compliant EMVCo / NAPAS VietQR payload string with CRC-16/CCITT-FALSE.
class VietQrBuilder {
  const VietQrBuilder();

  static const String merchantAccountNumber = '0011008889999';
  static const String merchantAccountHolder = 'CONG TY TNHH BEPNHANH';

  String buildPayload({
    required VietnameseBank bank,
    required int amountVnd,
    required String reference,
    String accountNumber = merchantAccountNumber,
  }) {
    final sanitizedRef = _sanitizeAscii(reference);
    final sanitizedAccount = _sanitizeAscii(accountNumber);

    // NAPAS VietQR Consumer Account Information (Tag 38).
    final beneficiary = _tlv('00', bank.napasBin) + _tlv('01', sanitizedAccount);
    final napasMerchant = _tlv('00', 'A000000727') +
        _tlv('01', beneficiary) +
        _tlv('02', 'QRIBFTTA');

    final buffer = StringBuffer()
      ..write(_tlv('00', '01')) // Payload Format Indicator
      ..write(_tlv('01', '12')) // Dynamic QR (one-time order amount)
      ..write(_tlv('38', napasMerchant))
      ..write(_tlv('53', '704')) // Currency: VND (ISO 4217)
      ..write(amountVnd > 0 ? _tlv('54', '$amountVnd') : '')
      ..write(_tlv('58', 'VN'))
      ..write(_tlv('62', _tlv('08', sanitizedRef)))
      ..write('6304'); // CRC tag + length

    final body = buffer.toString();
    final crc = crc16CcittFalse(body);
    return '$body$crc';
  }

  /// Standard EMVCo CRC-16/CCITT-FALSE (poly 0x1021, init 0xFFFF).
  String crc16CcittFalse(String input) {
    var crc = 0xFFFF;
    for (final unit in input.codeUnits) {
      crc ^= (unit & 0xFF) << 8;
      for (var bit = 0; bit < 8; bit++) {
        if ((crc & 0x8000) != 0) {
          crc = ((crc << 1) ^ 0x1021) & 0xFFFF;
        } else {
          crc = (crc << 1) & 0xFFFF;
        }
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }

  /// Verifies that [payload] ends with a valid EMVCo CRC-16/CCITT-FALSE tag (`6304` + 4 hex chars).
  bool verifyCrc(String payload) {
    if (payload.length < 8) return false;
    final body = payload.substring(0, payload.length - 4);
    if (!body.endsWith('6304')) return false;
    final embeddedCrc = payload.substring(payload.length - 4).toUpperCase();
    return embeddedCrc == crc16CcittFalse(body);
  }

  String _tlv(String tag, String value) {
    final len = value.length.toString().padLeft(2, '0');
    return '$tag$len$value';
  }

  String _sanitizeAscii(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^A-Za-z0-9 ]'), '').trim();
    return cleaned.length > 40 ? cleaned.substring(0, 40) : cleaned;
  }
}

