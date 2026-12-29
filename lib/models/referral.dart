/// Wall-clock time as "YYYY-MM-DDTHH:mm" with no zone, matching spec/types.ts.
/// It is kept as text so a device time zone change can never shift a clinical
/// time, and so string order equals chronological order.
typedef LocalDateTime = String;

LocalDateTime toLocalDateTime(DateTime value) {
  String pad(int part, [int width = 2]) => part.toString().padLeft(width, '0');
  return '${pad(value.year, 4)}-${pad(value.month)}-${pad(value.day)}'
      'T${pad(value.hour)}:${pad(value.minute)}';
}

enum ReferralStatus { draft, shared }

enum CareKind { observation, intervention }

// Lets copyWith tell "leave unchanged" apart from "clear to null".
const Object _keep = Object();

// A missing key is treated as damage, even for nullable fields: reading a lost
// voidedAt as null would bring a withdrawn entry back into the handover.
T _read<T>(Map<String, dynamic> json, String key) {
  final Object? value = json[key];
  if (!json.containsKey(key) || value is! T) {
    throw FormatException('Missing or invalid field "$key"');
  }
  return value as T;
}

T _readEnum<T extends Enum>(Map<String, dynamic> json, String key, List<T> values) {
  final name = _read<String>(json, key);
  for (final value in values) {
    if (value.name == name) return value;
  }
  throw FormatException('Unknown value for "$key"');
}

/// Empty strings and nulls mean "not recorded", never "none" or zero.
class Patient {
  const Patient({
    this.name = '',
    this.identifier = '',
    this.ageYears,
    this.gravida,
    this.para,
    this.abortus,
    this.gestationalWeeks,
    this.allergies = '',
  });

  factory Patient.fromJson(Map<String, dynamic> json) => Patient(
        name: _read<String>(json, 'name'),
        identifier: _read<String>(json, 'identifier'),
        ageYears: _read<int?>(json, 'ageYears'),
        gravida: _read<int?>(json, 'gravida'),
        para: _read<int?>(json, 'para'),
        abortus: _read<int?>(json, 'abortus'),
        gestationalWeeks: _read<int?>(json, 'gestationalWeeks'),
        allergies: _read<String>(json, 'allergies'),
      );

  final String name;
  final String identifier;
  final int? ageYears;
  final int? gravida;
  final int? para;
  final int? abortus;
  final int? gestationalWeeks;
  final String allergies;

  Patient copyWith({
    String? name,
    String? identifier,
    Object? ageYears = _keep,
    Object? gravida = _keep,
    Object? para = _keep,
    Object? abortus = _keep,
    Object? gestationalWeeks = _keep,
    String? allergies,
  }) =>
      Patient(
        name: name ?? this.name,
        identifier: identifier ?? this.identifier,
        ageYears: identical(ageYears, _keep) ? this.ageYears : ageYears as int?,
        gravida: identical(gravida, _keep) ? this.gravida : gravida as int?,
        para: identical(para, _keep) ? this.para : para as int?,
        abortus: identical(abortus, _keep) ? this.abortus : abortus as int?,
        gestationalWeeks: identical(gestationalWeeks, _keep)
            ? this.gestationalWeeks
            : gestationalWeeks as int?,
        allergies: allergies ?? this.allergies,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'identifier': identifier,
        'ageYears': ageYears,
        'gravida': gravida,
        'para': para,
        'abortus': abortus,
        'gestationalWeeks': gestationalWeeks,
        'allergies': allergies,
      };
}

class CareEntry {
  const CareEntry({
    required this.id,
    required this.kind,
    this.description = '',
    this.dose = '',
    this.route = '',
    this.occurredAt,
    required this.recordedAt,
    this.replacesId,
    this.voidedAt,
  });

  factory CareEntry.fromJson(Map<String, dynamic> json) => CareEntry(
        id: _read<String>(json, 'id'),
        kind: _readEnum(json, 'kind', CareKind.values),
        description: _read<String>(json, 'description'),
        dose: _read<String>(json, 'dose'),
        route: _read<String>(json, 'route'),
        occurredAt: _read<String?>(json, 'occurredAt'),
        recordedAt: _read<String>(json, 'recordedAt'),
        replacesId: _read<String?>(json, 'replacesId'),
        voidedAt: _read<String?>(json, 'voidedAt'),
      );

  final String id;
  final CareKind kind;
  final String description;
  final String dose;
  final String route;

