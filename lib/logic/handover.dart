// Must produce the same output as spec/handover.ts; the golden cases in
// fixtures/handover_cases.json detect drift.
import '../models/referral.dart';

/// An entry typed in this long after the event is labelled as entered later.
const int lateEntryMinutes = 30;

/// Issues are advisory: an urgent referral can always be shared.
class ValidationIssue {
  const ValidationIssue({required this.field, required this.message, this.entryId});

  /// One of the ValidationField names in spec/types.ts.
  final String field;
  final String message;

  /// Null unless the issue belongs to one care entry.
  final String? entryId;
}

const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

// Collapsing line breaks stops free text from looking like extra handover lines.
// Only spaces are trimmed afterwards because String.trim also strips characters
// that the reference rules keep.
String _clean(String value) =>
    value.replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'^ | $'), '');

String _orNotRecorded(String value) {
  final cleaned = _clean(value);
  return cleaned.isEmpty ? 'not recorded' : cleaned;
}

/// Milliseconds on a UTC calendar, used only for arithmetic. Parsing as local
/// time would shift results across daylight-saving changes. Returns null for
/// malformed or impossible values such as 30 February.
int? parseLocalDateTime(LocalDateTime value) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})$').firstMatch(value);
  if (match == null) return null;
  final parts = [for (var i = 1; i <= 5; i++) int.parse(match.group(i)!)];
  if (parts[0] < 1900) return null;
  final date = DateTime.utc(parts[0], parts[1], parts[2], parts[3], parts[4]);
  // DateTime.utc rolls overflow into the next unit, so compare the round trip.
  return date.toIso8601String().substring(0, 16) == value ? date.millisecondsSinceEpoch : null;
}

LocalDateTime? _knownTime(CareEntry entry) {
  final occurred = entry.occurredAt;
  return occurred != null && parseLocalDateTime(occurred) != null ? occurred : null;
}

/// Entries still in force, oldest first; those with an unknown time go last.
List<CareEntry> orderEntries(Iterable<CareEntry> entries) {
  return entries.where((entry) => entry.voidedAt == null).toList()
    ..sort((a, b) {
      final first = _knownTime(a);
      final second = _knownTime(b);
      if (first == null && second != null) return 1;
      if (first != null && second == null) return -1;
      var result = (first ?? '').compareTo(second ?? '');
      if (result == 0) result = a.recordedAt.compareTo(b.recordedAt);
      if (result == 0) result = a.id.compareTo(b.id);
      return result;
    });
}

String _formatDate(LocalDateTime value) =>
    '${value.substring(8, 10)} ${_months[int.parse(value.substring(5, 7)) - 1]}';

String _formatTime(LocalDateTime value, bool withDate) {
  if (parseLocalDateTime(value) == null) return 'not recorded';
  final time = value.substring(11);
  return withDate ? '${_formatDate(value)} $time' : time;
}

String _formatFull(LocalDateTime value) {
  if (parseLocalDateTime(value) == null) return 'not recorded';
  return '${_formatDate(value)} ${value.substring(0, 4)} ${value.substring(11)}';
}

bool _spansDates(Referral referral, List<CareEntry> entries) {
  final values = <String?>[
    referral.createdAt,
    for (final entry in entries) ...[_knownTime(entry), entry.recordedAt],
  ];
  final dates = <String>{};
  for (final value in values) {
    if (value != null && parseLocalDateTime(value) != null) {
      dates.add(value.substring(0, 10));
    }
  }
  return dates.length > 1;
}

String _entryLine(CareEntry entry, bool withDate) {
  final occurred = _knownTime(entry);
  final when = occurred == null ? 'time not known' : _formatTime(occurred, withDate);
  var line = '- $when [${entry.kind.name.toUpperCase()}] ${_orNotRecorded(entry.description)}';

  // Interventions always state dose and route so a gap is visible to the reader.
  final isIntervention = entry.kind == CareKind.intervention;
  if (isIntervention || _clean(entry.dose).isNotEmpty) {
    line += ' | dose: ${_orNotRecorded(entry.dose)}';
  }
  if (isIntervention || _clean(entry.route).isNotEmpty) {
    line += ' | route: ${_orNotRecorded(entry.route)}';
  }
  if (entry.replacesId != null) line += ' (corrected entry)';

  if (occurred == null) {
    line += ' (entered ${_formatTime(entry.recordedAt, withDate)})';
  } else {
    final recorded = parseLocalDateTime(entry.recordedAt);
    final happened = parseLocalDateTime(occurred);
    if (recorded != null &&
        happened != null &&
        recorded - happened >= lateEntryMinutes * 60000) {
      line += ' (entered later, at ${_formatTime(entry.recordedAt, withDate)})';
    }
  }
  return line;
}

