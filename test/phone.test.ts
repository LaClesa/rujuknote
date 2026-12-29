import { describe, expect, it } from "vitest";
import golden from "../fixtures/handover_cases.json";
import { normalisePhone } from "../spec/handover.js";

describe("normalisePhone", () => {
  it.each(golden.phone)("$name", ({ input, countryCode, expected }) => {
    expect(normalisePhone(input, countryCode)).toBe(expected);
  });

  it("gives the same number when its output is entered again with a plus", () => {
    for (const { countryCode, expected } of golden.phone) {
      if (expected !== null) expect(normalisePhone(`+${expected}`, countryCode)).toBe(expected);
    }
  });

  it("keeps the zero that belongs to an Italian number", () => {
    expect(normalisePhone("+39 06 1234 5678", "39")).toBe("390612345678");
  });

  it.each(["abc", "0", "06", "1234"])("does not build a local number from the invalid country code %j", (code) => {
    expect(normalisePhone("081234567890", code)).toBeNull();
  });
});
