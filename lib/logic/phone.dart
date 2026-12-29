/// Returns the digits wa.me expects (country code, no "+"), or null. A bare
/// number with neither a leading zero nor the default country code is rejected
/// because guessing could send patient data to a stranger.
String? normalisePhone(String input, String defaultCountryCode) {
  // Numbers copied from contact apps carry invisible direction marks and typographic dashes.
  var value = input
      .replaceAll(RegExp(r'[\s\u200e\u200f\u202a-\u202e\u2066-\u2069]'), '')
      .replaceAll(RegExp(r'[\u2010-\u2015]'), '-');
  // In "+62 (0)812" the bracketed zero is dialled only domestically.
  if (value.startsWith('+')) value = value.replaceFirst('(0)', '');
  if (!RegExp(r'^\+?[0-9().-]+$').hasMatch(value)) return null;

  final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
  final code =
      RegExp(r'^\+?([1-9]\d{0,2})$').firstMatch(defaultCountryCode.trim())?.group(1);

  String full;
  if (value.startsWith('+')) {
    full = digits;
  } else if (digits.startsWith('00')) {
    full = digits.substring(2);
  } else if (code == null) {
    return null;
  } else if (digits.startsWith('0')) {
    full = code + digits.substring(1);
  } else if (digits.startsWith(code)) {
    full = digits;
  } else {
    return null;
  }

  // Italy (39) is the exception where a zero after the country code is part of the number.
  if (code != null && code != '39' && full.startsWith('${code}0')) {
    full = code + full.substring(code.length + 1);
  }
  return RegExp(r'^[1-9]\d{7,14}$').hasMatch(full) ? full : null;
}

/// Null when the number cannot be trusted; the caller then falls back to the
/// share sheet, where the midwife picks the recipient.
Uri? buildWhatsAppUri(String phone, String defaultCountryCode, String text) {
  final digits = normalisePhone(phone, defaultCountryCode);
  if (digits == null) return null;
  // Uri's queryParameters would encode spaces as "+", which can reach the chat
  // literally and corrupt readings in the handover.
  return Uri.parse('https://wa.me/$digits?text=${Uri.encodeComponent(text)}');
}
