import type {
  CareEntry,
  LocalDateTime,
  Patient,
  Referral,
  ValidationField,
  ValidationIssue,
} from "./types.js";

/** An entry typed in this long after the event is labelled as entered later. */
export const LATE_ENTRY_MINUTES = 30;

const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

// Collapsing line breaks stops free text from looking like extra handover lines.
function clean(value: string): string {
  return value.replace(/\s+/g, " ").trim();
}

function orNotRecorded(value: string): string {
  return clean(value) || "not recorded";
}

/**
 * Milliseconds on a UTC calendar, used only for arithmetic. Parsing as local
 * time would shift results across daylight-saving changes. Returns null for
 * malformed or impossible values such as 30 February.
 */
export function parseLocalDateTime(value: LocalDateTime): number | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})$/.exec(value);
  if (match === null) return null;
  const [year, month, day, hour, minute] = match.slice(1).map(Number) as [number, number, number, number, number];
  if (year < 1900) return null;
  const millis = Date.UTC(year, month - 1, day, hour, minute);
  // Date.UTC rolls overflow into the next unit, so compare the round trip.
  return new Date(millis).toISOString().slice(0, 16) === value ? millis : null;
}

function knownTime(entry: CareEntry): LocalDateTime | null {
  return entry.occurredAt !== null && parseLocalDateTime(entry.occurredAt) !== null ? entry.occurredAt : null;
}

// localeCompare is avoided: Dart's compareTo orders by code unit.
function compare(a: string, b: string): number {
  if (a === b) return 0;
  return a < b ? -1 : 1;
}

/** Entries still in force, oldest first; those with an unknown time go last. */
export function orderEntries(entries: readonly CareEntry[]): CareEntry[] {
  return entries
    .filter((entry) => entry.voidedAt === null)
    .sort((a, b) => {
      const first = knownTime(a);
      const second = knownTime(b);
      if (first === null && second !== null) return 1;
      if (first !== null && second === null) return -1;
      return compare(first ?? "", second ?? "") || compare(a.recordedAt, b.recordedAt) || compare(a.id, b.id);
    });
}

function formatDate(value: LocalDateTime): string {
  return `${value.slice(8, 10)} ${MONTHS[Number(value.slice(5, 7)) - 1]}`;
}

function formatTime(value: LocalDateTime, withDate: boolean): string {
  if (parseLocalDateTime(value) === null) return "not recorded";
  const time = value.slice(11);
  return withDate ? `${formatDate(value)} ${time}` : time;
}

function formatFull(value: LocalDateTime): string {
  if (parseLocalDateTime(value) === null) return "not recorded";
  return `${formatDate(value)} ${value.slice(0, 4)} ${value.slice(11)}`;
}

function spansDates(referral: Referral, entries: readonly CareEntry[]): boolean {
  const values = [referral.createdAt, ...entries.flatMap((entry) => [knownTime(entry), entry.recordedAt])];
  const dates = new Set<string>();
  for (const value of values) {
    if (value !== null && parseLocalDateTime(value) !== null) dates.add(value.slice(0, 10));
  }
  return dates.size > 1;
}

function entryLine(entry: CareEntry, withDate: boolean): string {
  const occurred = knownTime(entry);
  const when = occurred === null ? "time not known" : formatTime(occurred, withDate);
  let line = `- ${when} [${entry.kind.toUpperCase()}] ${orNotRecorded(entry.description)}`;

  // Interventions always state dose and route so a gap is visible to the reader.
  if (entry.kind === "intervention" || clean(entry.dose) !== "") line += ` | dose: ${orNotRecorded(entry.dose)}`;
  if (entry.kind === "intervention" || clean(entry.route) !== "") line += ` | route: ${orNotRecorded(entry.route)}`;
  if (entry.replacesId !== null) line += " (corrected entry)";

  if (occurred === null) {
    line += ` (entered ${formatTime(entry.recordedAt, withDate)})`;
  } else {
    const recorded = parseLocalDateTime(entry.recordedAt);
    const happened = parseLocalDateTime(occurred);
    if (recorded !== null && happened !== null && recorded - happened >= LATE_ENTRY_MINUTES * 60_000) {
      line += ` (entered later, at ${formatTime(entry.recordedAt, withDate)})`;
    }
  }
  return line;
}

function obstetricHistory({ gravida, para, abortus }: Patient): string {
  if (gravida === null && para === null && abortus === null) return "not recorded";
  const show = (value: number | null) => (value === null ? "not recorded" : String(value));
  return `gravida ${show(gravida)}, para ${show(para)}, abortus ${show(abortus)}`;
}

