/**
 * Wall-clock time as "YYYY-MM-DDTHH:mm", with no zone or offset. Both facilities
 * are assumed to share a time zone, and the handover must show the time the
 * midwife saw, whatever the zone of the device or test runner. The fixed width
 * makes string order equal to chronological order.
 */
export type LocalDateTime = string;

export type ReferralStatus = "draft" | "shared";

export type CareKind = "observation" | "intervention";

/** Empty strings and nulls mean "not recorded", never "none" or zero. */
export interface Patient {
  name: string;
  /** Local record or national ID number, whichever the midwife has to hand. */
  identifier: string;
  ageYears: number | null;
  gravida: number | null;
  para: number | null;
  abortus: number | null;
  gestationalWeeks: number | null;
  allergies: string;
}

export interface CareEntry {
  id: string;
  kind: CareKind;
  /** For observations this includes the reading, e.g. "BP 160/110". */
  description: string;
  dose: string;
  route: string;
  /** Null when the time is not known; it must not be guessed from recordedAt. */
  occurredAt: LocalDateTime | null;
  recordedAt: LocalDateTime;
  /** A correction keeps the original entry and points back to it. */
  replacesId: string | null;
  /** Set instead of deleting, when an entry is withdrawn or superseded. */
  voidedAt: LocalDateTime | null;
}

export interface Referral {
  schemaVersion: 1;
  id: string;
  status: ReferralStatus;
  urgent: boolean;
  createdAt: LocalDateTime;
  updatedAt: LocalDateTime;
  /** When the text was handed to another app. This does not prove delivery. */
  sharedAt: LocalDateTime | null;
  referringFacility: string;
  referringClinician: string;
  destination: string;
  reason: string;
  patient: Patient;
  entries: CareEntry[];
}

export type ValidationField =
  | "patient.name"
  | "patient.ageYears"
  | "patient.gestationalWeeks"
  | "referringFacility"
  | "referringClinician"
  | "destination"
  | "reason"
  | "entries"
  | "entry.description"
  | "entry.dose"
  | "entry.route"
  | "entry.occurredAt";

/** Issues are advisory: an urgent referral can always be shared. */
export interface ValidationIssue {
  field: ValidationField;
  message: string;
  /** Null unless the issue belongs to one care entry. */
  entryId: string | null;
}