  /// Null when the time is not known; it must not be guessed from recordedAt.
  final LocalDateTime? occurredAt;
  final LocalDateTime recordedAt;

  /// A correction keeps the original entry and points back to it.
  final String? replacesId;

  /// Set instead of deleting, when an entry is withdrawn or superseded.
  final LocalDateTime? voidedAt;

  CareEntry copyWith({
    CareKind? kind,
    String? description,
    String? dose,
    String? route,
    Object? occurredAt = _keep,
    Object? voidedAt = _keep,
  }) =>
      CareEntry(
        id: id,
        kind: kind ?? this.kind,
        description: description ?? this.description,
        dose: dose ?? this.dose,
        route: route ?? this.route,
        occurredAt: identical(occurredAt, _keep) ? this.occurredAt : occurredAt as String?,
        recordedAt: recordedAt,
        replacesId: replacesId,
        voidedAt: identical(voidedAt, _keep) ? this.voidedAt : voidedAt as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'description': description,
        'dose': dose,
        'route': route,
        'occurredAt': occurredAt,
        'recordedAt': recordedAt,
        'replacesId': replacesId,
        'voidedAt': voidedAt,
      };
}

class Referral {
  Referral({
    required this.id,
    this.status = ReferralStatus.draft,
    this.urgent = false,
    required this.createdAt,
    required this.updatedAt,
    this.sharedAt,
    this.referringFacility = '',
    this.referringClinician = '',
    this.destination = '',
    this.reason = '',
    this.patient = const Patient(),
    List<CareEntry> entries = const [],
  }) : entries = List.unmodifiable(entries);

  /// Throws [FormatException] for damaged data or an unknown schema version, so
  /// the store can keep the raw record instead of overwriting it.
  factory Referral.fromJson(Map<String, dynamic> json) {
    if (json['schemaVersion'] != currentSchemaVersion) {
      throw const FormatException('Unsupported referral schema version');
    }
    return Referral(
      id: _read<String>(json, 'id'),
      status: _readEnum(json, 'status', ReferralStatus.values),
      urgent: _read<bool>(json, 'urgent'),
      createdAt: _read<String>(json, 'createdAt'),
      updatedAt: _read<String>(json, 'updatedAt'),
      sharedAt: _read<String?>(json, 'sharedAt'),
      referringFacility: _read<String>(json, 'referringFacility'),
      referringClinician: _read<String>(json, 'referringClinician'),
      destination: _read<String>(json, 'destination'),
      reason: _read<String>(json, 'reason'),
      patient: Patient.fromJson(_read<Map<String, dynamic>>(json, 'patient')),
      entries: _read<List<dynamic>>(json, 'entries').map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid care entry');
        }
        return CareEntry.fromJson(item);
      }).toList(),
    );
  }

  static const int currentSchemaVersion = 1;

  int get schemaVersion => currentSchemaVersion;

  final String id;
  final ReferralStatus status;
  final bool urgent;
  final LocalDateTime createdAt;
  final LocalDateTime updatedAt;

  /// When the text was handed to another app. This does not prove delivery.
  final LocalDateTime? sharedAt;
  final String referringFacility;
  final String referringClinician;
  final String destination;
  final String reason;
  final Patient patient;
  final List<CareEntry> entries;

  Referral copyWith({
    ReferralStatus? status,
    bool? urgent,
    LocalDateTime? updatedAt,
    Object? sharedAt = _keep,
    String? referringFacility,
    String? referringClinician,
    String? destination,
    String? reason,
    Patient? patient,
    List<CareEntry>? entries,
  }) =>
      Referral(
        id: id,
        status: status ?? this.status,
        urgent: urgent ?? this.urgent,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        sharedAt: identical(sharedAt, _keep) ? this.sharedAt : sharedAt as String?,
        referringFacility: referringFacility ?? this.referringFacility,
        referringClinician: referringClinician ?? this.referringClinician,
        destination: destination ?? this.destination,
        reason: reason ?? this.reason,
        patient: patient ?? this.patient,
        entries: entries ?? this.entries,
      );

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'id': id,
        'status': status.name,
        'urgent': urgent,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'sharedAt': sharedAt,
        'referringFacility': referringFacility,
        'referringClinician': referringClinician,
        'destination': destination,
        'reason': reason,
        'patient': patient.toJson(),
        'entries': entries.map((entry) => entry.toJson()).toList(),
      };
}
