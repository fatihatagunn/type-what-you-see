import { describe, expect, it } from "vitest";

import { computeClockOffset } from "../clock";

describe("computeClockOffset", () => {
  it("uses the midpoint of the round trip", () => {
    const sentAt = Date.parse("2026-12-05T19:00:00.000Z");
    const receivedAt = sentAt + 200;
    // Server stamped 100 ms after send, i.e. exactly the midpoint: no offset.
    expect(computeClockOffset("2026-12-05T19:00:00.100Z", sentAt, receivedAt)).toBe(0);
    // Server clock 5 s ahead.
    expect(computeClockOffset("2026-12-05T19:00:05.100Z", sentAt, receivedAt)).toBe(5000);
  });

  it("returns 0 for an unparsable time", () => {
    expect(computeClockOffset("nope", 0, 10)).toBe(0);
  });
});
