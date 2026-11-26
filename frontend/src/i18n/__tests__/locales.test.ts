import { describe, expect, it } from "vitest";

import { isLocale, stripLocalePrefix } from "../locales";

describe("locales", () => {
  it("strips only real locale prefixes", () => {
    expect(stripLocalePrefix("/en/room/")).toBe("/room/");
    expect(stripLocalePrefix("/tr")).toBe("/");
    expect(stripLocalePrefix("/entry/")).toBe("/entry/");
    expect(stripLocalePrefix("/")).toBe("/");
  });

  it("recognises supported locales", () => {
    expect(isLocale("tr")).toBe(true);
    expect(isLocale("de")).toBe(false);
    expect(isLocale(undefined)).toBe(false);
  });
});
