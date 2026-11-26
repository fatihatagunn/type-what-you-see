# Decisions

Each entry: date, decision, reason, alternatives considered.

## 2026-11-26 · Runtime versions

- **Decision:** Python 3.13 (`python:3.13-slim-bookworm`) and Node.js 24 (`node:24-bookworm-slim`).
- **Reason:** both are current, supported releases with wheels and binaries for every dependency. The spec asks for Python 3.12 or newer.
- **Alternatives:** Python 3.14 (newest, but some native wheels lag behind a new minor release).

## 2026-11-26 · TypeScript 5.9 instead of 7.0

- **Decision:** pin `typescript@5.9.3`.
- **Reason:** TypeScript 7 is the native (Go) port. `typescript-eslint`, used through `eslint-config-next`, relies on the TypeScript compiler API, so TS 5.x is the safe choice for typed lint rules.
- **Alternatives:** TS 7.0.2. Revisit when `typescript-eslint` officially supports it.

## 2026-11-26 · Fonts

- **Decision:** Google Sans Flex (UI), Google Sans Code (prompt box) and Unbounded (display: titles, scores, countdown), loaded with `next/font/google`.
- **Reason:** Google Sans, Google Sans Flex and Google Sans Code are on Google Fonts under the SIL Open Font License, so we may use and self-host them. `next/font` downloads them at build time and serves them from our origin (`font-src 'self'`). All three include `latin-ext` for Turkish.
- **Note:** Next.js warns that it has no fallback metrics for the two newer Google Sans fonts. This only means no size-adjusted fallback font is generated, so there may be a small layout shift while the font loads.
- **Alternatives:** Inter and JetBrains Mono (the spec's fallback).

## 2026-11-26 · CSP allows `'unsafe-inline'` scripts

- **Decision:** `script-src 'self' 'unsafe-inline' https://apis.google.com` (plus `'unsafe-eval'` only in `local`, for the dev server).
- **Reason:** the Next.js static export emits inline bootstrap scripts whose content changes with every build. Hashing them means rewriting the CSP after each build and keeping it in sync with FastAPI. The risk is limited: the app accepts no HTML from users, renders all user input as text, and never uses `dangerouslySetInnerHTML` (enforced by lint).
- **Alternatives:** build-time hashes collected from `out/**/*.html` into a generated file that FastAPI reads. Revisit in M2 if time allows.

## 2026-11-26 · Locale redirect in local development

- **Decision:** the Caddy proxy sends page loads *without* a locale prefix to FastAPI, which redirects to `/tr/…` or `/en/…`. Prefixed pages go straight to the Next.js dev server.
- **Reason:** the Next.js dev server has no middleware in a static export, so it can't pick the language itself. FastAPI uses the same code as in production.
- **Difference from production:** in production FastAPI also corrects a prefix that disagrees with the cookie (`/en/…` with `twys_locale=tr`). Locally that case reaches the dev server unchanged. Links the app creates never carry a prefix, and the language switcher sets the cookie before navigating, so this rarely matters.

## 2026-11-26 · Local emulator ports

- **Decision:** Auth 9299, Firestore 8281, Storage 9399, emulator UI 4200 (instead of the defaults 9099, 8080/8081, 9199 and 4000).
- **Reason:** another local project on Fatih's machine already uses the default ports, and the two stacks should be able to run side by side.

## 2026-11-26 · Emulator config file

- **Decision:** the emulators use `firebase.emulators.json` (one database). `firebase.json` keeps one entry per database for deploys.
- **Reason:** the Firestore emulator doesn't read the multi-database form, and without a rules file it allows every read and write. With the separate file, the local emulator enforces `firestore.rules`.

## 2026-11-26 · Repository and project ID

- **Decision:** the repository is `fatihatagunn/type-what-you-see`. The GCP project ID is `type-what-you-see`, or `twys-game` if that ID is taken.
- **Reason:** chosen by Fatih.
