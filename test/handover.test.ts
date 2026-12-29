import { describe, expect, it } from "vitest";
import golden from "../fixtures/handover_cases.json";
import { buildHandover, orderEntries, parseLocalDateTime, validateReferral } from "../spec/handover.js";
import type { CareEntry, Referral, ValidationIssue } from "../spec/types.js";

interface HandoverCase {
  name: string;
  referral: Referral;
  expectedOrder: string[];
  expectedLines: string[];
  expectedIssues: ValidationIssue[];
}

const cases = golden.handover as unknown as HandoverCase[];

function referralWith(entries: CareEntry[]): Referral {
  const base = cases[0];
  if (base === undefined) throw new Error("The fixture has no handover cases");
  return { ...structuredClone(base.referral), entries };
}

function entry(overrides: Partial<CareEntry>): CareEntry {
  return {
    id: "e-1",
    kind: "observation",
    description: "BP 120/80",
    dose: "",
    route: "",
    occurredAt: "2026-12-28T09:05",
    recordedAt: "2026-12-28T09:06",
    replacesId: null,
    voidedAt: null,
    ...overrides,
  };
}

describe.each(cases)("golden case: $name", ({ referral, expectedOrder, expectedLines, expectedIssues }) => {
  it("orders the entries still in force", () => {
    expect(orderEntries(referral.entries).map((item) => item.id)).toEqual(expectedOrder);
  });

  it("builds the exact handover text", () => {
    expect(buildHandover(referral)).toBe(expectedLines.join("\n"));
  });

  it("reports the advisory issues", () => {
    expect(validateReferral(referral)).toEqual(expectedIssues);
  });
});

describe("ordering", () => {
  it("leaves the stored entry list untouched", () => {
    const entries = [
      entry({ id: "later", occurredAt: "2026-12-28T10:00" }),
      entry({ id: "earlier", occurredAt: "2026-12-28T08:00" }),
    ];
    orderEntries(entries);
    expect(entries.map((item) => item.id)).toEqual(["later", "earlier"]);
  });

  it("falls back to the id when both times are equal", () => {
    expect(orderEntries([entry({ id: "b" }), entry({ id: "a" })]).map((item) => item.id)).toEqual(["a", "b"]);
  });
});

describe("times", () => {
  it.each(["", "09:05", "2026-02-30T09:00", "2026-12-28T24:00", "2026-12-28T09:05Z"])(
    "rejects %j",
    (value) => {
      expect(parseLocalDateTime(value)).toBeNull();
    },
  );

  it("treats an unreadable stored time as not known", () => {
    const referral = referralWith([entry({ occurredAt: "2026-02-30T09:00" })]);
    expect(buildHandover(referral)).toContain("- time not known [OBSERVATION] BP 120/80");
    expect(validateReferral(referral)).toContainEqual({
      field: "entry.occurredAt",
      message: "Time not known",
      entryId: "e-1",
    });
  });

  it("does not substitute the recording time for an unknown time", () => {
    const text = buildHandover(referralWith([entry({ occurredAt: null })]));
    expect(text).toContain("- time not known [OBSERVATION] BP 120/80 (entered 09:06)");
  });

  it("adds dates when an entry falls on the day before the referral", () => {
    const text = buildHandover(referralWith([entry({ occurredAt: "2026-12-27T23:55" })]));
    expect(text).toContain("- 27 Dec 23:55 [OBSERVATION] BP 120/80 (entered later, at 28 Dec 09:06)");
  });
});

describe("missing and unusual values", () => {
  it("keeps a recorded zero distinct from not recorded", () => {
    const referral = referralWith([]);
    referral.patient.para = 0;
    referral.patient.abortus = null;
    expect(buildHandover(referral)).toContain("para 0, abortus not recorded");
  });

  it("flags implausible numbers without hiding them", () => {
    const referral = referralWith([entry({})]);
    referral.patient.ageYears = 270;
    referral.patient.gestationalWeeks = 0;
    expect(validateReferral(referral).map((issue) => issue.field)).toEqual([
      "patient.ageYears",
      "patient.gestationalWeeks",
    ]);
    expect(buildHandover(referral)).toContain("Age: 270 years");
  });

  it("reports no entries when every entry has been withdrawn", () => {
    const referral = referralWith([entry({ voidedAt: "2026-12-28T09:10" })]);
    expect(buildHandover(referral)).toContain("- Nothing recorded.");
    expect(validateReferral(referral).map((issue) => issue.field)).toEqual(["entries"]);
  });

  it("keeps multi-line free text on one line", () => {
    const referral = referralWith([entry({ description: "Bleeding\r\n- 09:00 [INTERVENTION] fake" })]);
    expect(buildHandover(referral)).toContain("[OBSERVATION] Bleeding - 09:00 [INTERVENTION] fake");
  });
});
