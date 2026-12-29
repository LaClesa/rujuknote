import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../logic/phone.dart';

/// What the app knows happened. None of these mean the hospital received it.
enum ShareOutcome {
  whatsAppOpened(
    'WhatsApp opened. Check the recipient and press send. Delivery is not confirmed.',
    handedOff: true,
  ),
  shareSheetUsed(
    'Handover passed to the share menu. Finish sending there. Delivery is not confirmed.',
    handedOff: true,
  ),
  copied(
    'Sharing is not available. The handover was copied; paste it into a message and send it.',
    handedOff: false,
  ),
  cancelled('Sharing was cancelled. Nothing was sent.', handedOff: false),
  failed(
    'Could not share or copy. Read the handover to the hospital by phone or write it down.',
    handedOff: false,
  );

  const ShareOutcome(this.message, {required this.handedOff});

  final String message;

  /// True when the text reached another app, so the referral may be marked shared.
  final bool handedOff;
}

class ShareService {
  ShareService({
    Future<bool> Function(Uri uri)? launch,
    Future<ShareResult> Function(String text)? shareText,
    Future<void> Function(String text)? copy,
  })  : _launch = launch ?? _launchApp,
        _shareText = shareText ?? _openShareSheet,
        _copy = copy ?? _copyToClipboard;

  final Future<bool> Function(Uri uri) _launch;
  final Future<ShareResult> Function(String text) _shareText;
  final Future<void> Function(String text) _copy;

  // A browser cannot send the message when WhatsApp is missing, and would pass
  // patient details to a web server, so only a non-browser app is accepted.
  static Future<bool> _launchApp(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalNonBrowserApplication);

  // SharePlus.instance requires share_plus 11 or later.
  static Future<ShareResult> _openShareSheet(String text) =>
      SharePlus.instance.share(ShareParams(text: text));

  static Future<void> _copyToClipboard(String text) =>
      Clipboard.setData(ClipboardData(text: text));

  Future<ShareOutcome> share(
    String text, {
    String phone = AppConfig.receivingWhatsAppNumber,
    String defaultCountryCode = AppConfig.defaultCountryCode,
  }) async {
    final uri = buildWhatsAppUri(phone, defaultCountryCode, text);
    if (uri != null) {
      try {
        if (await _launch(uri)) return ShareOutcome.whatsAppOpened;
      } catch (error) {
        // The URI holds patient data, so the error message is not logged.
        debugPrint('WhatsApp launch failed: ${error.runtimeType}');
      }
    }

    try {
      final result = await _shareText(text);
      return result.status == ShareResultStatus.dismissed
          ? ShareOutcome.cancelled
          : ShareOutcome.shareSheetUsed;
    } catch (error) {
      debugPrint('Share sheet failed: ${error.runtimeType}');
    }

    return copy(text);
  }

  Future<ShareOutcome> copy(String text) async {
    try {
      await _copy(text);
      return ShareOutcome.copied;
    } catch (error) {
      debugPrint('Clipboard copy failed: ${error.runtimeType}');
      return ShareOutcome.failed;
    }
  }
}