String _obstetricHistory(Patient patient) {
  if (patient.gravida == null && patient.para == null && patient.abortus == null) {
    return 'not recorded';
  }
  String show(int? value) => value == null ? 'not recorded' : '$value';
  return 'gravida ${show(patient.gravida)}, para ${show(patient.para)}, '
      'abortus ${show(patient.abortus)}';
}

String buildHandover(Referral referral) {
  final patient = referral.patient;
  final entries = orderEntries(referral.entries);
  final withDate = _spansDates(referral, entries);
  final age = patient.ageYears;
  final weeks = patient.gestationalWeeks;

  return [
    referral.urgent ? 'URGENT REFERRAL HANDOVER' : 'REFERRAL HANDOVER',
    'From: ${_orNotRecorded(referral.referringFacility)}',
    'Referred by: ${_orNotRecorded(referral.referringClinician)}',
    'To: ${_orNotRecorded(referral.destination)}',
    'Referral started: ${_formatFull(referral.createdAt)}',
    '',
    'PATIENT',
    'Name: ${_orNotRecorded(patient.name)}',
    'ID: ${_orNotRecorded(patient.identifier)}',
    'Age: ${age == null ? 'not recorded' : '$age years'}',
    'Obstetric history: ${_obstetricHistory(patient)}',
    'Gestation: ${weeks == null ? 'not recorded' : '$weeks weeks'}',
    'Allergies: ${_orNotRecorded(patient.allergies)}',
    '',
    'REASON FOR REFERRAL',
    _orNotRecorded(referral.reason),
    '',
    'CARE BEFORE TRANSFER',
    if (entries.isEmpty)
      '- Nothing recorded.'
    else
      for (final entry in entries) _entryLine(entry, withDate),
    '',
    'Anything not listed is unconfirmed: it may or may not have been done.',
  ].join('\n');
}

List<ValidationIssue> validateReferral(Referral referral) {
  final issues = <ValidationIssue>[];
  void add(String field, String message, [String? entryId]) {
    issues.add(ValidationIssue(field: field, message: message, entryId: entryId));
  }

  void requireText(String value, String field, String message) {
    if (_clean(value).isEmpty) add(field, message);
  }

  void checkNumber(int? value, int min, int max, String field, String label) {
    if (value == null) {
      add(field, '$label not recorded');
    } else if (value < min || value > max) {
      add(field, '$label looks wrong; check it');
    }
  }

  requireText(referral.patient.name, 'patient.name', 'Patient name not recorded');
  checkNumber(referral.patient.ageYears, 0, 120, 'patient.ageYears', 'Age');
  checkNumber(referral.patient.gestationalWeeks, 1, 45, 'patient.gestationalWeeks',
      'Gestational age');
  requireText(referral.referringFacility, 'referringFacility', 'Referring facility not recorded');
  requireText(
      referral.referringClinician, 'referringClinician', 'Referring clinician not recorded');
  requireText(referral.destination, 'destination', 'Destination not recorded');
  requireText(referral.reason, 'reason', 'Reason for referral not recorded');

  final entries = orderEntries(referral.entries);
  if (entries.isEmpty) add('entries', 'No observations or interventions recorded');

  for (final entry in entries) {
    if (_clean(entry.description).isEmpty) {
      add('entry.description', 'Description not recorded', entry.id);
    }
    if (entry.kind == CareKind.intervention) {
      if (_clean(entry.dose).isEmpty) add('entry.dose', 'Dose not recorded', entry.id);
      if (_clean(entry.route).isEmpty) add('entry.route', 'Route not recorded', entry.id);
    }
    final occurred = _knownTime(entry);
    if (occurred == null) {
      add('entry.occurredAt', 'Time not known', entry.id);
    } else if (occurred.compareTo(entry.recordedAt) > 0) {
      add('entry.occurredAt', 'Time is later than when it was entered; check it', entry.id);
    }
  }
  return issues;
}
