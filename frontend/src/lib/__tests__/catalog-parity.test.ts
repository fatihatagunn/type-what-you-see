import { describe, expect, it } from "vitest";

import en from "../../../messages/en.json";
import tr from "../../../messages/tr.json";

type Catalog = { [key: string]: string | Catalog };

function flatten(catalog: Catalog, prefix = ""): Record<string, string> {
  const out: Record<string, string> = {};
  for (const [key, value] of Object.entries(catalog)) {
    const path = prefix ? `${prefix}.${key}` : key;
    if (typeof value === "string") out[path] = value;
    else Object.assign(out, flatten(value, path));
  }
  return out;
}

/** Placeholders like `{name}` (argument names only) and tags like `<b>`. */
function tokens(message: string): string[] {
  const args = [...message.matchAll(/\{\s*([A-Za-z0-9_]+)/g)].map((m) => `{${m[1]}}`);
  const tags = [...message.matchAll(/<\/?([A-Za-z0-9_]+)>/g)].map((m) => m[0]);
  return [...args, ...tags].sort();
}

const catalogs = { tr: flatten(tr as Catalog), en: flatten(en as Catalog) };

describe("message catalogs", () => {
  it("have the same keys", () => {
    expect(Object.keys(catalogs.en).sort()).toEqual(Object.keys(catalogs.tr).sort());
  });

  it("have the same placeholders and tags for each key", () => {
    for (const key of Object.keys(catalogs.tr)) {
      expect(tokens(catalogs.en[key] ?? ""), key).toEqual(tokens(catalogs.tr[key] ?? ""));
    }
  });

  it("have no empty messages", () => {
    for (const [locale, messages] of Object.entries(catalogs)) {
      for (const [key, value] of Object.entries(messages)) {
        expect(value.trim(), `${locale}:${key}`).not.toBe("");
      }
    }
  });
});
