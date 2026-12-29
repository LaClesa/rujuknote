import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rujuknote/logic/handover.dart';
import 'package:rujuknote/logic/phone.dart';
import 'package:rujuknote/models/referral.dart';

void main() {
  // flutter test runs from the package root.
  final golden = jsonDecode(
    File('fixtures/handover_cases.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final handoverCases = (golden['handover'] as List).cast<Map<String, dynamic>>();
  final phoneCases = (golden['phone'] as List).cast<Map<String, dynamic>>();

  test('golden file is not empty', () {
    expect(handoverCases, isNotEmpty);
    expect(phoneCases, isNotEmpty);
  });

  group('handover golden cases', () {
    for (final golden in handoverCases) {
      final name = golden['name'] as String;
      Referral load() => Referral.fromJson(golden['referral'] as Map<String, dynamic>);

      test('$name: stored JSON shape survives a round trip', () {
        expect(jsonDecode(jsonEncode(load().toJson())), golden['referral']);
      });

      test('$name: entry order', () {
        expect(
          orderEntries(load().entries).map((entry) => entry.id).toList(),
          golden['expectedOrder'],
        );
      });

      test('$name: handover text', () {
        expect(buildHandover(load()).split('\n'), golden['expectedLines']);
      });

      test('$name: validation issues', () {
        final issues = [
          for (final issue in validateReferral(load()))
            {'field': issue.field, 'message': issue.message, 'entryId': issue.entryId},
        ];
        expect(issues, golden['expectedIssues']);
      });
    }
  });

  test('impossible and malformed times are rejected', () {
    for (final value in [
      '2026-02-30T09:00',
      '2026-12-28T24:00',
      '2026-12-28 09:00',
      '1899-12-31T23:59',
      '',
    ]) {
      expect(parseLocalDateTime(value), isNull, reason: value);
    }
    expect(parseLocalDateTime('2028-02-29T00:00'), isNotNull);
  });

  group('phone golden cases', () {
    for (final golden in phoneCases) {
      test(golden['name'] as String, () {
        expect(
          normalisePhone(golden['input'] as String, golden['countryCode'] as String),
          golden['expected'],
        );
      });
    }
  });

  group('WhatsApp link', () {
    test('keeps spaces, plus signs, ampersands and line breaks intact', () {
      const text = 'BP 170/110 + oedema & headache #2\n100% oxygen';
      final uri = buildWhatsAppUri('0812-3456-7890', '62', text)!;

      expect(uri.scheme, 'https');
      expect(uri.host, 'wa.me');
      expect(uri.path, '/6281234567890');
      expect(uri.query, isNot(contains('+')));
      expect(uri.queryParameters, {'text': text});
      expect(uri.hasFragment, isFalse);
    });

    test('is not built for a number that cannot be trusted', () {
      expect(buildWhatsAppUri('81234567890', '62', 'text'), isNull);
    });
  });
}