export function buildHandover(referral: Referral): string {
  const { patient } = referral;
  const entries = orderEntries(referral.entries);
  const withDate = spansDates(referral, entries);

  return [
    referral.urgent ? "URGENT REFERRAL HANDOVER" : "REFERRAL HANDOVER",
    `From: ${orNotRecorded(referral.referringFacility)}`,
    `Referred by: ${orNotRecorded(referral.referringClinician)}`,
    `To: ${orNotRecorded(referral.destination)}`,
    `Referral started: ${formatFull(referral.createdAt)}`,
    "",
    "PATIENT",
    `Name: ${orNotRecorded(patient.name)}`,
    `ID: ${orNotRecorded(patient.identifier)}`,
    `Age: ${patient.ageYears === null ? "not recorded" : `${patient.ageYears} years`}`,
    `Obstetric history: ${obstetricHistory(patient)}`,
    `Gestation: ${patient.gestationalWeeks === null ? "not recorded" : `${patient.gestationalWeeks} weeks`}`,
    `Allergies: ${orNotRecorded(patient.allergies)}`,
    "",
    "REASON FOR REFERRAL",
    orNotRecorded(referral.reason),
    "",
    "CARE BEFORE TRANSFER",
    ...(entries.length === 0 ? ["- Nothing recorded."] : entries.map((entry) => entryLine(entry, withDate))),
    "",
    "Anything not listed is unconfirmed: it may or may not have been done.",
  ].join("\n");
}

export function validateReferral(referral: Referral): ValidationIssue[] {
  const issues: ValidationIssue[] = [];
  const add = (field: ValidationField, message: string, entryId: string | null = null) => {
    issues.push({ field, message, entryId });
  };
  const requireText = (value: string, field: ValidationField, message: string) => {
    if (clean(value) === "") add(field, message);
  };
  const checkNumber = (value: number | null, min: number, max: number, field: ValidationField, label: string) => {
    if (value === null) add(field, `${label} not recorded`);
    else if (!Number.isInteger(value) || value < min || value > max) add(field, `${label} looks wrong; check it`);
  };

  requireText(referral.patient.name, "patient.name", "Patient name not recorded");
  checkNumber(referral.patient.ageYears, 0, 120, "patient.ageYears", "Age");
  checkNumber(referral.patient.gestationalWeeks, 1, 45, "patient.gestationalWeeks", "Gestational age");
  requireText(referral.referringFacility, "referringFacility", "Referring facility not recorded");
  requireText(referral.referringClinician, "referringClinician", "Referring clinician not recorded");
  requireText(referral.destination, "destination", "Destination not recorded");
  requireText(referral.reason, "reason", "Reason for referral not recorded");

  const entries = orderEntries(referral.entries);
  if (entries.length === 0) add("entries", "No observations or interventions recorded");

  for (const entry of entries) {
    if (clean(entry.description) === "") add("entry.description", "Description not recorded", entry.id);
    if (entry.kind === "intervention") {
      if (clean(entry.dose) === "") add("entry.dose", "Dose not recorded", entry.id);
      if (clean(entry.route) === "") add("entry.route", "Route not recorded", entry.id);
    }
    const occurred = knownTime(entry);
    if (occurred === null) add("entry.occurredAt", "Time not known", entry.id);
    else if (occurred > entry.recordedAt) {
      add("entry.occurredAt", "Time is later than when it was entered; check it", entry.id);
    }
  }
  return issues;
}

/**
 * Returns the digits wa.me expects (country code, no "+"), or null. A bare
 * number with neither a leading zero nor the default country code is rejected
 * because guessing could send patient data to a stranger.
 */
export function normalisePhone(input: string, defaultCountryCode: string): string | null {
  // Numbers copied from contact apps carry invisible direction marks and typographic dashes.
  let value = input.replace(/[\s\u200e\u200f\u202a-\u202e\u2066-\u2069]/g, "").replace(/[\u2010-\u2015]/g, "-");
  // In "+62 (0)812" the bracketed zero is dialled only domestically.
  if (value.startsWith("+")) value = value.replace("(0)", "");
  if (!/^\+?[0-9().-]+$/.test(value)) return null;

  const digits = value.replace(/[^0-9]/g, "");
  const code = /^\+?([1-9]\d{0,2})$/.exec(defaultCountryCode.trim())?.[1] ?? null;

  let full: string;
  if (value.startsWith("+")) full = digits;
  else if (digits.startsWith("00")) full = digits.slice(2);
  else if (code === null) return null;
  else if (digits.startsWith("0")) full = code + digits.slice(1);
  else if (digits.startsWith(code)) full = digits;
  else return null;

  // Italy (39) is the exception where a zero after the country code is part of the number.
  if (code !== null && code !== "39" && full.startsWith(`${code}0`)) {
    full = code + full.slice(code.length + 1);
  }
  return /^[1-9]\d{7,14}$/.test(full) ? full : null;
}
