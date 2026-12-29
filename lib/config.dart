/// Values compiled in with --dart-define-from-file=.env.
///
/// Every default is empty: a made-up facility, clinician, country code or number
/// could end up in a real handover or send patient data to a stranger.
abstract final class AppConfig {
  // fromEnvironment is only reliable in a const context.
  static const String facilityName = String.fromEnvironment('FACILITY_NAME');
  static const String midwifeName = String.fromEnvironment('MIDWIFE_NAME');
  static const String defaultCountryCode = String.fromEnvironment('DEFAULT_COUNTRY_CODE');
  static const String receivingWhatsAppNumber =
      String.fromEnvironment('RECEIVING_WHATSAPP_NUMBER');
}
