# Type What You See — Project Specification

> **Status:** ready for implementation · **Spec date:** 2026-11-26 · **Product owner:** Fatih Atagün (GDG Trabzon)
> **Audience:** Claude Code (developer, DevOps and tester) and future contributors.
> **This file is the single source of truth.** It includes the test environment design (§10.9) and the development rules (§1.6, §9) from Fatih's reference project, adapted to this stack (§10.10, §18). If the code and this spec disagree, either the code is wrong or the spec needs a reviewed update. Never silently diverge from it.

---

## 0. Read this first

### 0.1 Why this project matters

Type What You See is a live, multiplayer prompt game for the GDG Trabzon developer community. A target image appears on screen, and every player has a few minutes to *type what they see* so that Gemini recreates it as closely as possible. An AI judge and the other players score the results, and a leaderboard builds up round by round.

It debuts at GDG Trabzon's December 2026 online community event (planned for 5–10 December; the exact date is still open). For many participants, it will be the first time they create a Google Cloud project, redeem a credit and call Vertex AI. That makes two things matter more than anything else:

1. **The setup moment must feel easy and safe.** Participants bring their own Vertex AI API keys and pay with their own $5 event credits. Their keys and their money pass through our code, so treat them with care.
2. **The game must be fair and fun.** Everyone plays with the same model, the same settings and text-only prompts. The reveal moment should make people laugh.

Fatih is giving you full access to the Google Cloud and Firebase side of this project. You will run the deployments, both environments and the testing yourself. That trust is the reason for Section 1: the rules there are what let you move fast without ever putting participants' money, Fatih's project or production at risk. Build it the way you would if your own name were on the event page. Almost everything you need is in this file, and when something isn't, ask.

### 0.2 How to work with this spec

- Read the whole file once before doing anything.
- **Talk to Fatih in Turkish:** plans, questions, summaries and milestone reports. Everything committed to the repository is in English (§9.1). Notes written for Fatih, such as setup steps, checklists and status notes, go in `.claude/notes/` in Turkish. That folder is gitignored, and committed files never link to files inside it.
- In M0, create a short `CLAUDE.md` in the repository root, and an `AGENTS.md` that points to it. It holds what you must never forget between sessions: read this spec before each task, the rules of §1 in brief (approvals, never-list, secrets, git and PRs), Docker everywhere (§9.2) and Turkish replies. Keep it in English and under about 60 lines.
- Start with **milestone M0** (§12). Before you touch any cloud resource, present your plan (what you will create, with which permissions, at what cost) and wait for Fatih's approval.
- The first technical task is the **Vertex AI API-key spike** (§7.8.1). Several design choices depend on its result, so don't build the AI judge before it is done.
- Work in small PRs. Every PR that changes the running app is verified on the test environment before Fatih merges it, and **merging to `main` deploys production**.
- Model names, prices, quotas and API details change quickly. Wherever this spec says *verify*, check the current official documentation, and before writing framework code, read the documentation of the installed version (§9.6). Record what you found in `docs/decisions.md`.
- Placeholders such as `<PROJECT_ID>`, `<PROJECT_NUMBER>`, `<REPO_ID>` and `<OWNER>/<REPO>` are filled in during bootstrap (§10.2). If you can't determine a value, ask.
- Features marked **(P1)** belong to Phase 1 but are the first to go if time runs short (cut line in §12). Everything else in Phase 1 is required for the first event.
- §15 lists the defaults Fatih hasn't explicitly confirmed, and §18 the deliberate deviations from his development rules. Use the defaults, but list them in your first plan so he can change them.
- If something is ambiguous or looks wrong, ask Fatih instead of guessing, and record each decision in `docs/decisions.md` (date, decision, reason, alternatives considered).

---

## 1. Operating rules

You have full access to the GCP project and its Firebase project. These rules apply to every session, every command and every PR.

### 1.1 Always

- **Plan first.** Before you create, change or delete any cloud resource (through Terraform, gcloud, the Firebase CLI or an API), show the plan, including resources, permissions and expected cost, and wait for Fatih's approval. For Terraform, show the `terraform plan` output with a short Turkish summary.
- **Pass the project explicitly** on every command (`--project <PROJECT_ID>`; `-R <OWNER>/<REPO>` for `gh`). Never change the default or active configuration of gcloud, the Firebase CLI or gh; never run `gcloud config set`.
- **Work on branches and open PRs** (git rules in §1.6).
- **Verify on the test environment before merging.** Merging deploys production, so every PR that changes the running app (backend, frontend, `Dockerfile`, Terraform, or scripts that build or deploy) is deployed with the `deploy:test` label and checked there before it is merged. Only one PR can hold the test environment at a time, and the last one labelled wins. PRs that only change docs or CI may skip this.
- **Run everything in containers** (§9.2). Never rely on Node.js, Python or another runtime installed on the host. gcloud, gh and Docker are the host tools.
- **Keep it cheap.** Scale to zero, use small instances and regional resources, and keep cleanup policies on image repositories and build buckets. Production keeps one warm instance only during an event (§13).
- **Report clearly, in Turkish.** At the end of each milestone, summarise what is done, the test URL, what needs Fatih (approvals, secrets, decisions) and any open risks. Put longer step-by-step instructions for him in `.claude/notes/`.
- **Split the work.** Run the CLI setup steps yourself wherever you can. Anything secret or console-only (for example enabling a sign-in provider or registering an app with Unsplash) goes to Fatih as step-by-step Turkish instructions in `.claude/notes/`.

### 1.2 Only with Fatih's explicit approval

| Action | Why |
| --- | --- |
| Any `terraform apply`, or creating, changing or deleting any cloud resource, in either environment | Plan-first rule |
| Any change to **production**: resources, IAM, env vars, Firestore rules, scaling, traffic, rollbacks | Production must stay boring |
| Merging a PR (squash merge, §1.6). Merging to `main` deploys production | Fatih merges, or tells you to merge that specific PR |
| Anything that costs more than about $1, or that recurs | Budget safety |
| Creating API keys, enabling paid APIs, or granting IAM roles that this spec doesn't list | Least privilege |
| Using Fatih's personal Vertex AI key for the spike or smoke tests. Say how many calls you will make; at most 20 per session | It bills his account |
| Resetting test data (`CONFIRM=test make gcp-test-reset`) | Testers may be in the middle of a test |
| Adding the `deploy:main` label to a PR (a temporary production deploy, §10.8.2) | It puts unmerged code on production |

### 1.3 Never

- Never delete, recreate or reset the production database, bucket, secrets or service, and never run reset or data scripts against production.
- Never modify billing accounts, budgets, organisation policies, project ownership or the IAM roles of human users. Never disable APIs or delete projects.
- Never print, log, commit or store a secret or a participant's API key: not in code, tests, fixtures, logs, PR descriptions or chat.
- Never create service-account key files. CI uses Workload Identity Federation, and local work uses your own gcloud credentials.
- Never give the app's runtime service accounts any Vertex AI permission, and never enable the Vertex AI API in the app project. Every Vertex AI call is paid with the caller's own key (§6).
- Never call Vertex AI with someone's key except as the direct result of their own action, and never in the background.
- Never weaken security rules, IAM conditions, the fork guard, the same-origin check or cookie flags to make something work. Stop and ask instead.
- Never deploy to production while the event freeze is on (§10.8, §13).
- Never use `deploy:main` to skip the test environment, or for a PR that changes data shapes, Firestore rules, Terraform, IAM, secrets or environment variables (§10.8.2).
- Never bypass CI, force-push shared branches, or add signature or trailer lines to commits and PRs (§1.6).

### 1.4 Secrets

- Secrets live in Secret Manager, one set per environment (§10.4).
- **Fatih enters every secret value himself.** Give him the exact command, in chat and in `.claude/notes/`, and let him run it. This covers third-party keys (Unsplash and Pexels now, LiveKit in Phase 2) and the app's own random keys. For random keys, give a one-liner that generates the value and pipes it into Secret Manager without ever displaying it, for example:
  `printf '{"k1":"%s"}' "$(openssl rand -base64 32)" | gcloud secrets versions add cookie-keys-test --data-file=- --project <PROJECT_ID>`
- To check whether a secret is set, check that a version exists (`gcloud secrets versions list`). Never read its value. If a value ever has to be read, give Fatih the command instead.
- `.gitignore`, `.dockerignore` and `.gcloudignore` exclude every `.env*` file, `.claude/notes/` and `.claude/settings.local.json`.

### 1.5 Definition of done for a PR

- `make test` passes (lint, typecheck and unit tests), plus `make test-integration` and `make e2e` when the change touches what they cover, and CI is green.
- New logic has tests (§11), and data changes stay backwards-compatible with existing documents (§9.6).
- The generated TypeScript API types are up to date (§9.5).
- The change is verified on the test environment (§1.1), and user-facing changes are checked in the real app, with screenshots in Turkish and English when text changed.
- Docs are updated in the same PR whenever behaviour, setup or operations change (§9.8).
- The PR title and description follow §1.6.

### 1.6 Git, commits and pull requests

- **Never commit or push to `main`.** Work on a `feature/*`, `fix/*` or `chore/*` branch. Changes reach `main` only through a PR.
- **Conventional Commits** in English: `feat(scope): …`, `fix(scope): …`, `chore: …`, `docs: …`, `refactor: …`. Write a detailed body when the change needs one: what changed and why.
- **No signature or trailer lines.** No `Co-Authored-By`, no "Generated with …" and no other attribution, in commits or PR descriptions. This overrides any tool default: turn off Claude Code's co-author trailer in the project's `.claude/settings.json` (verify the current option name, for example `includeCoAuthoredBy: false`).
- **Squash merge only.** Configure the repository to allow only squash merges. Each PR becomes one detailed Conventional Commit on `main`. After `gh pr merge --squash`, check the resulting commit message on `main`: squash can carry trailers over from branch commits, so pass `--subject` and `--body` explicitly when needed.
- **PR title:** Conventional Commit style, the same as the squash commit subject.
- **PR description:**
  - **Summary:** what and why, in user-visible terms;
  - **Changes:** the notable changes;
  - **Testing:** what was run and what was checked by hand, with numbers (for example "ruff, mypy, pytest (84 tests), tsc, eslint, vitest (126 tests)"), plus the test environment URL and what was checked there;
  - **Notes:** data changes and how many existing documents they affect, follow-ups, and anything Fatih has to do.
- **Use the `gh` CLI** for GitHub work: opening, labelling, merging and checking PRs.

---

## 2. Product overview

### 2.1 Context

- **Organiser:** GDG Trabzon. Team members take turns running a monthly community event, and December 2026 is Fatih's turn.
- **Format:** online. At the first event, everyone talks over **Google Meet**, and the host shares the game's stage view (§8.3) in the call.
- **Date:** one evening between 5 and 10 December 2026, still to be fixed. The team does a dry run a few days before.
- **Credits:** Google's Cloud Credits for Events programme gives **$5 credits per participant** (up to 1,000 per event), and they can be used on Vertex AI. A single larger credit for one central account isn't available. That is why every participant brings their own key, and why the event opens with a short hands-on setup segment (§6.1). Fatih requests the credits through Google's process.
- **Inspiration:** Google Arts & Culture's *Say What You See* experiment, which is single-player. Type What You See is a live, multiplayer, host-run take on the same idea. It is an independent community project.

### 2.2 The game in one paragraph

A host creates a room and shares a 6-character room code. Players sign in with Google, join with the code and connect their own Vertex AI key. In each round, a target image appears. Players have limited time and a limited number of attempts to write a short, typed (not pasted) prompt. The backend sends it to a fixed Gemini image model and shows them the result with an AI similarity score. Each player picks one attempt as their final entry. When time is up, all entries are revealed side by side without names, Gemini adds a short witty comment, everyone votes for their favourite, and points are awarded from a mix of AI score and votes that the host configures. After the last round, a podium and a shareable gallery close the game.

### 2.3 Goals

- A fair game: the same model and settings for everyone, text-only prompts, and no way to give the target image to the generator.
- A smooth and safe bring-your-own-key setup that teaches participants real Google Cloud basics.
- A delightful, original, game-like UI in Turkish and English.
- A reliable, cheap and reproducible deployment that others can learn from (open source under MIT, infrastructure in Terraform).

### 2.4 Not in Phase 1

- In-app text chat, voice chat and team play. These are Phase 2 (§16); Meet covers communication for now.
- Public matchmaking, or rooms without a host.
- Native mobile apps. The web app must work on phones, but desktop is the main target.
- Paying for anyone's Vertex AI usage from the app project.

### 2.5 Names and identifiers

| Item | Value |
| --- | --- |
| Product name | **Type What You See** (short form: TWYS) |
| Resource prefix `<APP>` | `type-what-you-see` |
| GCP project ID `<PROJECT_ID>` | `type-what-you-see` if it is available. GCP project IDs must be 6–30 characters long, so the agreed fallback `twys` is too short. If `type-what-you-see` is taken, **ask Fatih** and suggest `twys-game`. |
| Project display name | Type What You See |
| Region `<REGION>` | `europe-west1` (Belgium) |
| Vertex AI location | Configurable, default `global` (§7.8) |
| GitHub repository | Public; owner and name to be confirmed by Fatih (§15) |
| Licence | MIT |

### 2.6 Glossary

| Term | Meaning |
| --- | --- |
| Target | The image players try to recreate in a round |
| Attempt | One prompt a player sends and the image it produced |
| Entry | The attempt a player picks as final for the round |
| Pool | A host's collection of prepared target images |
| Host console | The host's controls inside the room page |
| Stage view | A read-only, screen-share-friendly view of the game for Meet |
| Key cookie | The encrypted, HttpOnly cookie that carries a user's Vertex AI key (§6.2) |
| Session cookie | The HttpOnly cookie that keeps a user signed in to the API and the files route (§7.6) |

---

## 3. People and roles

### 3.1 Project roles

| Who | Role | Responsibilities |
| --- | --- | --- |
| Fatih Atagün | Product owner, approver, event host | Decisions, approvals (§1.2), merges, secrets, billing, requesting Google's credits, hosting the event |
| Claude Code | Developer, DevOps engineer, tester | Implementation, tests, infrastructure as code, the test environment, the production pipeline, docs, milestone reports |
| GDG Trabzon team | Co-hosts and testers | Dry run, feedback, co-hosting on the event day |
| Participants | Players and spectators | Redeeming their credit, creating their key, playing, deleting their key afterwards |

### 3.2 In-game roles

| Role | Who | Can |
| --- | --- | --- |
| **Owner** | The host who created the room (must be on the host allowlist) | Everything a host can, plus promote and demote hosts, and delete the game |
| **Host** | The owner, or a member the owner promoted (co-host) | Change settings, plan and pick targets, start, advance and pause rounds, hide entries, kick and ban, end the game, publish the gallery, open the stage view |
| **Player** | Members who joined as players | Generate attempts, pick a final entry, vote |
| **Spectator** | Members who joined as spectators, for example people whose key setup failed | Watch, and vote if the room allows it |

Rules:

- A room can have several hosts, so the game survives if one host loses their connection.
- Hosts are referees. In Phase 1 they never submit entries, and by default they don't vote (a room setting).
- A member's role can change between rounds; for example, a spectator who fixed their key becomes a player. A role change made during an active round takes effect in the next round.
- **Host allowlist:** only allowlisted Google accounts can create rooms and manage image pools, because those features store data in Fatih's project. The allowlist lives in each environment's database (`config/hosts`) and is managed with `make gcp-hosts` (§9.4). The first entry is Fatih's Google account (ask him for the address). The test and production lists are separate. Co-hosts promoted inside a room don't need to be on the allowlist. If the allowlist is missing or empty, nobody gets host features (fail closed).

---

## 4. User journeys

### 4.1 Participant

1. **Before the event:** gets the event link, the link to the in-app setup guide (`/setup/`) and the credit redemption link from Fatih.
2. **Setup segment, about 15–20 minutes, guided by Fatih on Meet:** signs in with Google, follows the in-app setup guide, pastes their API key, and the app validates it (§6.3) and shows "Key ready · expires 23:40".
3. **Joins** with the room code, or the QR code on the stage view, as a player. If setup failed, joins as a spectator.
4. **In each round:** sees the target, types a prompt, gets an image and (by default) an AI score, tries again if attempts remain, picks the final entry, and votes during the voting phase.
5. **At the end:** sees the podium and the leaderboard, opens the gallery, and is reminded to delete their key; the app shows how. The key cookie expires within 12 hours anyway.

### 4.2 Host

1. **Before the event:** builds image pools (upload, generate with their own key, or import from an Unsplash/Pexels search), tags them by difficulty, and optionally pre-plans the rounds. Fatih also requests the credits and runs the dry run.
2. **At the event:** connects their own key (needed for live targets, target embeddings and commentary), creates the room, promotes co-hosts, opens the stage view in a second window and shares it in Meet, and watches the key-readiness indicators in the lobby.
3. **In each round:** picks or confirms the target (pool, live generation or search), starts the round, narrates, moves on from the reveal and the results, and hides inappropriate entries if needed.
4. **At the end:** shows the podium, publishes the gallery link and ends the game.
5. **Afterwards:** reminds participants to delete their keys, turns event mode off (§13), and can find the game later in the host dashboard.

---

## 5. Game design

### 5.1 Room lifecycle

```mermaid
stateDiagram-v2
    [*] --> lobby
    lobby --> round_setup: host starts the game
    round_setup --> round_active: target ready, host starts the round
    round_active --> reveal: time is up, or every player is done
    reveal --> voting: host continues (scoring uses votes)
    reveal --> results: host continues (AI-only scoring)
    voting --> results: voting time is up, or everyone has voted
    results --> round_setup: host continues, rounds remain
    results --> final: last round played
    final --> ended: host ends the game
    lobby --> ended: host cancels
```

- The server is the only authority on phases and timers. Every transition happens in one idempotent backend function (§7.10).
- `round_active` and `voting` are timed. `reveal`, `results` and `final` are paced by the host by default, because the host narrates on Meet; an optional auto-advance timer exists.
- "Every player is done" means that each active player has a final entry, or has used all their attempts and has nothing still generating.
- Hosts can end the game at any time; it goes to `final` with the rounds played so far.
- (P1) Hosts can pause and resume `round_active` and `voting`, and can extend the current timer by 30 seconds.

### 5.2 Room settings

Hosts set these in the lobby. They are locked when the game starts.

| Setting | Default | Allowed values | Notes |
| --- | --- | --- | --- |
| Number of rounds | 8 | 1–20 | The host can end the game early |
| Round time | 180 s | 60–600 s | |
| Attempts per round | 2 | 1–5 | Only successful generations use an attempt (§5.4) |
| Prompt length limit | 120 characters | 40–300 | Counted in Unicode code points, with the same rule in the frontend and the backend |
| Allow pasting into the prompt box | Off | on / off | Fits the name, and discourages copying descriptions from other tools (§5.9) |
| Scoring mode | Mixed | AI only / votes only / mixed | |
| AI weight in mixed mode | 50 % | 10–90 % | Votes get the rest |
| Show the AI score after each attempt | On | on / off | Like the match percentage in *Say What You See* |
| AI commentary (P1) | On | on / off | One Gemini call per round, with a host's key (§6.4) |
| Voting time | 45 s | 15–120 s | |
| Anonymous voting | On | on / off | Authors are revealed in the results |
| Spectators can vote | On | on / off | |
| Hosts can vote | Off | on / off | |
| Auto-advance reveal and results | Off | off, or 10–60 s | |
| Maximum members | 50 | 2–50 | Players, spectators and hosts together |
| Room language | Turkish | Turkish / English | Language of the AI commentary. The UI language is each user's own choice (§8.4) |
| Game mode | Individual | individual (team mode in Phase 2) | Store the field from day one |

### 5.3 Target images

Each round needs one target. Hosts can plan all rounds in the lobby or pick each target during `round_setup`. A planned target stays hidden from everyone except hosts until its round starts.

| Source | How it works | Whose key | Notes |
| --- | --- | --- | --- |
| **Pool** | The host picks an image from one of their pools, or takes a random one, optionally filtered by difficulty | None at play time; the embedding is cached when the image is added | Pools are managed in the host dashboard |
| **Live generation** | The host types a secret prompt during setup, and the backend generates the target with the same image model the players use. The host can regenerate before confirming | The host's | The secret prompt is revealed in the round results ("The original prompt was…") |
| **Search** | The host searches Unsplash or Pexels by keyword and picks a photo, or (P1) uses "Surprise me" to take a random photo from the top results | The host's (for the embedding) | Licensed photos with mandatory attribution (see below) |

Pool and live targets are copied to the round's own storage path when the round's target is set, so later pool edits never change a played game. If no key was available when a pool image was added, or the embedding model has changed since, the embedding is computed with the host's key when the image is set as a target.

Hosts add images to pools in three ways:

- **Upload:** JPEG, PNG or WebP up to 10 MB. The backend re-encodes the file, removes EXIF data and limits the longest side to 2048 px.
- **Generate:** the host writes a prompt, and the image is created with the host's key and the same model and settings as the game. The prompt is stored privately for the host.
- **Import from search:** stores the provider reference and the attribution, not a copy of the file.

Every pool image has a difficulty (easy, medium or hard) and optional tags.

**Unsplash and Pexels rules** (verify the current API guidelines of both providers before implementing):

- Display photos from the provider's own URLs (hotlinking); don't copy them into our bucket for display. Fetching the bytes in memory to compute an embedding is fine, but don't store them.
- Show attribution wherever the photo appears (round view, stage view, gallery), for example "Photo by Name on Unsplash" with the required links.
- For Unsplash, call the photo's download-tracking endpoint when a host selects it as a target.
- Demo API keys are rate-limited. Cache search results for a short time, debounce the search input, and tell Fatih if higher limits are needed. Hosts should prepare targets before the event.
- The provider keys are app secrets in Secret Manager (§10.4), and only hosts can search.

**Aspect ratio:** every target records its aspect ratio. Generation requests use the nearest aspect ratio the image model supports, so entries and targets look alike on screen and to the judge.

### 5.4 Attempts and generation

1. A player sends a prompt during `round_active`. The backend checks that the caller is an active player in this round, that the deadline hasn't passed (2 s grace), that they have attempts left, that the prompt fits the limit, that none of their attempts is still generating, and that they have a valid key cookie.
2. The backend creates the attempt with status `pending`, so the player and the hosts see "generating…". Then it calls the image model with the room's fixed model and settings: **a text prompt only**, one image, the target's aspect ratio.
3. On success, the image is stored as WebP with a 512 px thumbnail, the AI score is computed in the same request with the same key (§5.5), and the attempt becomes `ok`. This uses one attempt.
4. **Safety refusal:** the status becomes `refused`, the player sees a friendly message, and **no attempt is used**. To prevent spam, a player can have at most 5 refusals per round (`MAX_REFUSALS_PER_ROUND`).
5. **Provider errors** (quota/429, 5xx, timeout): retry at most twice with jittered backoff inside the request, within an overall budget of about 45 s. If it still fails, the status becomes `error` with a clear message, and **no attempt is used**.
6. **Key errors:** the status becomes `error`, and the message tells the player exactly what to fix (§6.3).
7. If the image is generated but the embedding call still fails after retries, the attempt is `ok` without an AI score and **doesn't use an attempt**, so the player can try again. If a final entry has no AI score, its points come from votes only (§5.5).
8. An attempt that started before the deadline may finish after it. The round leaves `round_active` once the deadline has passed and no attempts are pending, and at the latest 30 s after the deadline; attempts still pending at that point are ignored.
9. The player picks one successful attempt as their final entry and can change it until the round ends. If they don't pick one, the backend picks for them: the attempt with the highest AI score when AI scoring is used, otherwise the latest successful attempt.
10. A player with no successful attempt has no entry and gets 0 points for the round.

In every case, the prompt box keeps the player's text after a refusal or an error, so they can edit it instead of typing it again.

When the game starts, the room stores a **model snapshot**: the image, embedding and commentary model IDs and the judge's calibration version. Config changes made during a game never affect it.

### 5.5 Scoring

**AI score (0–100).** The backend computes an embedding of the target (once, then cached) and of each generated image with the same multimodal embedding model, and maps their cosine similarity to a score:

```text
aiScore = round(100 × clamp((cosine − SIMILARITY_FLOOR) / (SIMILARITY_CEIL − SIMILARITY_FLOOR), 0, 1))
```

`SIMILARITY_FLOOR` and `SIMILARITY_CEIL` come from a calibration run during the spike (§7.8.1). Unrelated image pairs should score around 0–10, and near-duplicates 90 or more. Each game stores the calibration version it used.

**Vote score (0–100).** `voteScore = 100 × votes / maxVotes`, where `maxVotes` is the highest number of votes any entry got in that round. If nobody voted, every vote score is 0.

**Round points.** `points = round(w × aiScore + (1 − w) × voteScore)`, where `w` is 1 in AI-only mode, 0 in votes-only mode, and the host's AI weight in mixed mode. For an entry without an AI score (§5.4), `w` is 0 for that entry.

- Hidden entries (§5.7) get 0 points.
- A player's total is the sum of their round points. Equal totals share a rank.
- The round winner is the entry with the most points, and the gallery highlights it.

### 5.6 Voting

- Eligible voters: players (never for their own entry), and spectators and hosts if the settings allow.
- One vote per voter per round, which they can change until voting ends.
- Entries appear without names, in a random order that is the same for everyone in that round.
- The round results show the authors, AI scores, vote counts and points.

### 5.7 Moderation

- Gemini's built-in safety filters are the first line of defence (§5.4).
- **Hide entry:** any host can hide an entry during the reveal, voting or results. It disappears from every view: its file references and prompt are removed from the public documents, and the files route (§7.7) stops serving its image to anyone except hosts. Nobody can vote for it, and it gets 0 points.
- **Kick:** removes a member from the room. They can rejoin with the code.
- **Ban:** removes a member and stops them from rejoining that room.
- Kicked and banned members lose read access immediately, because the security rules check the member status. Their client shows a clear message.

### 5.8 End of game, gallery and history

- **Final screen:** an animated podium for the top three and the full leaderboard. (P1) A short closing line from Gemini.
- **Gallery (P1):** one page per game with every round's target (with attribution, and the original prompt for live targets), all entries with their prompts, scores and votes, and the commentary. Members can always open it. A host can make it public with a link; it is private by default.
- **Past games (P1):** hosts see their games (date, number of players, winner, gallery link) in the host dashboard. The owner can delete a game, which removes its documents and images.
- Data is kept until a host deletes the game. A short privacy notice explains this (§8.3).

### 5.9 Fairness and known limits

- The generator only ever receives text. There is no image input path.
- The model and settings are the same for everyone and stay fixed for the whole game.
- Pasting into the prompt box is blocked by default. A player could still type a description that another tool wrote for them. We accept that: the host announces a fair-play rule, and short timers make it impractical.
- A determined player could find a search photo on Unsplash or Pexels and copy its description. For competitive rounds, hosts should prefer pool or live targets.
- Planned targets, the secret prompts of live targets and other players' attempts can never be read by players before the reveal (§7.5).

---

## 6. Participants' Vertex AI keys (bring your own key)

### 6.1 What participants do in the setup segment

The in-app guide (`/setup/`, in Turkish and English through the message catalogs) walks through these steps with deep links to the right console pages. An English copy lives in `docs/participant-setup.md` for contributors and other communities.

1. Join the Google Developer Program (link to the official page; verify the URL).
2. Redeem the event credit from the link the host shares. This adds the $5 credit to a billing account.
3. Create a Google Cloud project (suggested name: `twys-player`) and link it to that billing account.
4. Enable the Vertex AI API (`aiplatform.googleapis.com`).
5. Create a service account (for example `twys-player`) with the **Vertex AI User** role.
6. Create an **API key bound to that service account** (Credentials → Create credentials → API key → "Authenticate API calls through a service account") and restrict the key to the Vertex AI API.
7. Recommended: create a budget alert on the billing account. Say plainly that a budget alert only warns; it doesn't stop spending. Deleting the key does.
8. Paste the key into the app and press "Check my key".
9. After the event, delete the API key, and optionally the service account or the whole project. The final screen shows these steps again.

The guide also covers troubleshooting: billing not linked, API not enabled, key restricted to the wrong API, a missing role, service-account API key creation blocked by an organisation policy (rare for personal accounts), and quota errors. The spike (§7.8.1) confirms the exact steps and error messages; update the guide from its results. If the spike shows that requests need the project ID, the guide also asks for it, and it is stored inside the encrypted key cookie.

Expected cost per participant for one 8-round game with 2 attempts per round: about 16 images plus negligible embedding calls, roughly $0.60–1.10 depending on the image model. That is well inside the $5 credit. Show this estimate in the guide. (P1) Show a small "≈ $0.04 per image" hint next to the prompt box (`IMAGE_COST_ESTIMATE_USD`).

Fatih follows the same guide to create his own key in a **personal project**, separate from the app project. This also tests the guide.

### 6.2 How the app handles keys

A key never reaches the database, the logs or any storage that JavaScript can read.

1. `PUT /api/me/vertex-key` receives the key over HTTPS, authenticated by the user's session cookie (§7.6).
2. The backend validates it with one cheap call (§6.3).
3. It encrypts the key together with the user's uid, the time it was issued and its expiry, with **AES-256-GCM**, using a key from Secret Manager (`cookie-keys`, a small key set with key IDs so keys can be rotated), and sets the cookie:
   - name `__Host-twys_vk`, `HttpOnly`, `Secure`, `SameSite=Strict`, `Path=/`, no `Domain`, `Max-Age` of 12 hours (`KEY_COOKIE_TTL_HOURS`).
4. Every request that needs Vertex AI (attempts, live targets, pool generation, target embeddings, commentary) decrypts the cookie, checks that its uid matches the signed-in user and that it hasn't expired, uses the key for that request only, and then drops it.
5. `GET /api/me/vertex-key` returns only the status (whether a key is present, when it was validated, when it expires). `DELETE /api/me/vertex-key` clears the cookie. The UI shows "Key ready · expires 23:40" and a "Remove my key" button.
6. Member documents store only `keyReadyUntil`, an advisory value for the lobby display. The real check happens on every call.

Hardening requirements:

- Redact keys and the key cookie in all logs and error messages. Outgoing calls send the key in a header, never in a URL. Add a test that fails if a known fake key ever shows up in captured logs.
- State-changing endpoints are authenticated by the session cookie and require an `Origin` header that matches the host (§7.6). Together with `SameSite=Strict`, this blocks cross-site request forgery.
- Production and test use different cookie encryption keys and different hostnames, so a cookie from one never works in the other.
- The key cookie belongs to one browser. A player who switches devices enters their key again.
- In `local` development (`http://localhost:8080`, §9.2), use cookie names without the `__Host-` prefix if the browser rejects them; never relax the flags in `test` or `production`.

### 6.3 Validation and error messages

Validation uses the cheapest call that proves the key works for what we need. The spike decides which one, for example a token-count request, or a one-token text generation with the cheapest Flash-Lite model. Allow at most 5 validations per user per minute.

Map provider errors to keys in the `errors` namespace of the message catalogs (§8.4), for example `vertexApiDisabled`. The backend returns only the key, and the client shows the translated message with a link to the right step of the guide:

| Situation (confirm the exact errors in the spike) | Message gist |
| --- | --- |
| Vertex AI API not enabled | "Enable the Vertex AI API in your project" |
| Billing not linked, or no credit | "Link your project to the billing account that has your credit" |
| `403 API_KEY_SERVICE_BLOCKED`, or key restricted to another API | "Restrict your key to the Vertex AI API" |
| The service account lacks permission | "Give your service account the Vertex AI User role" |
| Invalid or deleted key | "This key doesn't work. Create a new one" |
| `429` / resource exhausted | "Google is busy right now. Try again in a few seconds" (no attempt used) |
| Safety block | "Safety filters blocked this prompt. Try describing it differently" (no attempt used) |
| Timeout | "Generation took too long. Try again" (no attempt used) |

### 6.4 Which key pays for what

| Call | Paid by | Triggered by |
| --- | --- | --- |
| A player's image generation and its AI score | That player | The player pressing "Generate" |
| Target embedding (pool image added; live or search target confirmed) | The host who did it | That host's action |
| Live target generation and pool image generation | That host | That host's action |
| Round commentary | A host | A host's client, automatically, when the round enters the reveal and commentary is on. If no host is connected, commentary is skipped; the game never waits for it |
| Key validation | The key's owner | The user saving their key |
| Everything else (Cloud Run, Firestore, Storage, Cloud Build) | Fatih's app project | — |

The UI explains this in one sentence wherever it matters, for example "Commentary uses your key: about one call per round".

---

## 7. Architecture

### 7.1 Overview

```mermaid
flowchart LR
    subgraph Browser
        UI["Next.js static app (TR/EN)"]
    end
    subgraph GCP["App project · europe-west1"]
        RUN["Cloud Run service<br/>FastAPI: /api/*, files, static pages"]
        FS[("Firestore")]
        GCS[("Cloud Storage<br/>private bucket")]
        SM["Secret Manager"]
        AUTH["Firebase Auth"]
    end
    VERTEX["Vertex AI<br/>in each participant's own project,<br/>called with their API key"]
    PHOTOS["Unsplash and Pexels"]

    UI -- "HTTPS: session cookie, key cookie" --> RUN
    UI -- "read-only realtime listeners" --> FS
    UI -- "Google sign-in" --> AUTH
    UI -- "hotlinked photos" --> PHOTOS
    RUN --> FS
    RUN --> GCS
    RUN --> SM
    RUN --> AUTH
    RUN -- "caller's API key" --> VERTEX
    RUN -- "search API" --> PHOTOS
```

Key properties:

- **One Cloud Run service per environment** serves the API, the files route and the frontend: one container, one domain, no CORS.
- **The server owns every write and every stored file.** All writes go through the API and the repository layer (§7.5.1), with audit fields. All stored files are served by the authenticated files route (§7.7).
- **Clients read live game state directly from Firestore, read-only.** This is the one deliberate exception to Fatih's development rule that the server is the only database client: realtime listeners are how 50 players see the same round at the same moment, and Fatih approved this exception on 26 November (§18). Security rules deny every write and allow reads only of documents that hold nothing private.
- **The app project has no Vertex AI access at all.** Vertex AI runs in participants' own projects and is billed to their credits.

### 7.2 One container: static frontend and FastAPI

- Next.js is built with `output: 'export'` and `trailingSlash: true`. The app is fully client-side and realtime, so it doesn't need server-side rendering.
- Respect the static export's limits: no middleware, no route handlers, no server actions, no `next/image` optimisation (`unoptimized: true`), and no dynamic route segments without `generateStaticParams`. So room, gallery and pool pages take their IDs from query parameters (`/room/?id=…`), and the locale is the only dynamic segment.
- **Locale prefixes are an implementation detail.** The export generates every page under `/tr/` and `/en/`, but the URL never decides the language (§8.4). Links the app creates (QR codes, invite links, gallery links) have no prefix, for example `/join/?code=K7QF2M`. On a full page load, FastAPI redirects to the prefix of the user's language, including when a URL's prefix disagrees with it.
- FastAPI registers the API routers first (with a JSON 404 for unknown `/api/*` paths), then the files route, then the exported files with `StaticFiles(html=True)`, which also serves `404.html`.
- Cache headers: `/_next/static/*` is immutable for one year; HTML is `no-cache`.
- The multi-stage `Dockerfile` is described in §9.3. Cloud Build and CI build its `runner` target.

### 7.3 Technology choices

| Layer | Choice |
| --- | --- |
| Frontend | Next.js (App Router, static export), TypeScript (strict), Tailwind CSS (design tokens only, §8.2), shadcn/ui, Framer Motion, `next-intl` (static setup, no middleware), Firebase JS SDK (Auth with in-memory persistence; Firestore listeners), `openapi-fetch` with types generated by `openapi-typescript` |
| Backend | Python 3.12 or newer, FastAPI, Pydantic v2 and pydantic-settings, `uv`, `google-genai` (Vertex AI with API keys), `google-cloud-firestore` (async client), `firebase-admin` (ID tokens, session cookies, custom tokens), `google-cloud-storage`, `cryptography` (AES-256-GCM), `httpx`, Pillow |
| Data | Firestore in **Native mode** (needed for realtime listeners), Cloud Storage (private buckets) |
| Auth | Firebase Authentication with Google sign-in, and an httpOnly server session cookie (§7.6) |
| Local development | Docker Compose: a reverse proxy, the frontend and backend dev servers, and the Firebase emulators (Auth, Firestore, Storage) with an offline `demo-` project (§9.2) |
| Hosting | Cloud Run (one service per environment), Artifact Registry |
| Builds and CI/CD | Cloud Build for every deployable image; GitHub Actions for everything else, running `make` targets in containers; Workload Identity Federation |
| Infrastructure | Terraform (run from a pinned container) and idempotent shell scripts behind `make` |
| Tests | pytest, Vitest with Testing Library, `@firebase/rules-unit-testing`, Playwright, k6 or Locust for load, all in containers |
| Phase 2 | LiveKit (voice), Firestore-backed chat |

Pin exact versions of fast-moving libraries (§9.6) and commit the lockfiles.

### 7.4 Configuration

**One image works in every environment.** All configuration, including public configuration such as the Firebase web API key, is read at runtime from environment variables. Nothing environment-specific is baked into the image or committed.

A static export can't read Cloud Run's environment variables, so the frontend loads its runtime configuration from the backend when it starts. `GET /api/public-config` returns, for example:

```json
{
  "environment": "test",
  "environmentLabel": "PR #12 · abc1234",
  "firebase": { "apiKey": "…", "authDomain": "…", "projectId": "…", "appId": "…" },
  "firestoreDatabaseId": "test",
  "timeZone": "Europe/Istanbul",
  "serverTime": "2026-12-05T19:00:00.000Z"
}
```

In `local`, the response also contains the emulator hosts. The Firebase web config is public by design. Clients use `serverTime` to compute a clock offset for countdowns.

Backend settings (pydantic-settings, read from environment variables). The README documents every one of them (§9.8).

| Variable | Purpose | Default |
| --- | --- | --- |
| `ENVIRONMENT` | `production`, `test` or `local` | `local` |
| `ENVIRONMENT_LABEL` | Badge text; set only outside production | empty |
| `GCP_PROJECT_ID` | App project (`demo-twys` in `local`) | — |
| `FIRESTORE_DATABASE_ID` | Firestore database | `(default)` |
| `FILES_BUCKET` | Bucket for stored files | — |
| `FIREBASE_WEB_CONFIG` | Public web config (JSON) | — |
| `APP_TIME_ZONE` | Time zone for displaying and entering dates and times | `Europe/Istanbul` |
| `SESSION_TTL_DAYS` | Session cookie lifetime | `7` |
| `KEY_COOKIE_TTL_HOURS` | Key cookie lifetime | `12` |
| `COOKIE_KEYS` | Key set for the key cookie (AES-256-GCM with key IDs; from Secret Manager) | — |
| `VERTEX_MODE` | `real` or `fake` (§7.8) | `real` |
| `VERTEX_LOCATION` | Location for Vertex AI model calls | `global` |
| `IMAGE_MODEL`, `EMBEDDING_MODEL`, `COMMENTARY_MODEL`, `KEY_CHECK_MODEL` | Model IDs (verify, §7.8) | — |
| `SIMILARITY_FLOOR`, `SIMILARITY_CEIL`, `CALIBRATION_VERSION` | AI score mapping (§5.5) | from the spike |
| `UNSPLASH_ACCESS_KEY`, `PEXELS_API_KEY` | Photo provider keys (from Secret Manager) | — |
| `MAX_MEMBERS_PER_ROOM`, `MAX_REFUSALS_PER_ROUND` | Limits | `50`, `5` |
| `IMAGE_COST_ESTIMATE_USD` | Cost hint in the UI | from current pricing |
| `FIREBASE_AUTH_EMULATOR_HOST`, `FIRESTORE_EMULATOR_HOST`, `STORAGE_EMULATOR_HOST` | Emulators, `local` only | — |

**Fail closed.** In `test` and `production`, the app refuses to start if a required setting or secret is missing (Firebase config, cookie keys, database, bucket). In `production`, `VERTEX_MODE` must be `real` and `ENVIRONMENT_LABEL` must be empty. Missing photo provider keys only disable search, and a missing or empty host allowlist disables host features.

### 7.5 Data access and data model

#### 7.5.1 Server-side data access

- **Repository layer.** All database access lives in `backend/app/repositories/`, one module per collection or aggregate (users, hosts, rooms, rounds, pools, files). Endpoints and services call repository functions and never touch the Firestore client directly. Each repository:
  - maps documents to typed Pydantic models, with defaults for fields that older documents lack;
  - exposes intention-revealing functions (`get_room`, `reserve_room_code`, `record_attempt`, `advance_phase`, …);
  - batches lookups (`get_all` with document references) instead of making one round trip per document.
- **Audit fields on every write.** Every document records `createdAt`, `createdBy`, `updatedAt` and `updatedBy`, filled in by shared helpers (`created_audit(actor)` and `updated_audit(actor)` in `app/repositories/audit.py`). Timestamps are set by the database server (`SERVER_TIMESTAMP`), so they can't be forged or skewed. The actor is `{uid, name}` in documents clients can read, and `{uid, name, email}` only in documents clients can't read, so players never see each other's email addresses. Automatic transitions use the actor `{uid: "system", name: "system"}`. The host dashboard shows the audit trail of pools, pool images and past games, and moderation actions (hide, kick, ban) show who did them.
- **Every endpoint follows one pattern**, the equivalent of the reference project's Server Actions:
  1. a FastAPI dependency checks access first (`require_user`, `require_member`, `require_host`, `require_allowlisted_host`);
  2. a Pydantic model parses and validates the request body;
  3. on failure, a 422 response carries error **keys**, never text, for example `{"error": {"code": "validation", "fields": {"prompt": "tooLong"}}}`;
  4. the repository is called with the actor, so the audit fields are filled in;
  5. the response returns the result. Shared state reaches every client through their listeners.
- **Validate on the server.** Request models live in `app/schemas/`, include length limits and normalisation, and are unit-tested. Text is normalised to Unicode NFC, trimmed and has its whitespace collapsed. Tags are lowercased with Turkish rules ("I" becomes "ı", "İ" becomes "i").
- **Pure logic lives in pure modules.** The state machine, scoring, file access rules, validation helpers and room codes live in `app/game/` and `app/domain/` without any I/O, so they can be unit-tested without emulators. The frontend's pure helpers live in `src/lib/`.
- **Clients never write, and they read through one module.** In the frontend, Firestore is used only in `src/lib/realtime/`, as read-only listener hooks. An ESLint rule forbids importing `firebase/firestore` anywhere else, and forbids its write functions (`setDoc`, `addDoc`, `updateDoc`, `deleteDoc`, `writeBatch`, `runTransaction`) everywhere. This is the frontend's equivalent of the reference project's `server-only` marker.

#### 7.5.2 Data model (Firestore)

Only the backend writes. Clients read what the last column allows. Documents in `private` subcollections, and every top-level collection marked "none", are never readable by clients. Every document also carries the audit fields from §7.5.1.

| Path | Contents | Client read access |
| --- | --- | --- |
| `config/hosts` | Host allowlist (email addresses) | none |
| `users/{uid}` | displayName, email, photoURL, locale, lastSignInAt, keyReadyUntil | none (the API returns the user's own profile) |
| `roomCodes/{code}` | roomId, releasedAt | none |
| `files/{fileId}` | storage path, content type, size, kind (`target`, `attempt`, `attemptThumb`, `poolImage`), roomId, round, attemptId, poolId, ownerUid | none |
| `rooms/{roomId}` | code, ownerUid, hostUids, status (`lobby` / `playing` / `ended`), phase, currentRound, roundCount, phaseEndsAt, pausedRemainingMs, settings, modelSnapshot, mode, locale, galleryPublic | active members |
| `rooms/{roomId}/members/{uid}` | role, status (`active` / `left` / `kicked` / `banned`), displayName, photoURL, joinedAt, keyReadyUntil, totalPoints | active members |
| `rooms/{roomId}/public/leaderboard` | standings: uid, name, photo, totalPoints, rank, lastRoundPoints | active members |
| `rooms/{roomId}/rounds/{n}` | index, status, target (**written only when the round starts**: file ID or provider URL, size, aspect ratio, source, attribution), startedAt, endsAt, votingEndsAt, commentary | active members |
| `rooms/{roomId}/rounds/{n}/private/target` | file ID or provider reference, the secret live prompt, embedding, embedding model | none |
| `rooms/{roomId}/rounds/{n}/attempts/{attemptId}` | uid, attemptNo, prompt, status, errorCode, fileId, thumbFileId, aiScore, isFinal | the attempt's owner, and hosts |
| `rooms/{roomId}/rounds/{n}/progress/{uid}` | attemptsUsed, hasFinal (no content) | active members |
| `rooms/{roomId}/rounds/{n}/public/reveal` | shuffled entries without names: entryId, file IDs, prompt, aiScore, hidden. Written when the reveal starts | active members |
| `rooms/{roomId}/rounds/{n}/private/entryMap` | entryId → uid | none |
| `rooms/{roomId}/rounds/{n}/votes/{voterUid}` | entryId | the voter |
| `rooms/{roomId}/rounds/{n}/public/results` | entries with authors, aiScore, votes, points, rank; the live target's original prompt. Written when the round ends | active members |
| `pools/{poolId}` and `pools/{poolId}/images/{imageId}` | Pool metadata; image source, file ID or provider reference, size, difficulty, tags, attribution, private generation prompt | none (owner, through the API) |
| `pools/{poolId}/images/{imageId}/private/embedding` | embedding vector and model | none |

Design notes:

- **No hot documents.** A single Firestore document sustains about one write per second. Frequent per-player writes go to per-player documents (`attempts`, `progress`, `votes`). Shared documents (`rooms`, `rounds`, `public/*`) change only at phase transitions and on occasional host actions.
- Embeddings live in `private` documents, so clients never download vectors.
- Hiding an entry removes its file references and prompt from the public documents, and the files route refuses its files (§7.7).
- Listing a host's past games needs a composite index on `rooms` (`hostUids` array-contains, `createdAt` descending). The listing goes through the API.
- Room codes have 6 characters from `ABCDEFGHJKMNPQRSTUVWXYZ23456789` (no look-alike characters). They are reserved in `roomCodes` inside a transaction and released when the room ends.
- Data changes stay backwards-compatible with existing documents (§9.6).

### 7.6 Sessions, same-origin check and security rules

**Sessions** follow the reference project's pattern, adapted to the realtime listeners:

1. The user signs in with Google in a popup (`signInWithPopup`). The Firebase JS SDK uses **in-memory persistence**, so the browser stores no auth session of its own.
2. The client sends the fresh ID token to `POST /api/session`. The backend verifies it, creates or updates `users/{uid}`, and sets an httpOnly **session cookie** made with Firebase's session cookie API: `__Host-twys_session`, `HttpOnly`, `Secure`, `SameSite=Strict`, `Path=/`, lasting `SESSION_TTL_DAYS`.
3. Every API call and every file request is authenticated by that cookie.
4. After a page reload, the in-memory SDK session is gone. The client calls `POST /api/session/realtime-token`, and the backend returns a short-lived Firebase custom token for the same uid. The SDK signs in with it, in memory, only so that the Firestore listeners work. No popup is needed while the session cookie is valid.
5. `DELETE /api/session` signs the user out: it clears the cookie, and the client signs the SDK out.
6. Any Google account can sign in, because participants join with a room code. Host features are limited to the allowlist (§3.2).

Verify that the Auth emulator supports session cookies and custom tokens, and how `initializeAuth` with in-memory persistence must be set up for popups.

**Same-origin check.** Every state-changing request (POST, PUT, PATCH, DELETE) must carry an `Origin` header that matches the request's host; a request without `Origin` is rejected. Together with `SameSite=Strict`, this blocks cross-site request forgery.

**Firestore security rules:**

- Deny everything by default, and deny every write: `allow write: if false` everywhere.
- `isActiveMember(roomId)`: the caller is signed in, a member document exists for them, and its status is `active`.
- `isHost(roomId)`: an active member whose role is `host`.
- Read rules follow the table in §7.5.2. Every `private` subcollection is denied. No document that clients can read contains email addresses, keys, secret prompts, embeddings, or other players' attempts before the reveal.
- Rules are not filters: unless the caller is a host, the client must query `attempts` with `where('uid', '==', myUid)`.
- Cover every rule with `@firebase/rules-unit-testing` tests. Include at least: a player can't read another player's attempt, before or after the reveal; a kicked member loses access; nobody can read a `private` document; a non-member can't read a room; no client write succeeds anywhere.
- Rules and indexes live in `firestore.rules` and `firestore.indexes.json`, with one entry per database in `firebase.json`.

### 7.7 Files

- Stored files (targets, attempts, thumbnails, pool images) live in one **private** bucket per environment (uniform access, public access prevention on). They are handled by one files repository (`files/{fileId}`) and one storage module.
- **Browsers reach stored files only through the authenticated route `GET /api/files/{fileId}`.** It checks the session cookie and the access rule for the file's kind, implemented as one pure, unit-tested function:
  - `poolImage`: the pool's owner;
  - `target`: hosts at any time, and active members once its round has started;
  - `attempt` and `attemptThumb`: the attempt's owner and hosts; after the reveal, also active members if it is a final entry that isn't hidden;
  - anyone, without a session, if the game's gallery is public and the file is part of it (targets, and final entries that aren't hidden).
- Access is checked on every request, so hiding an entry or kicking a member takes effect immediately. A short per-instance cache (about 15 s) for membership and room phase keeps the route fast.
- Responses are served sandboxed: the stored content type (always re-encoded WebP, never SVG or HTML), `X-Content-Type-Options: nosniff`, `Content-Security-Policy: sandbox`, `Content-Disposition: inline` and `Cache-Control: private, max-age=600`.
- Grids use the 512 px thumbnails, and full images open on demand. A small in-memory LRU cache for hot thumbnails is an allowed optimisation.
- Uploads: at most 10 MB (stricter than the reference project's 25 MB, because only images are accepted), type checked from the content rather than the extension, re-encoded with Pillow, EXIF removed.
- Storage paths: `rooms/{roomId}/rounds/{n}/target.webp`, `rooms/{roomId}/rounds/{n}/attempts/{attemptId}.webp` (plus `_thumb.webp`), `pools/{poolId}/{imageId}.webp`.
- Two exceptions, because of the providers' terms: Unsplash and Pexels photos are hotlinked from the providers' CDNs (§5.3), and Google profile photos load from Google. When the backend fetches provider photos to compute embeddings, it accepts only the providers' image hostnames and refuses private, link-local and metadata addresses.
- Deleting a game deletes its documents, its `files` entries and its storage prefix.

### 7.8 Vertex AI integration

- One small module, `backend/app/vertex/`, is the only code that talks to Vertex AI. It always creates the client with an **explicit API key** taken from the key cookie (for example `genai.Client(vertexai=True, api_key=…)`; verify against the current SDK). It must never fall back to Application Default Credentials. Since the runtime service account has no Vertex AI permission, a fallback would fail rather than bill Fatih, but the code must not rely on that.
- **Image model:** the cheapest current Gemini image model on Vertex AI that supports text-to-image with aspect-ratio control. At the time of writing, Gemini Flash image models cost very roughly $0.04–0.07 per image, and Imagen 4 models were scheduled for retirement in 2026. Verify the options, prices and availability, and propose your choice to Fatih.
- **Embedding model:** a multimodal embedding model that accepts images, for example `multimodalembedding@001`. Verify which model is current and whether it supports API-key authentication.
- **Commentary model:** a cheap Gemini Flash model with structured JSON output, `{ "headline": "…", "text": "…" }`, at most about 60 words, in the room's language, kind and family-friendly, and never mocking a person. Input: the target and the top entries (up to 4) with their prompts and scores. Timeout 10 s; on failure, skip.
- **Location:** `VERTEX_LOCATION`, default `global`, because the newest Gemini models often appear there first or only there. Cloud Run, Firestore and Storage stay in `europe-west1`.
- **Fake mode** (`VERTEX_MODE=fake`): deterministic placeholder images (Pillow: a gradient with the prompt text drawn on it), deterministic pseudo-scores and canned commentary. Used for local development, CI, E2E and load tests. Allowed in `local` and `test`; the app refuses to start with it in `production`.
- Every Vertex AI call has a timeout, at most two retries with jitter for retryable errors, and a structured log line with duration, model and outcome. Never log the key or the full prompt; log the prompt's length instead.

#### 7.8.1 Spike: API-key authentication and judge calibration (first task)

Use Fatih's personal key. He stores it in a git-ignored `backend/.env.local`; your scripts read it from there and never print it. Run the spike inside the backend container (`docker compose run --rm backend …`). Verify the following and write the results in `docs/spikes/vertex-api-keys.md`:

1. Image generation with the candidate model works with an API key bound to a service account, including aspect-ratio control. Measure the latency.
2. Multimodal image embeddings work with the same key: which endpoint and location, and whether requests need a project ID.
3. Commentary (Gemini text generation with image input) works with the same key.
4. Which call is the cheapest useful validation, and which problems it detects (API disabled, billing missing, wrong API restriction, missing role, invalid key).
5. The exact error codes and messages for those problems. Reproduce the broken setups in Fatih's personal project, with his approval.
6. Calibration: generate or collect about 20 image pairs (near-duplicates, the same subject in different styles, unrelated images) and choose `SIMILARITY_FLOOR` and `SIMILARITY_CEIL`.

Stay within 20 billed calls per session unless Fatih approves more.

If image embeddings don't work with API keys, use these fallbacks in this order, and tell Fatih before building:

- **A.** Score similarity with a Gemini vision model through `generateContent`: a fixed rubric, temperature 0, structured 0–100 output. Simple, but less consistent; average two calls if needed.
- **B.** Compute embeddings in our backend with a small open image-embedding model (for example a SigLIP or CLIP variant) on CPU. Free per call and deterministic, but it makes the image larger, needs more memory, slows cold starts, and the compute runs in Fatih's project.

### 7.9 API (Phase 1)

All endpoints live under `/api`. (Cloud Run reserves `/healthz`: Google's front end answers it with its own 404, so the liveness check is `/api/health`.) They are authenticated by the session cookie unless marked public, follow the endpoint pattern (§7.5.1), return errors as `{ "error": { "code": "…", "fields": { … } } }` with keys from the `errors` namespace (§8.4), and are described in the OpenAPI schema.

| Method and path | Who | Purpose |
| --- | --- | --- |
| `GET /api/health` | public | Liveness check |
| `GET /api/public-config` | public | Runtime configuration (§7.4) |
| `POST /api/session` | anyone with a fresh Google ID token | Create the session cookie and the user profile (§7.6) |
| `POST /api/session/realtime-token` | signed-in user | Custom token for the in-memory Firestore session |
| `DELETE /api/session` | signed-in user | Sign out |
| `GET /api/me` | signed-in user | Own profile |
| `GET`, `PUT`, `DELETE /api/me/vertex-key` | signed-in user | Key status; save and validate; remove (§6.2) |
| `GET /api/me/games` | allowlisted host | Past games (P1) |
| `GET /api/files/{fileId}` | depends on the file (§7.7) | Serve a stored image |
| `POST /api/rooms` | allowlisted host | Create a room; the caller becomes its owner |
| `POST /api/rooms/join` | signed-in user | Join by code as `player` or `spectator` |
| `PATCH /api/rooms/{roomId}` | host | Settings (lobby only) and `galleryPublic` |
| `PATCH /api/rooms/{roomId}/members/{uid}` | host; owner for host roles | Change role, kick, ban |
| `GET /api/rooms/{roomId}/plan` | host | Planned rounds with target previews |
| `PUT /api/rooms/{roomId}/rounds/{n}/target` | host | Set a round's target: a pool image, a search photo or a confirmed live preview |
| `POST /api/rooms/{roomId}/live-targets` | host | Generate a live target preview with the host's key |
| `GET /api/search/photos?provider=&q=&roomId=` | host of that room, or allowlisted host | Unsplash or Pexels search |
| `POST /api/rooms/{roomId}/advance` | member | Idempotent phase transition (`expectedPhase`, `expectedRound`; hosts may force it) |
| `POST /api/rooms/{roomId}/pause`, `/resume`, `/extend` | host | Timer controls (P1) |
| `POST /api/rooms/{roomId}/rounds/{n}/attempts` | player | Generate an attempt |
| `PUT /api/rooms/{roomId}/rounds/{n}/final` | player | Choose the final entry |
| `PUT /api/rooms/{roomId}/rounds/{n}/vote` | eligible voter | Cast or change a vote |
| `POST /api/rooms/{roomId}/rounds/{n}/commentary` | host | Generate the round's commentary with the host's key |
| `PATCH /api/rooms/{roomId}/rounds/{n}/entries/{entryId}` | host | Hide an entry |
| `POST /api/rooms/{roomId}/end` | host | End the game |
| `DELETE /api/rooms/{roomId}` | owner | Delete the game and its files (P1) |
| `GET /api/gallery/{roomId}` | public if published, otherwise members | Gallery data (P1) |
| `GET`, `POST /api/pools`; `GET`, `PATCH`, `DELETE /api/pools/{poolId}` | allowlisted host (owner) | Pools |
| `POST /api/pools/{poolId}/images` | allowlisted host (owner) | Add an image by upload, generation or search import |
| `PATCH`, `DELETE /api/pools/{poolId}/images/{imageId}` | allowlisted host (owner) | Edit difficulty and tags, or remove |

Rate-limit sign-in, joining, key validation and photo search per user. An in-memory limiter per instance is enough for Phase 1.

### 7.10 Realtime state, timers and transitions

- Through `src/lib/realtime/` (§7.5.1), clients listen to the room, its members, the leaderboard, the current round, its `progress` documents, its public `reveal` and `results` documents, and their own attempts and vote.
- Deadlines are server timestamps (`phaseEndsAt`, `endsAt`, `votingEndsAt`). Clients show countdowns using the clock offset from `serverTime`.
- **Transitions** happen only in `advance(roomId, expectedPhase, expectedRound)`: one Firestore transaction that re-reads the state, checks the condition (deadline passed, everyone done, or a host forcing it) and writes the next phase. A call that doesn't match the current state does nothing, so duplicate calls are harmless. Side effects (writing `reveal`, counting votes, computing points, updating the leaderboard) belong to the transition and are idempotent.
- **Who calls `advance`:** host clients call it at the deadline. Other clients call it only if the phase still hasn't changed 3–6 s (random) after the deadline. The backend also checks "everyone is done" after each completed attempt or vote. No background workers are needed; Cloud Tasks-based timers are a Phase 2 option.
- When a round enters the reveal and commentary is on, connected host clients call the commentary endpoint automatically. The backend runs it once per round and ignores duplicates.
- Cloud Run throttles CPU outside requests, so **do all work inside the request**. Never start fire-and-forget tasks that run after the response.

### 7.11 Web security

- Sign-in uses a popup (§7.6). Add the service's run.app hostnames (both the deterministic and the older form) for each environment to the Firebase project's authorised domains.
- Sessions, the same-origin check and the security rules are described in §7.6. Checking whether a session was revoked costs an extra Auth API call, so do it for host actions only. Signing out clears the cookie.
- Headers: `Strict-Transport-Security`; `X-Content-Type-Options: nosniff`; `Referrer-Policy: strict-origin-when-cross-origin`; `Cross-Origin-Opener-Policy: same-origin-allow-popups` (stricter values break the sign-in popup); and a Content Security Policy that allows only what the app uses: the Firebase Auth and Firestore endpoints, the project's `firebaseapp.com` auth domain in frames, and in `img-src` only `'self'` (the files route), `images.unsplash.com`, `images.pexels.com`, Google profile photos, `data:` and `blob:`. The Next.js static export emits inline scripts. Prefer build-time hashes in the CSP; if that is impractical, allow `'unsafe-inline'` for scripts and record the trade-off in `docs/decisions.md`.
- **No user-generated HTML.** Every user input is plain text and is rendered as text; the app never accepts HTML or rich text, and there is no `dangerouslySetInnerHTML`. If rich text is ever added, sanitise it on save and again on render, as the reference project does.
- **No third-party HTML** is ever injected into the page.

### 7.12 Logging and monitoring

- Structured JSON logs on stdout with `severity`, Cloud Trace correlation, and `roomId`, `round` and `uid` where relevant, plus durations and error codes. A logging filter redacts anything that looks like a key or the key cookie.
- Log these events: room created and ended, phase transitions, attempt outcomes and latency, commentary outcomes, key validation outcomes (never the key) and requests rejected for permissions.
- Put a ready-made Cloud Logging query in `docs/event-runbook.md` that shows errors and slow generations live during the event.

### 7.13 Capacity and runtime settings

- Target load: one game with 50 members, with up to about 50 generation requests in flight at the end of a round, each taking 5–30 s. At a reveal, 50 clients load up to 50 thumbnails each through the files route within a few seconds.
- Cloud Run: 1 vCPU, 1 GiB memory, concurrency 80 (the backend is async and image requests are short), request timeout 120 s, CPU throttling on, no start-up CPU boost, minimum instances 0 (production keeps 1 during the event only, §13), maximum instances 5 in production and 2 in test.
- The backend is async end to end. Blocking work (Pillow, `firebase-admin`, Cloud Storage downloads) runs in a thread pool.
- Listener fan-out stays modest: about 50 clients reading a few documents per transition. A 50-member game should cost cents in Firestore reads.

---

## 8. UI and UX

### 8.1 Design direction

The UI should feel like a real game, not a form; that is Fatih's decision, and the game has its own identity. The concept is **a late-night game show for developers**: a dark stage, spotlights in Google's four colours, a blinking text cursor as the main motif (the game is about *typing*), and big moments for the countdown, the reveal and the podium. The reference project's Google for Developers theme still applies to the building blocks: Google's colours as design tokens, and clean, Material-like components (cards, chips, buttons, dialogs) inside theatrical scenes (stage, reveal, podium).

- **Original identity:** design a Type What You See logo of our own, for example an eye whose iris is a blinking cursor made of four coloured segments. Don't use Google logos or *Say What You See* artwork.
- **Typography:** use the Google Sans family, as the reference project's theme does, if its licence allows our use. Check whether Google Sans Flex and Google Sans Code are available under an open licence (for example on Google Fonts) and record what you find. Use Google Sans Code in the prompt box, so typing feels like typing in a terminal. Add one expressive display font for titles, scores and the countdown, so the game has its own voice. If Google Sans can't be used, fall back to open fonts (for example Inter and JetBrains Mono) and tell Fatih. Load fonts with `next/font`.
- **Motion:** Framer Motion for the countdown ring, flip-card reveals, score count-ups and confetti. Respect `prefers-reduced-motion`.
- **Sound (P1):** optional effects, **off by default**, because participants are on Meet and sound from their speakers would leak into the call. A mute toggle is always visible.
- **Tone of copy:** playful, short and inclusive, in natural Turkish and English rather than literal translations.
- **Footer:** "A GDG Trabzon community project · Not an official Google product", the GDG Trabzon logo (Fatih provides the file; follow the GDG brand guidelines), and links to the repository and the privacy notice.
- **Reuse shared components.** Build each recurring piece once in `src/components/` and reuse it: button, chip, card, dialog, toast, avatar with colour ring, key status chip, timer ring, entry card, image with attribution, environment badge, language switcher. Don't build one-off variants.

### 8.2 Design tokens

**Use design tokens only.** Tokens are defined once in `globals.css` and exposed as Tailwind theme colours (`bg-primary`, `bg-surface`, `text-muted`, `bg-warning-container`, …). Components never use raw hex values or arbitrary Tailwind colours; a lint rule enforces this.

| Token | Value | Use |
| --- | --- | --- |
| `primary` | `#4285F4` (Google blue) | Primary actions, links, focus |
| `danger` | `#EA4335` (Google red) | Timer warnings, destructive actions |
| `warning` | `#FBBC04` (Google yellow) | Highlights; `warning-container` for the environment badge |
| `success` | `#34A853` (Google green) | Success, "key ready", winners |
| `stage` | `#0B1020` | Page background (dark theme) |
| `surface` | `#151B2E` | Cards and panels |
| `on-surface` | `#F5F7FB` | Main text on dark |
| `muted` | `#9AA4B8` | Secondary text |

- Derive `*-container` and `on-*` tokens for each colour, and light-theme values for projectors and daylight. The dark theme is the default.
- Each player gets one of the four colours as an accent (`player-1` to `player-4` tokens) for the avatar ring and the entry frame.
- Check every text and background pair against WCAG AA, and never use colour as the only signal; pair it with an icon or a label.

### 8.3 Screens

Routes are shown without the locale prefix (§7.2).

| Screen | Route | Highlights |
| --- | --- | --- |
| Landing | `/` | Sign in with Google, join with a code, create a room (allowlisted hosts), link to the setup guide, language switcher, link to the privacy notice |
| Setup guide | `/setup/` | The step-by-step guide (§6.1) with deep links, "Check my key", key status, "Remove my key", troubleshooting |
| Join | `/join/?code=` | Code entry (pre-filled from the QR code), choice of player or spectator, key readiness check |
| Lobby | `/room/?id=` | Room code and QR code, member list with roles and key-ready badges; for hosts: settings panel, round planner, co-host and moderation controls |
| Round, player view | same | Target image with attribution; monospace prompt box with a live character count (paste blocked if set); timer ring; attempts left; a generating animation with fun messages; own attempts with AI scores; final entry selection |
| Round, spectator view | same | Target, timer, "12/20 done" progress; no entry content before the reveal |
| Round, host console | same | Everything spectators see, plus per-player progress, round controls (start, end early, pause, extend) and attempt previews for moderation |
| Reveal | same | Flip-card grid of entries without names, with prompts; AI score count-up; commentary card; hide buttons for hosts |
| Voting | same | Tap to vote; own entry disabled; timer |
| Round results | same | Authors revealed, points gained, the live target's original prompt, leaderboard movement |
| Final | same | Podium with confetti, full leaderboard, gallery link, reminder to delete the key |
| Stage view | `/stage/?id=` | Made for screen sharing in Meet at 1920×1080: a huge room code and QR code in the lobby, target and timer, progress, reveal, results and podium. No controls, no private data |
| Host dashboard | `/host/` | Past games (P1) and pools, with their audit trail (§7.5.1) |
| Pool editor | `/host/pool/?id=` | Upload, generate, import from search, difficulty and tags |
| Gallery | `/gallery/?id=` | Read-only gallery of a game (§5.8) |
| Privacy | `/privacy/` | What is stored, who sees it, how long it is kept, and whom to contact. Fatih reviews the text |

- Desktop first, because people type on laptops with Meet open, but the game must be fully playable on a phone 375 px wide.
- **Forms keep the user's input when something fails:** validation errors keep every field, and the prompt box keeps its text after a refusal or an error.
- Every error state has a friendly message and a next step. Every loading state has a skeleton or an animation.
- Being kicked or banned, the room ending, the key expiring and losing the connection each get a clear screen or banner.

### 8.4 Languages

- The UI is bilingual (Turkish and English) and has a language switcher. **The language comes from a cookie set by the switcher (`twys_locale`). Without the cookie, `Accept-Language` decides, and Turkish is the default.** The URL's locale prefix never decides (§7.2).
- **No hard-coded UI strings.** Every string lives in the message catalogs `frontend/messages/tr.json` and `frontend/messages/en.json`.
- **A unit test enforces catalog parity:** both catalogs have the same keys, the same placeholders and tags (`{name}`, `<b>`) for each key, and no empty messages.
- **Errors travel as keys.** The backend returns keys from an `errors` namespace (for example `tooLong`, `invalidOption`, `roomNotFound`, `vertexApiDisabled`), and the client translates them.
- **One time zone.** Dates and times are displayed and entered in `APP_TIME_ZONE` (default `Europe/Istanbul`), which `/api/public-config` provides; for example "Key ready · expires 23:40". Countdowns are durations and need no time zone.
- **Turkish text rules.** Sorting by name uses `localeCompare(…, "tr")`, and case folding uses `toLocaleLowerCase("tr")`. The backend has an equivalent helper for tags (§7.5.1).
- Commentary is generated in the room's language setting (§5.2).

### 8.5 Accessibility

- The game can be played with the keyboard alone (prompt box, attempt selection, voting), with visible focus styles.
- Images have alt text: the provider's description for photos, and the prompt for entries after the reveal.
- Timers announce the last 10 seconds politely to screen readers, and animations respect reduced motion.

### 8.6 Environment badge

When `environmentLabel` is set, the header shows the **"Test environment · {label}"** badge on the `warning-container` token, translated into the current language. Production shows nothing (§10.9.3).

---

## 9. Development rules and tooling

These rules come from Fatih's reference project (a Next.js and Firebase app on Google Cloud). Language-neutral rules apply as written; stack-specific rules are mapped to this stack. §18 shows where each rule lives in this spec.

### 9.1 Language and comments

- **Code is English:** code, code comments, commit messages, PR titles and descriptions, and repository docs (`README.md`, `docs/`).
- **Replies to Fatih are in Turkish**, and notes for him go in `.claude/notes/` in Turkish (§0.2).
- **Comments explain the why, not the what:** intent, constraints and non-obvious decisions. Don't comment what the code already says.

### 9.2 Docker everywhere

- **Everything runs in containers:** development, tests and builds. Never rely on Node.js, Python or another runtime installed on the host, and never add workflows that run `npm`, `node`, `python` or `uv` directly on the runner. gcloud, gh and Docker are the host tools, as in the reference project. Terraform (a pinned `hashicorp/terraform` image), the Firebase CLI and Playwright also run in containers.
- **The compose stack** (`compose.yaml`):

  | Service | What it does |
  | --- | --- |
  | `proxy` | Caddy (or similar) on `http://localhost:8080`: `/api/*` goes to the backend, everything else to the frontend dev server, including hot-reload websockets. One origin, as in production, so cookies, the same-origin check and the CSP behave the same |
  | `frontend` | Next.js dev server with the source bind-mounted |
  | `backend` | FastAPI with reload and the source bind-mounted; `ENVIRONMENT=local`, `VERTEX_MODE=fake` by default |
  | `emulators` | Firebase Auth, Firestore and Storage emulators with the offline demo project `demo-twys`, so development never touches real data. Emulator data persists in the gitignored `.emulator-data/` folder |

- The backend reaches the Storage emulator through `STORAGE_EMULATOR_HOST`. Verify that `google-cloud-storage` works with it; if not, add a `fake-gcs-server` service.
- **Add dependencies inside the containers:** `docker compose run --rm --no-deps frontend npm install <pkg>` or `docker compose run --rm --no-deps backend uv add <pkg>`, then rebuild.
- **Every new service or script gets a compose entry or a Make target.** Document commands as `docker compose …` or `make …`.
- **One image works in every environment** (§7.4).

### 9.3 Dockerfile targets

There is one multi-stage `Dockerfile`. The reference project's targets are split per side, because this project has two languages:

| Reference target | Here | Contents |
| --- | --- | --- |
| `deps` | `frontend-deps`, `backend-deps` | `npm ci` from `package-lock.json`; `uv sync --frozen` from `uv.lock` |
| `dev` | `frontend-dev`, `backend-dev` | The dev servers; compose bind-mounts the source |
| `test` | `frontend-test`, `backend-test` | Lint, typecheck and unit tests |
| `builder` | `frontend-builder` | `next build` (static export to `out/`) |
| `runner` | `runner` | A minimal Python image with the backend and the static files, a non-root user, and `uvicorn` on `$PORT` |

### 9.4 Make targets

| Target | What it does |
| --- | --- |
| `make up`, `make down` | Start or stop the dev stack with hot reload and the emulators |
| `make test` | Lint, typecheck and unit tests in the `frontend-test` and `backend-test` containers. CI runs exactly this |
| `make test-integration` | Backend integration tests and security rules tests against the emulators |
| `make e2e` | Playwright, in a container, against the compose stack |
| `make lint`, `make shell SERVICE=…`, `make install` | Helpers inside the dev containers |
| `make prod` | Runs the production image (`runner`) locally against the emulators, to check the real build |
| `make openapi`, `make check-openapi` | Export the schema and regenerate the TypeScript types; fail if they are out of date |
| `make tf-check` | Terraform `fmt -check` and `validate`, in a container |
| `make gcp-bootstrap` | One time: create the project if needed, the Terraform state bucket and the bootstrap APIs (§10.2) |
| `make gcp-shared-setup`, `make gcp-prod-setup`, `make gcp-test-setup` | Terraform plan, approval and apply for that root, then the post-apply steps (§10.3, §10.9.4) |
| `make deploy`, `ENVIRONMENT=test make deploy` | Deploy the current commit from a developer machine (§10.9.7); production refuses while a `deploy:main` hold is active |
| `CONFIRM=test make gcp-test-reset` | Wipe test data (§10.9.6) |
| `make gcp-firestore-rules` | Deploy security rules for `ENVIRONMENT`: test first, production with approval |
| `make gcp-hosts ACTION=add EMAIL=…` | Manage the host allowlist for `ENVIRONMENT` (`add`, `remove`, `list`) |
| `make event-mode-on`, `make event-mode-off` | Production minimum instances 1 or 0 (service-level, so no new revision), and the deploy freeze on or off (§13); `on` refuses while a hold is active |
| `make rollback` | Send production traffic back to the previous revision (needs approval; refused while a hold is active) |

### 9.5 Conventions and API types

- **Backend:** `uv`, `ruff` (lint and format), `mypy` (strict for `app/`), `pytest` with `pytest-asyncio`.
- **Frontend:** `npm`, ESLint (including the Firestore rule from §7.5.1 and the no-raw-colour rule from §8.2), Prettier, `tsc --noEmit`, Vitest.
- **API types:** the backend exports its OpenAPI schema (`make openapi`), and `openapi-typescript` generates `frontend/src/lib/api/schema.d.ts` from it. Firestore document models are Pydantic models included in the schema, so the frontend uses generated types for Firestore documents too. CI fails if the generated types are out of date.
- Git, commit and PR rules are in §1.6.
- `docs/decisions.md` records decisions: date, decision, reason, alternatives considered.

### 9.6 Version awareness and data compatibility

- **Check the documentation of the installed version before writing framework code.** Next.js may be newer than your training data: if the installed package ships its own guides (for example in `node_modules/next/dist/docs/`), read them first and follow deprecation notices. Do the same for fast-moving Python libraries such as `google-genai` and `firebase-admin`.
- **Pin exact versions** of fast-moving libraries: Next.js, React, `next-intl`, the Firebase SDKs, `google-genai`, FastAPI. Use ranges only where drift is harmless. Commit the lockfiles.
- **Data changes stay backwards-compatible** with existing documents. Read old shapes with defaults, migrate lazily on the next save where possible, and state in the PR how many existing documents are affected.

### 9.7 Repository layout

```text
/
├── PROJECT_SPEC.md            # this file
├── CLAUDE.md  AGENTS.md       # short agent rules (§0.2)
├── README.md  LICENSE  CONTRIBUTING.md  SECURITY.md
├── Makefile  compose.yaml
├── Dockerfile  .dockerignore  .gcloudignore  cloudbuild.yaml
├── firebase.json  firestore.rules  firestore.indexes.json
├── frontend/                  # Next.js app (static export)
│   ├── src/app/[locale]/…
│   ├── src/components/        # shared components (§8.1)
│   ├── src/lib/               # pure helpers; realtime/ holds the read-only Firestore hooks
│   ├── src/lib/api/           # generated API types
│   └── messages/tr.json  messages/en.json
├── backend/                   # FastAPI app
│   ├── app/                   # main, config, auth, keys, vertex, files, api, schemas, repositories, game, domain
│   └── tests/integration/     # unit tests sit next to the code in tests/ packages
├── firestore-tests/           # security rules tests
├── e2e/                       # Playwright
├── load/                      # load test scripts
├── infra/terraform/           # shared/, production/, test/ roots and modules/
├── scripts/gcp/               # common.sh and the operational scripts
├── docs/                      # decisions, deployment, guides, runbook, spikes
├── .claude/settings.json      # committed: project settings, no co-author trailer
├── .claude/settings.local.json  # gitignored: personal settings
├── .claude/notes/             # gitignored: Turkish notes for Fatih
└── .github/
    ├── workflows/             # ci.yml, test-environment.yml, deploy-production.yml, production-hold-trigger.yml
    └── pull_request_template.md
```

### 9.8 Documentation

- **`README.md`:** what the product does, the stack, architecture notes, the data model, local development (`make up`), every configuration variable (§7.4) and a short deployment section.
- **`docs/*.md`:** one document per subsystem, kept up to date in the same PR as the code change: `deployment.md` (§10.9.8), `participant-setup.md` (the English copy of the in-app guide), `host-guide.md`, `event-runbook.md` (§13), `spikes/vertex-api-keys.md` (§7.8.1) and `decisions.md`.
- **Explanations for Fatih** go in `.claude/notes/` in Turkish (§0.2).

---

## 10. Infrastructure, environments and CI/CD

### 10.1 Overview

- Two environments live in **one GCP project**: **production** and **test** (Fatih sometimes calls it "dev"). They share no resources and no data, except what the platform forces them to share: the Firebase project (and therefore the Google sign-in setup) and the Workload Identity pool.
- **Cloud Build builds every container image**, for both environments. GitHub Actions does everything else: CI checks, orchestrating deploys and commenting on PRs.
- **Merging to `main` deploys production automatically.** This is the primary path; `make deploy` and the temporary, discouraged `deploy:main` label are secondary paths (§10.8).
- **The test environment uses label-driven PR deploys** (§10.9), adapted from a design that already works well in another project of Fatih's.
- Infrastructure is defined in **Terraform**. Operations (build, deploy, reset, rules, allowlist) are idempotent scripts behind `make`. All of these tools run in containers except gcloud, gh and Docker (§9.2).

### 10.2 Bootstrap (one time, with approval)

1. Check whether `type-what-you-see` can be the project ID by trying to create the project. If the ID is taken, stop and ask Fatih (§2.5).
2. Fatih links the project to a billing account; don't do this yourself. If he wants one, he also sets a budget alert for the project (suggested: $10 per month).
3. Create the Terraform state bucket `<PROJECT_ID>-tfstate` (regional, versioning on, uniform access).
4. Add Firebase to the project and create the web app, with Terraform's `google-beta` provider or with the Firebase CLI if Terraform can't do it.
5. Enable Google sign-in in Firebase Authentication. If this needs a console click, or would require upgrading to Identity Platform, ask Fatih to do it.
6. Fatih confirms the GitHub repository. Record its **numeric ID** for Workload Identity Federation.
7. Write every console-only or secret step for Fatih as step-by-step Turkish instructions in `.claude/notes/` (§1.1).

### 10.3 Terraform layout

Three roots with separate state, so that applying the test root can never change production:

| Root | Contains |
| --- | --- |
| `infra/terraform/shared` | The required APIs: Cloud Run, Artifact Registry, Cloud Build, Firestore, Firebase, Firebase Rules, Identity Toolkit, Secret Manager, IAM, IAM Credentials, Security Token Service, Cloud Storage, Service Usage, Resource Manager. **Not Vertex AI.** Also the Firebase project and web app, and the Workload Identity pool `github` with its GitHub OIDC provider |
| `infra/terraform/production` | The production instance of `modules/environment`, and the `prod-deployer` service account with its bindings |
| `infra/terraform/test` | The test instance of `modules/environment`, and the `test-deployer` service account with its bindings |

For one environment, `modules/environment` creates: the Firestore database (Native mode, `europe-west1`, delete protection on in production); the files bucket; the build bucket (with a lifecycle rule that deletes uploaded sources after 7 days and logs after 30); the Artifact Registry repository with a cleanup policy that keeps the 3 most recent images and every image tagged `serving` or `previous`, so the image of a running or rollback revision is never deleted; the runtime and build service accounts; the secret containers (values are added separately, §1.4); and the Cloud Run service (public `roles/run.invoker` for `allUsers`, settings from §7.13, deletion protection on in production).

How Terraform and deploys work together:

- Terraform creates the Cloud Run service with a placeholder image and all static settings: service account, scaling, environment variables, secret references. Deploys own the **image**, the **`ENVIRONMENT_LABEL`** variable and the service labels `twys-source` and `twys-sha`. Use `lifecycle.ignore_changes` or an equivalent approach so that `terraform plan` stays clean after deploys, and record the approach in `docs/decisions.md`.
- The post-apply steps live in scripts that the `make gcp-*-setup` targets run: deploying Firestore rules and indexes, adding the service's hostnames to the Firebase Auth authorised domains, configuring GitHub with `gh`, seeding the host allowlist and printing the URL.
- Never run Terraform from CI. Run it from a pinned container image through `make`, passing a short-lived access token from `gcloud auth print-access-token` (never printed). Verify that both the Google provider and the GCS state backend accept it.

### 10.4 Resources per environment

| Resource | Production | Test |
| --- | --- | --- |
| Cloud Run service | `type-what-you-see` | `type-what-you-see-test` |
| Firestore database | `(default)` | `test` |
| Runtime service account | `type-what-you-see-run` | `type-what-you-see-test-run` |
| Build service account | `type-what-you-see-build` | `type-what-you-see-test-build` |
| Deployer service account (CI) | `prod-deployer` | `test-deployer` |
| Artifact Registry repository | `type-what-you-see` | `type-what-you-see-test` |
| Files bucket (private) | `<PROJECT_ID>-files` | `<PROJECT_ID>-files-test` |
| Build bucket (sources kept 7 days, logs 30 days) | `<PROJECT_ID>-builds` | `<PROJECT_ID>-builds-test` |
| Secrets | `cookie-keys`, `unsplash-access-key`, `pexels-api-key` | the same names ending in `-test` |
| Host allowlist | `config/hosts` in `(default)` | `config/hosts` in `test` |
| Firebase Auth authorised domains | the production service's run.app hostnames | the test service's run.app hostnames |
| `VERTEX_MODE` | `real` (enforced) | `real` by default; `fake` allowed for load tests |

### 10.5 IAM (least privilege)

**Runtime service account**, one per environment:

- `roles/datastore.user` with an IAM condition that limits it to its own database:
  `resource.name == 'projects/<PROJECT_ID>/databases/<DB>' || resource.name.startsWith('projects/<PROJECT_ID>/databases/<DB>/')`, where `<DB>` is `(default)` or `test`.
- `roles/storage.objectAdmin` on its own files bucket only.
- `roles/secretmanager.secretAccessor` on its own secrets only.
- `roles/iam.serviceAccountTokenCreator` on itself only, to sign Firebase custom tokens (§7.6).
- A custom role with only the Firebase Authentication permissions needed for session cookies (for example `firebaseauth.users.createSessionCookie` and `firebaseauth.users.get`; verify the exact permissions). Firebase Auth is shared by both environments, so never grant a broad role such as Firebase Authentication Admin: the test runtime account must not be able to change or delete users.
- **No Vertex AI role.**

**Build service account**, one per environment: `roles/artifactregistry.writer` on its own repository, `roles/storage.objectAdmin` on its own build bucket (to read the uploaded source and write logs), and `roles/logging.logWriter` if the chosen logging option needs it.

**Deployer service account**, one per environment, used by GitHub Actions through Workload Identity Federation:

- `roles/cloudbuild.builds.editor` on the project (Cloud Build can't be scoped more narrowly) and `roles/serviceusage.serviceUsageConsumer`.
- `roles/iam.serviceAccountUser` on **its own environment's** build and runtime service accounts, so it can only run builds as its own build account and deploy with its own runtime account.
- `roles/storage.objectAdmin` on its own build bucket (uploading the source and streaming logs).
- `roles/artifactregistry.writer` on its own repository, to check whether an image already exists and to move the `serving` and `previous` tags. The images themselves are pushed by Cloud Build.
- `roles/run.developer` on its own Cloud Run service.
- `roles/datastore.indexAdmin` with the same database condition as its runtime account.

**Default service accounts:** make sure builds can only run as the dedicated build accounts. In particular, a deployer must not be able to submit a build that runs as the Compute Engine default service account or the legacy Cloud Build service account, which may hold broad roles such as Editor. Inspect these accounts during M0 and propose the narrowest fix (for example removing the automatic Editor grant); it is an IAM change, so it needs approval.

**Workload Identity Federation:**

- Pool `github`, with an OIDC provider for `https://token.actions.githubusercontent.com` and the attribute condition `assertion.repository_id == '<REPO_ID>'`. The numeric ID survives renames and can't be re-registered by someone else.
- The attribute mapping includes `attribute.repository_id = assertion.repository_id` and `attribute.repo_ref = assertion.repository_id + '@' + assertion.ref`.
- `test-deployer`: `roles/iam.workloadIdentityUser` for `principalSet://iam.googleapis.com/projects/<PROJECT_NUMBER>/locations/global/workloadIdentityPools/github/attribute.repository_id/<REPO_ID>`.
- `prod-deployer`: the same role, but only for `principalSet://iam.googleapis.com/projects/<PROJECT_NUMBER>/locations/global/workloadIdentityPools/github/attribute.repo_ref/<REPO_ID>@refs/heads/main`, so no pull request workflow can ever get production credentials. Even a `deploy:main` hold is deployed by the workflow on `main` (§10.8). Verify that this principal format works.

If a permission turns out to be missing, add the narrowest role that works and record it. Never fall back to broad roles such as Editor or Owner.

### 10.6 Image builds (Cloud Build)

Every image is built by Cloud Build from the repository's `Dockerfile` (target `runner`) using `cloudbuild.yaml`, running as the environment's build service account in `europe-west1`. CI and `make deploy` use the same script, `scripts/gcp/build-image.sh <git-sha>`:

```bash
#!/usr/bin/env bash
# Sketch: verify the flags against the current gcloud documentation.
# Usage: build-image.sh <git-sha> [source-dir]
# The script and cloudbuild.yaml come from this checkout. source-dir may be another
# checkout (a held PR in the production workflow), so that code never runs with deploy credentials.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/common.sh"
sha="${1:?usage: build-image.sh <git-sha> [source-dir]}"
source_dir="${2:-.}"
image="${IMAGE_BASE}:${sha}"
if gcloud artifacts docker images describe "$image" --project "$PROJECT_ID" >/dev/null 2>&1; then
  echo "Reusing existing image ${image}"
  exit 0
fi
gcloud builds submit "$source_dir" \
  --project "$PROJECT_ID" --region "$REGION" \
  --config "$here/../../cloudbuild.yaml" \
  --substitutions "_IMAGE=${image}" \
  --service-account "projects/${PROJECT_ID}/serviceAccounts/${BUILD_SERVICE_ACCOUNT}" \
  --gcs-source-staging-dir "gs://${BUILD_BUCKET}/source" \
  --gcs-log-dir "gs://${BUILD_BUCKET}/logs"
```

- The script and `cloudbuild.yaml` always come from the checkout the script runs from, and the source directory can be another checkout (§10.8.3).
- Images are tagged with the **full commit SHA** everywhere. An existing image for a commit is reused, so a failed rollout can be retried quickly.
- Builds that run as a user-specified service account must set a logging option; here, logs go to the build bucket. Make sure the deployer can stream them. If streaming doesn't work with least privilege, submit with `--async` and poll the build status instead.
- `.gcloudignore` keeps `node_modules`, build output, `.env*` files, `.claude/notes/` and other local files out of the uploaded source.
- The build bucket's lifecycle rule deletes uploaded sources after 7 days and logs after 30 days.
- Use cheap Docker layer caching (for example `--cache-from` the previous image) to keep builds fast.

### 10.7 CI (`.github/workflows/ci.yml`)

CI runs on every pull request and every push to `main`. It never deploys anything and never gets cloud credentials. Every job runs `make` targets in containers, so CI runs exactly what developers run (§9.4):

- `make test`: lint, typecheck and unit tests for the frontend and the backend, including the catalog parity test.
- `make test-integration`: backend integration tests and security rules tests against the emulators.
- `make e2e`: the Playwright smoke test (one host, three players, fake mode) against the compose stack.
- `make check-openapi` and `make tf-check`.
- A build of the production image (`docker build --target runner`) **without pushing**. Deployable images are only ever built by Cloud Build (§10.6).

Branch protection on `main`, configured with `gh` after approval: pull requests required, only squash merges allowed, CI must pass, branches must be up to date before merging, no force pushes.

### 10.8 Production deploys (`.github/workflows/deploy-production.yml`)

All production deploys go through one workflow. It runs only from `main`, as `prod-deployer`, one run at a time, and it first decides what production should run. Every production deploy therefore runs in code that a pull request can't change.

| Path | When | Notes |
| --- | --- | --- |
| **Merge to `main`** (primary) | Every merged PR | Production runs the new `main`. A merge also ends any hold, because the held PR no longer contains the latest `main` |
| **`deploy:main` label** (temporary, discouraged) | A PR needs real production data to be tested, and the test environment wasn't enough | At most 4 hours, one PR at a time, with Fatih's explicit approval each time (§10.8.2) |
| **`make deploy`** (manual) | Redeploys and emergencies, from a clean checkout of `main` | Needs approval; refused while a hold is active (§10.9.7) |
| **`make rollback`** | Production misbehaves | Needs approval; refused while a hold is active |

#### 10.8.1 What production should run

On every run, `scripts/gcp/production-target.sh` decides from the current state of GitHub and Cloud Run:

1. **Freeze:** if `PROD_DEPLOY_FREEZE` is `true`, remove `deploy:main` from every open PR with a comment, and deploy nothing. On a push event, fail the run, so that a merge during the freeze doesn't go unnoticed.
2. **One hold at a time:** among open PRs from this repository that carry `deploy:main`, the PR that was labelled first holds production. Remove the label from the others, with a comment naming the PR that holds production.
3. **End the hold** (remove the label, and comment with the reason) when the holding PR:
   - was labelled 4 hours ago or more (the time comes from the PR's timeline);
   - doesn't contain the latest `main`, because its head is behind `main`;
   - failed CI for its head commit.

   If CI is still running, keep the label and wait for the next run.
4. **Desired state:** the holding PR's head commit (`pr-<N>`), otherwise the head of `main`.
5. **Actual state:** the production service's labels `twys-source` and `twys-sha`.
6. **Deploy** when the desired and actual states differ. Scheduled runs only start, update or end holds. They never move production from one `main` commit to another, so a failed `main` deploy (or a rollback) isn't undone every 10 minutes. The one exception is self-healing: a `main` commit whose push run never got to try (a queued run is replaced by a newer one, see `concurrency`) is deployed by the next run. Pushes and manual dispatches (`reason=manual`) deploy `main` whenever it differs; the trigger workflow dispatches with `reason=hold`, which only reconciles holds.

The workflow runs on every push to `main`, on manual dispatch, when the trigger workflow dispatches it (§10.8.2), and every 10 minutes on a schedule, for hold expiry and self-healing. Scheduled runs are free in public repositories. GitHub may delay scheduled runs by a few minutes, so a hold can last slightly longer than 4 hours, and it disables schedules after 60 days without activity in a repository; re-enable the workflow if that happens.

#### 10.8.2 The temporary `deploy:main` hold

`deploy:main` puts an **unmerged PR on production for at most 4 hours**, for the rare change that can only be tested with real production data. It is deliberately inconvenient:

- **Only with Fatih's explicit approval, each time** (§1.2). Claude Code never adds the label on its own and never uses it to skip the test environment.
- **Only for safe changes:** the PR was verified on test first, its CI is green, and it contains the latest `main`. It changes nothing in Firestore rules, Terraform, IAM, secrets or environment variables, and its data changes are additive only: production returns to `main` afterwards, so `main` must still be able to read everything the PR writes.
- **Never during the event freeze.**
- **Time limit:** 4 hours from when the label was added. The repository variable `PROD_HOLD_MAX_HOURS` can lower this limit but never raise it.
- **New commits** pushed to the PR while the label is on are deployed to production too, as long as they still meet these conditions.
- **The hold ends** when the time is up, when someone removes the label, when the PR is closed or merged, when anything is merged to `main`, or when one of the conditions above stops being true. Production then goes back to the latest `main` automatically.
- **The PR gets one comment that is kept up to date:** what production is running and until when (in `APP_TIME_ZONE`), and later why the hold ended. The PR description records why the test environment wasn't enough and what was checked in production.

`.github/workflows/production-hold-trigger.yml` only starts the production workflow right away when something changes on a labelled PR. It has no cloud credentials, and the production workflow checks everything again from `main`:

```yaml
name: Production hold trigger

on:
  pull_request:
    types: [labeled, unlabeled, synchronize, reopened, closed]

permissions:
  contents: read

jobs:
  dispatch:
    name: Ask the production workflow to reconcile
    # Same-repository PRs only, and only events about the hold label or a PR that carries it.
    if: >-
      github.event.pull_request.head.repo.full_name == github.repository &&
      (github.event.label.name == 'deploy:main' ||
       contains(github.event.pull_request.labels.*.name, 'deploy:main'))
    runs-on: ubuntu-latest
    permissions:
      actions: write
    env:
      GH_TOKEN: ${{ github.token }}
    steps:
      # Events created with GITHUB_TOKEN don't start workflows, except workflow_dispatch.
      - run: gh workflow run deploy-production.yml --ref main -R "$GITHUB_REPOSITORY" -f reason=hold
```

Label changes made by the production workflow itself use `GITHUB_TOKEN`, so they never trigger this workflow again.

#### 10.8.3 Every deploy: candidate, smoke test, promote

1. Build the image with Cloud Build (`scripts/gcp/build-image.sh`), or reuse an existing one.
2. Deploy the Firestore indexes (`scripts/gcp/deploy-firestore.sh --indexes-only`). Indexes are additive. Firestore **rules** are never deployed by CI (§9.4).
3. Deploy a **candidate revision that gets no traffic**, tagged `candidate`.
4. Smoke-test the candidate's URL: `/api/health`, `/api/public-config` (environment `production`, no label) and the landing page.
5. If the smoke test passes, send 100 % of traffic to the candidate, record what is running in the service labels `twys-source` (`main` or `pr-<N>`) and `twys-sha`, and move the image tags `serving` and `previous` (§10.3). If it fails, production keeps serving the previous revision, and the run fails and reports. A failed hold deploy also ends the hold.

`scripts/gcp/deploy.sh` wraps `gcloud run deploy … --no-traffic --tag candidate` for `--candidate`, and `gcloud run services update-traffic … --to-revisions <candidate revision>=100` plus the labels and image tags for `--promote`. `make rollback` (`scripts/gcp/rollback.sh`) sends all traffic to the newest ready revision that runs the image tagged `previous`, swaps the `serving` and `previous` tags and records `twys-source=rollback`; scheduled runs leave a rollback alone until the next merge or a manual dispatch. It is allowed during the event freeze, because it is the event-day fallback. `make deploy` refuses during the freeze. Verify these commands, and check how traffic behaves on the very first deploy after Terraform created the service.

**Only scripts from `main` ever run with production credentials.** The workflow checks out `main` into `trusted/` and runs every script from there. A held PR's code is checked out into `source/` and only handed to Cloud Build, which builds it with the trusted `cloudbuild.yaml` as the build service account; it never runs on the runner. Its `Dockerfile` still runs inside Cloud Build with the production build account, so Fatih approves holds only for PRs he has reviewed.

```yaml
name: Deploy production

# Every production deploy goes through this workflow (spec §10.8). It runs only
# from main, as prod-deployer, one run at a time, and first decides what
# production should run: the latest main, or a PR that holds deploy:main.

on:
  push:
    branches: [main]
  workflow_dispatch:
    inputs:
      reason:
        description: "manual redeploys main if it differs; hold only reconciles deploy:main holds"
        type: choice
        options: [manual, hold]
        default: manual
  schedule:
    - cron: "*/10 * * * *" # hold expiry and self-healing (§10.8.1)

permissions:
  contents: read

# A newer run replaces a queued one; a running rollout is never cut off halfway.
concurrency:
  group: production
  cancel-in-progress: false

env:
  ENVIRONMENT: production
  HOLD_LABEL: deploy:main
  MARKER: "<!-- production-hold -->"

jobs:
  deploy:
    name: Reconcile production
    # Never from forks or copies of the repository, and only from main.
    if: github.repository == 'fatihatagunn/type-what-you-see' && github.ref == 'refs/heads/main'
    runs-on: ubuntu-latest
    permissions:
      contents: read
      id-token: write
      issues: write
      pull-requests: write
      actions: write # to dispatch itself again after a failed hold deploy
    env:
      GH_TOKEN: ${{ github.token }}
      EVENT: ${{ github.event_name }}
      REASON: ${{ inputs.reason }}
      FREEZE: ${{ vars.PROD_DEPLOY_FREEZE }}
      HOLD_MAX_HOURS: ${{ vars.PROD_HOLD_MAX_HOURS }}
    steps:
      # Scripts always come from main. A held PR's code is only handed to Cloud Build.
      - name: Check out main (trusted scripts)
        uses: actions/checkout@v5
        with:
          ref: main
          path: trusted
          persist-credentials: false

      - uses: google-github-actions/auth@v3
        with:
          workload_identity_provider: ${{ vars.GCP_WORKLOAD_IDENTITY_PROVIDER }}
          service_account: ${{ vars.GCP_PROD_DEPLOYER }}

      - uses: google-github-actions/setup-gcloud@v3

      - name: Decide what production should run
        id: target
        run: trusted/scripts/gcp/production-target.sh

      - name: Check out the code to deploy
        if: steps.target.outputs.action == 'deploy'
        uses: actions/checkout@v5
        with:
          ref: ${{ steps.target.outputs.sha }}
          path: source
          persist-credentials: false # the token must not reach the uploaded build source

      # The auth action writes its credentials file into the workspace root, not
      # into source/, so it is never uploaded with the build source.
      - name: Build the image with Cloud Build
        if: steps.target.outputs.action == 'deploy'
        env:
          SHA: ${{ steps.target.outputs.sha }}
        run: trusted/scripts/gcp/build-image.sh "$SHA" source

      - name: Create database indexes
        if: steps.target.outputs.action == 'deploy'
        run: trusted/scripts/gcp/deploy-firestore.sh --indexes-only --from source/firestore.indexes.json

      - name: Deploy a candidate revision without traffic
        if: steps.target.outputs.action == 'deploy'
        env:
          SHA: ${{ steps.target.outputs.sha }}
        run: trusted/scripts/gcp/deploy.sh --candidate "$SHA"

      - name: Smoke-test the candidate
        if: steps.target.outputs.action == 'deploy'
        run: trusted/scripts/gcp/smoke-test.sh --candidate

      - name: Send all traffic to the candidate
        if: steps.target.outputs.action == 'deploy'
        env:
          SHA: ${{ steps.target.outputs.sha }}
          SOURCE: ${{ steps.target.outputs.source }}
        run: trusted/scripts/gcp/deploy.sh --promote "$SHA" "$SOURCE"

      # Comments on the PRs (hold started, updated or ended). After a failed hold
      # deploy it removes the label and dispatches this workflow again.
      - name: Report
        if: always() && steps.target.outputs.action == 'deploy'
        env:
          OUTCOME: ${{ job.status }}
          SHA: ${{ steps.target.outputs.sha }}
          SOURCE: ${{ steps.target.outputs.source }}
          PR: ${{ steps.target.outputs.pr }}
          UNTIL: ${{ steps.target.outputs.until }}
          PREVIOUS_SOURCE: ${{ steps.target.outputs.previous_source }}
          ENDED: ${{ steps.target.outputs.ended }}
          RUN_URL: ${{ github.server_url }}/${{ github.repository }}/actions/runs/${{ github.run_id }}
        run: trusted/scripts/gcp/production-report.sh
```

### 10.9 Test environment

This section adapts Fatih's reference design, "Set up a separate test environment with label-driven PR deploys". Its principles are unchanged; §10.10 lists what was adapted and why, and §18 maps the development rules.

#### 10.9.1 Goal

There is **one** test environment. It lives in the same GCP project as production but shares **no resources or data** with it (§10.4). Production stays untouched even if test is misconfigured. Shared parts are acceptable only where the platform forces them: Firebase Auth belongs to the project, so the Google sign-in mechanism is shared, but the host allowlist and all data stay separate.

#### 10.9.2 One switch: `ENVIRONMENT`

All operational scripts live in `scripts/gcp/` and source a shared `common.sh`, which derives every resource name from a single variable:

```bash
PROJECT_ID="${PROJECT_ID:-<PROJECT_ID>}"
REGION="${REGION:-europe-west1}"
APP="type-what-you-see"
ENVIRONMENT="${ENVIRONMENT:-production}"
case "$ENVIRONMENT" in
  production) suffix="" DEFAULT_DATABASE="(default)" ;;
  test) suffix="-test" DEFAULT_DATABASE="test" ;;
  *) echo "Unknown ENVIRONMENT: ${ENVIRONMENT} (use production or test)" >&2; exit 1 ;;
esac
SERVICE="${SERVICE:-${APP}${suffix}}"
REPOSITORY="${REPOSITORY:-${APP}${suffix}}"
SERVICE_ACCOUNT="${SERVICE_ACCOUNT:-${APP}${suffix}-run@${PROJECT_ID}.iam.gserviceaccount.com}"
BUILD_SERVICE_ACCOUNT="${BUILD_SERVICE_ACCOUNT:-${APP}${suffix}-build@${PROJECT_ID}.iam.gserviceaccount.com}"
DATABASE="${DATABASE:-$DEFAULT_DATABASE}"
FILES_BUCKET="${FILES_BUCKET:-${PROJECT_ID}-files${suffix}}"
BUILD_BUCKET="${BUILD_BUCKET:-${PROJECT_ID}-builds${suffix}}"
IMAGE_BASE="${IMAGE_BASE:-${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPOSITORY}/app}"
secret_name() { printf '%s%s' "$1" "$suffix"; }   # secret_name cookie-keys -> cookie-keys-test
# service_url: prints the deterministic <service>-<project-number>.<region>.run.app URL
# from the service's run.googleapis.com/urls annotation, as in the reference project.
```

Every script works for both environments; for example, `ENVIRONMENT=test make deploy` deploys the current commit to test from a developer's machine. Unknown values fail loudly. The Terraform roots must produce exactly the names in §10.4 and `common.sh`; define the names in one Terraform `locals` block per environment and keep both in sync.

The app reads the database name from `FIRESTORE_DATABASE_ID`, which defaults to `(default)`. Only the test service sets it.

#### 10.9.3 Showing what is deployed: the environment badge

- Non-production deployments set the `ENVIRONMENT_LABEL` env var, for example `PR #61 · abc1234` or `main · abc1234`.
- The header shows a yellow **"Test environment · <label>"** badge when it is set (§8.6), using the design tokens and i18n, and nothing when it isn't. Production never sets it, and the backend refuses to start in production if it is set.

#### 10.9.4 Provisioning (`make gcp-test-setup`)

The setup is **idempotent**: it checks before creating anything and is safe to re-run. It exports `ENVIRONMENT=test`, then:

1. Runs `terraform plan` for `infra/terraform/test` (and `shared`, if anything there is missing), shows the plan, waits for approval and applies it. This covers the APIs (including `sts` and `iamcredentials` for keyless GitHub authentication), the `test` database, the runtime, build and deployer accounts with their conditions, the repository and its cleanup policy, the buckets, the secret containers, the Cloud Run service with the minimal runtime settings (§7.13) and the Workload Identity binding.
2. Deploys the test database's rules and indexes.
3. Sets up the test integrations: adds the test service's hostnames to the Firebase Auth authorised domains, checks that every test secret has a version (and writes the commands for any missing ones in `.claude/notes/` for Fatih, §1.4), and seeds the test host allowlist.
4. Configures GitHub with `gh`: the repository variables `GCP_WORKLOAD_IDENTITY_PROVIDER` and `GCP_TEST_DEPLOYER` (variables, not secrets, because they aren't sensitive) and the `deploy:test` label.
5. Deploys the current `main` for the first time and prints the test URL, preferring the deterministic `<service>-<project-number>.<region>.run.app` URL from the `run.googleapis.com/urls` annotation.

`make gcp-prod-setup` does the same for production, with `GCP_PROD_DEPLOYER`, `PROD_DEPLOY_FREEZE=false` and the `deploy:main` label instead of `deploy:test` (§10.8.2). The label's description says that it is temporary and needs Fatih's approval.

#### 10.9.5 Label-driven PR deploys (`.github/workflows/test-environment.yml`)

| Action on the PR page | Result |
| --- | --- |
| Add `deploy:test` | The PR is built and deployed. **Last one wins:** the label is removed from any other open PR, with a comment on that PR saying which PR took over. |
| Push to a labelled PR | Each new commit is deployed. |
| Merge a labelled PR | The **base branch** it merged into (usually `main`) is deployed, so test keeps running merged code. |
| Remove the label | The PR is no longer followed. The current deployment stays. |

There are no special test branches. Normal `feature/*`, `fix/*` and `chore/*` branches and their PRs are used, and the label decides which PR runs on test.

The workflow is the reference workflow with one change: Cloud Build builds the image, so the Docker setup, registry login and `docker/build-push-action` steps are replaced by one build step.

```yaml
name: Test environment

on:
  pull_request:
    types: [labeled, synchronize, reopened, closed]

permissions:
  contents: read

env:
  LABEL: deploy:test
  ENVIRONMENT: test
  PROJECT_ID: <PROJECT_ID>
  REGION: europe-west1
  SERVICE: type-what-you-see-test
  IMAGE_BASE: europe-west1-docker.pkg.dev/<PROJECT_ID>/type-what-you-see-test/app
  MARKER: "<!-- test-environment -->"

jobs:
  deploy:
    name: Deploy to test
    # Same-repository PRs only (forks get no credentials), and only events
    # about the deploy label or a labelled PR; closed only when merged.
    if: >-
      github.event.pull_request.head.repo.full_name == github.repository &&
      contains(github.event.pull_request.labels.*.name, 'deploy:test') &&
      (github.event.action != 'labeled' || github.event.label.name == 'deploy:test') &&
      (github.event.action != 'closed' || github.event.pull_request.merged)
    runs-on: ubuntu-latest
    permissions:
      contents: read
      id-token: write
      issues: write
      pull-requests: write
    # One deploy at a time. A newer request replaces a queued one; a running
    # deploy is never cut off halfway.
    concurrency:
      group: test-environment
      cancel-in-progress: false
    env:
      GH_TOKEN: ${{ github.token }}
      PR: ${{ github.event.pull_request.number }}
      ACTION: ${{ github.event.action }}
      HEAD_REF: ${{ github.event.pull_request.head.ref }}
      BASE_REF: ${{ github.event.pull_request.base.ref }}
    steps:
      - name: Resolve what to deploy
        id: target
        run: |
          # A queued run may start after the label moved to another PR.
          if ! gh pr view "$PR" -R "$GITHUB_REPOSITORY" --json labels --jq '.labels[].name' | grep -qxF "$LABEL"; then
            echo "skip=true" >>"$GITHUB_OUTPUT"; exit 0
          fi
          if [ "$ACTION" = closed ]; then
            ref="$BASE_REF"
            sha="$(gh api "repos/$GITHUB_REPOSITORY/commits/$BASE_REF" --jq .sha)"
            name="$BASE_REF · ${sha:0:7}"
          else
            ref="$HEAD_REF"
            # Latest head, in case more commits arrived while queued.
            sha="$(gh pr view "$PR" -R "$GITHUB_REPOSITORY" --json headRefOid --jq .headRefOid)"
            name="PR #$PR · ${sha:0:7}"
          fi
          printf 'skip=false\nref=%s\nsha=%s\nname=%s\n' "$ref" "$sha" "$name" >>"$GITHUB_OUTPUT"

      - name: Take over the test environment
        if: steps.target.outputs.skip == 'false' && github.event.action == 'labeled'
        run: |
          for other in $(gh pr list -R "$GITHUB_REPOSITORY" --label "$LABEL" --state open --json number --jq '.[].number'); do
            [ "$other" = "$PR" ] && continue
            gh pr edit "$other" -R "$GITHUB_REPOSITORY" --remove-label "$LABEL"
            gh pr comment "$other" -R "$GITHUB_REPOSITORY" --body \
              "The test environment was taken over by #$PR, so this PR is no longer deployed there. Add the \`$LABEL\` label again to deploy it."
          done

      - uses: actions/checkout@v5
        if: steps.target.outputs.skip == 'false'
        with:
          ref: ${{ steps.target.outputs.sha }}

      - uses: google-github-actions/auth@v2
        if: steps.target.outputs.skip == 'false'
        with:
          workload_identity_provider: ${{ vars.GCP_WORKLOAD_IDENTITY_PROVIDER }}
          service_account: ${{ vars.GCP_TEST_DEPLOYER }}

      - uses: google-github-actions/setup-gcloud@v2
        if: steps.target.outputs.skip == 'false'

      # Changed from the reference: Cloud Build builds and pushes the image (§10.6).
      - name: Build the image with Cloud Build
        if: steps.target.outputs.skip == 'false'
        env:
          SHA: ${{ steps.target.outputs.sha }}
        run: scripts/gcp/build-image.sh "$SHA"

      # The deployer may only manage the test database's indexes, not rules.
      - name: Create database indexes
        if: steps.target.outputs.skip == 'false'
        run: scripts/gcp/deploy-firestore.sh --indexes-only

      - name: Deploy
        id: deploy
        if: steps.target.outputs.skip == 'false'
        env:
          IMAGE: ${{ env.IMAGE_BASE }}:${{ steps.target.outputs.sha }}
          ENVIRONMENT_LABEL: ${{ steps.target.outputs.name }}
        run: |
          # ^|^ switches gcloud's list separator so values may contain commas.
          gcloud run deploy "$SERVICE" --image "$IMAGE" --region "$REGION" --project "$PROJECT_ID" \
            --update-env-vars "^|^ENVIRONMENT_LABEL=${ENVIRONMENT_LABEL}" --quiet
          url="$(bash -c 'source scripts/gcp/common.sh && service_url')"
          echo "url=$url" >>"$GITHUB_OUTPUT"

      - name: Report on the pull request
        if: steps.target.outputs.skip == 'false'
        env:
          URL: ${{ steps.deploy.outputs.url }}
          REF: ${{ steps.target.outputs.ref }}
          SHA: ${{ steps.target.outputs.sha }}
          RUN_URL: ${{ github.server_url }}/${{ github.repository }}/actions/runs/${{ github.run_id }}
        run: |
          if [ "$ACTION" = closed ]; then
            what="Merged, so the test environment now runs \`$REF\` at $SHA."
          else
            what="This PR is deployed to the test environment at $SHA. New commits are deployed automatically while the \`$LABEL\` label is on."
          fi
          body="$MARKER
          🧪 **Test environment:** $URL

          $what

          [Deploy log]($RUN_URL) · $(date -u '+%Y-%m-%d %H:%M UTC')"
          # Keep one updated comment per PR instead of one per push.
          comment="$(gh api "repos/$GITHUB_REPOSITORY/issues/$PR/comments" --paginate \
            --jq '.[] | select(.body | startswith(env.MARKER)) | .id' | tail -n 1)"
          if [ -n "$comment" ]; then
            gh api -X PATCH "repos/$GITHUB_REPOSITORY/issues/comments/$comment" -f body="$body" >/dev/null
          else
            gh pr comment "$PR" -R "$GITHUB_REPOSITORY" --body "$body"
          fi
```

Details that matter (each one fixed a real problem in the reference project):

- **Fork guard.** Fork PRs never get cloud credentials.
- **Re-check the label at the start of the job.** A queued run can start after the label has moved to another PR.
- **Fetch the latest head SHA.** Don't trust the SHA in the event payload; more commits may have arrived while the run was queued.
- **`cancel-in-progress: false`.** A half-finished rollout is worse than a slightly late one.
- **A single PR comment, found by an HTML marker.** It is updated on every deploy instead of a new comment being added each time.
- **Images tagged with the commit SHA.**

`scripts/gcp/deploy-firestore.sh` uses gcloud and the Firestore and Firebase Rules REST APIs (with `curl` and `jq`), or runs the Firebase CLI in a container, so it never needs Node.js on the runner (§9.2). Its `--from` option picks the index file; by default it uses the one in the script's own checkout.

The normal CI workflow (§10.7) stays separate and never deploys anything.

#### 10.9.6 Resetting test data (`CONFIRM=test make gcp-test-reset`)

- Deletes every document in the `test` database except `config/hosts`, and every object in the test files bucket.
- **Refuses** to run unless `ENVIRONMENT=test`, the database is `test` **and** `CONFIRM=test` are all set. It must be impossible to point it at production by mistake.
- Afterwards, it prints what to redo: sign in again, re-create pools, and re-enter keys if the testers' cookies have expired.
- Give Fatih a heads-up before running it (§1.2).

#### 10.9.7 Deploying from a developer machine

`ENVIRONMENT=test make deploy` for test, and `make deploy` for production (approval required; normally merges deploy production):

- Refuses to run with a dirty working tree.
- Builds remotely with Cloud Build through `build-image.sh`, tagged with the commit SHA. If an image for that commit already exists, it is reused, so a failed rollout can be retried quickly.
- Rolls out only the new image and keeps the service's settings and env vars, which Terraform owns.
- For test, sets `ENVIRONMENT_LABEL` to `<branch> · <short sha>`.
- For production, uses the same candidate, smoke test and promote flow as the production workflow (§10.8.3), records `main` in the service labels, and refuses to run while a `deploy:main` hold is active.

#### 10.9.8 Documentation to write

- **`docs/deployment.md`:** both environments, the resource table, provisioning, deploys, the label behaviour table, reset, rollback and event mode.
- **README:** a short paragraph that points to that document.

#### 10.9.9 Verification checklist

After setup, check each item and report the results:

- [ ] Labelling a PR deploys it, the PR gets a comment with the URL, and the test header shows `Test environment · PR #N · sha`.
- [ ] Production shows no badge.
- [ ] A push to the labelled PR redeploys it automatically.
- [ ] Labelling a second PR removes the label from the first PR and comments there.
- [ ] Merging a labelled PR deploys the base branch to test, and production deploys the same merge through the candidate flow.
- [ ] The test runtime account can't read the production database; try it and confirm you get a permission error. The production runtime account can't read the test database.
- [ ] `test-deployer` can't push to the production repository, deploy the production service or run builds as any account other than the test build account. `prod-deployer` can't be used from a pull request.
- [ ] Neither runtime account can call Vertex AI.
- [ ] The test runtime account can't change or delete Firebase Auth users.
- [ ] A state-changing request without a matching `Origin` header is rejected.
- [ ] Test integrations use only test values: authorised domains, secrets, bucket and allowlist.
- [ ] A key cookie set on test doesn't work on production.
- [ ] The reset script refuses to run without `CONFIRM=test`.
- [ ] A failing smoke test leaves production on the previous revision.
- [ ] `PROD_DEPLOY_FREEZE=true` blocks production deploys.
- [ ] With approval, adding `deploy:main` to a PR deploys it to production through the candidate flow; the PR gets one comment with the end time, and the service labels show `pr-<N>`.
- [ ] A push to the held PR is deployed to production.
- [ ] A second PR labelled `deploy:main` loses the label, with a comment naming the PR that holds production.
- [ ] Removing the label, closing the PR, merging anything to `main`, and the 4-hour limit each end the hold and put the latest `main` back on production.
- [ ] A PR that is behind `main` or has failing CI can't take a hold, and with the freeze on the label is removed and nothing is deployed.
- [ ] Editing scripts in a held PR doesn't change how it is deployed; the production workflow runs only scripts from `main`.
- [ ] The cleanup policy never deletes the image of the serving or previous revision.

### 10.10 What changed from the reference design

| Reference design | This project | Why |
| --- | --- | --- |
| The image is built in GitHub Actions with `docker/build-push-action` | Cloud Build builds it through `scripts/gcp/build-image.sh`; the Docker setup and registry login steps are gone | Fatih: every image is built in Cloud Build |
| `test-deployer` pushes images (`artifactregistry.writer`) | A build service account per environment pushes images. Deployers keep `artifactregistry.writer` on their own repository only to move the `serving` and `previous` tags, and get `cloudbuild.builds.editor`, `serviceusage.serviceUsageConsumer`, `iam.serviceAccountUser` on their own build account and access to their own build bucket | Cloud Build pushes the image; the tags protect running images from the cleanup policy |
| `setup-test-env.sh` creates resources imperatively | Terraform roots (`shared`, `production`, `test`); `make gcp-test-setup` runs plan, approval and apply, then the post-apply steps | Fatih: infrastructure in Terraform |
| Production deploys are not covered | `deploy-production.yml` decides what production runs, from `main` only: merges (primary), manual dispatch, a schedule and the temporary `deploy:main` hold. `prod-deployer` is usable only from `refs/heads/main`; a candidate revision and a smoke test come before traffic moves; a freeze switch | Fatih: production deploys on merge, plus a time-limited label for exceptional production tests |
| The app reads its environment variables at runtime | The static frontend loads `/api/public-config`, and the badge label comes from there | A static export can't read Cloud Run env vars |
| Integrations: inbound email, OAuth callbacks, webhooks | Firebase Auth authorised domains, the files bucket, secrets (cookie keys, Unsplash, Pexels) and the host allowlist | This project has no inbound email or webhooks |
| CI builds the production image | CI runs `make` targets in containers and builds the production image without pushing or credentials | Deployable images come only from Cloud Build (Fatih); the CI build is a check, as the development rules ask |
| Image tags: full SHA in CI, short SHA from developer machines | Full SHA everywhere; labels show the short SHA | Every path can reuse an existing image |
| Reset deletes every document | Reset keeps `config/hosts` | Test hosts can still create rooms after a reset |
| — | `VERTEX_MODE=fake` allowed in test, refused in production | Load and E2E tests without spending anyone's credit |
| `make <cloud>-test-setup`, `make <cloud>-test-reset` | `make gcp-test-setup`, `make gcp-test-reset` | `<cloud>` is `gcp` |

---

## 11. Testing strategy

Where tests live:

- **Frontend unit tests** (Vitest) sit next to the code in `__tests__/` folders.
- **Backend unit tests** (pytest) sit next to the code in `tests/` packages, for example `app/game/tests/test_scoring.py`. Integration tests live in `backend/tests/integration/`.
- Security rules tests live in `firestore-tests/`, E2E tests in `e2e/` and load tests in `load/`.

| Level | What | How |
| --- | --- | --- |
| Unit | Schemas and normalisation (NFC, Turkish case folding), pure logic (state machine, scoring, file access rules, room codes), formatting, access rules, catalog parity, key cookie encryption, expiry and uid binding, error mapping, log redaction | `make test` |
| Integration | API with the Auth, Firestore and Storage emulators and fake Vertex AI: the full room lifecycle, sessions and the same-origin check, permissions per role, the files route, idempotent `advance`, concurrent attempts and votes, kick and ban | `make test-integration` |
| Security rules | Every read rule in §7.5.2, both allowed and denied cases, and denied writes everywhere | `make test-integration` |
| E2E | Playwright with several browser contexts: a host, three players and a spectator play two rounds in fake mode; a smoke test in Turkish and English | `make e2e`, in CI |
| Load | 50 simulated members, 8 rounds, fake mode, on the test environment. Check p95 latency of the API and the files route, no failed transactions and no permission errors | `load/`, before the dry run |
| Real Vertex AI smoke test | One short game on test with real keys (Fatih's and testers'), within the call budget (§1.2) | Manual, at each milestone |
| Dry run | The GDG Trabzon team plays a full game on test with their own keys, starting from the setup guide | M3 |

- **Always run `make test` before opening a PR**, and report the numbers in the PR description (§1.6).
- **Check user-facing changes in the real app**, not only with tests: in the local stack (a headless browser against the emulators), or with `make prod` for build-related changes, and then on the test environment for anything that involves real integrations (sign-in, Vertex AI, photo providers, files).
- Aim for at least 80 % line coverage in `game/`, `domain/`, `keys/` and `vertex/` (excluding fake mode).
- Automated tests never call the real Vertex AI.

---

## 12. Phases and milestones

The dates are targets in Europe/Istanbul time and assume the event takes place between 5 and 10 December. Adjust them when Fatih fixes the date.

| Milestone | Target | Scope | Exit criteria |
| --- | --- | --- | --- |
| **M0 Foundations** | 27–28 Nov | The spike (§7.8.1). Repository scaffold with `CLAUDE.md`, the compose stack, the Dockerfile targets and the Make targets (§9); CI; FastAPI serving a placeholder page with `/api/public-config`, sessions and the badge. Bootstrap, Terraform (shared, test, production), Workload Identity Federation and GitHub configuration. Label deploys and the production pipeline | Fatih has reviewed the spike report; the verification checklist (§10.9.9) passes |
| **M1 Core loop** | 29 Nov – 1 Dec | Sign-in, host allowlist, rooms, codes, roles, kick and ban, co-hosts. The key setup flow and a first version of the setup guide. The full round flow with timers, real and fake Vertex AI, AI score, final entry, reveal, voting, scoring, leaderboard and podium. Pool targets (upload, generate) and live targets. Security rules and their tests | A full game can be played on test with three real keys |
| **M2 Phase 1 complete** | 1–2 Dec | The `deploy:main` hold (§10.8.2). Unsplash and Pexels search with attribution. Stage view with the QR code. Complete Turkish and English. Theme and motion polish. Hiding entries. The (P1) features: commentary, gallery, past games, pause and extend, the cost hint and sounds. The load test | Ready for the dry run; the load test passes |
| **M3 Dry run and release** | 3–4 Dec | Team dry run on test, fixes, release to production and a rehearsal of the event-day runbook (§13) | Fatih signs off; the freeze is on |

**Cut line.** If time runs short, first postpone the `deploy:main` hold until right after the event (it is off during the event freeze anyway). Then drop features in this order: sounds, pause and extend, past games, gallery, the cost hint, "Surprise me" search, commentary, and last, photo search. Never cut: key security, security rules, the fairness rules, the test environment, the setup guide, moderation (hide, kick, ban) or the stage view.

Phase 2 starts after the event (§16).

---

## 13. Event-day runbook

Write `docs/event-runbook.md` (in English) from this list, and a Turkish checklist for Fatih in `.claude/notes/`.

**A week before:** Fatih creates the event on the GDG Community platform and requests the participant credits through Google's process. He shares the event link and the setup guide.

**Three days before:** the team dry run on test, and a list of fixes.

**Two days before:** make sure no PR carries `deploy:main`, release to production, then set `PROD_DEPLOY_FREEZE=true`.

**The day before:** hosts prepare their pools and plan rounds **in production**. Test sign-in and key setup with a fresh Google account. Confirm that the Unsplash and Pexels keys work. Check the logs.

**Two hours before:** `make event-mode-on` (production keeps 1 minimum instance; confirms the freeze; needs approval). Hosts set their keys, and the owner promotes the co-hosts.

**During the event:**

1. Setup segment (15–20 minutes): Fatih shares the setup guide on Meet and walks through it, while co-hosts help in the Meet chat. Anyone whose key doesn't work joins as a spectator and can switch to player between rounds.
2. The game: the stage view is shared in Meet, and the host console runs in another window.
3. Someone watches the event log query (§7.12) for errors.

**Afterwards:** remind everyone to delete their key, publish the gallery, run `make event-mode-off`, lift the freeze, collect feedback, and write a short retrospective in `docs/`.

**Fallbacks:**

- If the image model is unavailable, a host can switch the model for **new** games only; a running game keeps its model snapshot.
- If production misbehaves, run `make rollback` (with approval).
- If Vertex AI is unavailable for everyone, the game can't run: pause and reschedule.

---

## 14. Risks and mitigations

| Risk | Impact | Mitigation |
| --- | --- | --- |
| API-key authentication doesn't support an endpoint we need (embeddings are the most likely) | The AI judge is blocked | The spike on day one; fallbacks A and B (§7.8.1) |
| Participants get stuck in setup (billing, API, key restrictions) | People can't play | A clear guide with deep links, precise error messages, validation before the game, the spectator fallback, a dry run with newcomers |
| Quota errors or slow generations at the end of a round | Frustration, unfairness | Retries, no attempt used on errors, a 2 s grace period, a generous default round time, the load test |
| A leaked key | Participants' money | Encrypted HttpOnly cookie, redaction, no storage, 12-hour expiry, the reminder to delete keys, runtime accounts without Vertex AI access |
| About a week to build everything | Missing features | Milestones, the cut line, fake mode so work doesn't wait on real keys |
| Hot Firestore documents | Errors under load | Per-player documents, writes to shared documents only at transitions, the load test |
| Authorization lives in two places: API checks and Firestore read rules | A rule could expose data that the API protects | Clients can read only documents designed to be shared within a room; deny by default; no client writes; `private` subcollections; rules tests for every path |
| Photo provider rate limits (Unsplash demo keys) | Search fails | Prepare targets in advance, caching, Pexels as a second provider |
| A deploy during the event | Disruption | The freeze switch, candidate revisions with smoke tests, rollback |
| A temporary `deploy:main` hold breaks production, or writes data that `main` can't read | Broken production after the hold | Fatih's approval each time, one hold at a time, a 4-hour limit, green CI, the latest `main` included, additive data changes only, never rules, Terraform, IAM, secrets or env vars, off during the freeze, scripts only from `main` |
| Copyright | Legal and ethical problems | Only licensed provider photos with attribution, the host's own uploads, and generated images |
| Players copying descriptions from other tools | Fairness | Paste blocked, short timers, a fair-play rule, pool and live targets |

---

## 15. Open questions and defaults to confirm

Use the default until Fatih answers, and list these in your first plan (in Turkish). The item marked **Review** is a deliberate adaptation of Fatih's development rules that he hasn't confirmed yet; don't change it without asking.

Decided on 26 November: the read-only client listeners stay (§7.1, §18), and production deploys come primarily from merges to `main`, with `make deploy` and the temporary `deploy:main` hold as secondary paths (§10.8).

| # | Question | Default until answered |
| --- | --- | --- |
| 1 | **Review:** Look and feel. A real game theme with its own identity (Fatih's decision), using the Google for Developers tokens and Material-like components inside it (§8.1) | As described in §8.1 |
| 2 | Whether the Google Sans family can be used under its licence | Verify; otherwise open fonts |
| 3 | Project ID if `type-what-you-see` is taken (`twys` is too short to be a GCP project ID) | Ask; suggest `twys-game` |
| 4 | Owner and name of the GitHub repository (Fatih's account or a GDG Trabzon organisation) | Ask before bootstrap |
| 5 | Event date | Plan for 5 December |
| 6 | Fatih's Google account address for the host allowlist | Ask |
| 7 | Hosts don't play, and don't vote by default | As described in §3.2 |
| 8 | The default settings in §5.2 (8 rounds, 180 s, 2 attempts, 120 characters, 45 s voting, 50/50 weight) | As described |
| 9 | Pasting blocked by default | On |
| 10 | Players see their AI score after each attempt | On |
| 11 | Anonymous voting; spectators can vote | On; on |
| 12 | Sounds off by default | Off |
| 13 | Which image model to use after the spike (cost versus quality) | The cheapest suitable Flash image model |
| 14 | Unsplash and Pexels apps and keys (Fatih registers them) | Search is disabled until the keys exist |
| 15 | GDG Trabzon logo files | A placeholder until provided |
| 16 | Privacy notice text in Turkish and English | You draft it, Fatih reviews it |
| 17 | A custom domain | None; use the Cloud Run URL |

---

## 16. Phase 2 outline (after the first event)

Design Phase 1 so these fit without a rewrite; for example, store the `mode` field and keep role checks in one place.

- **Team mode:** the host creates teams (manually or auto-balanced, 2–5 members each). Every member can generate attempts with their own key, and the team picks one final entry. Points go to the team, and nobody can vote for their own team.
- **Text chat:** an "All" channel and a team channel. Messages go through the API (at most 300 characters, about one message every 2 seconds per user), and hosts can delete messages and mute users.
- **Voice with LiveKit:** one LiveKit room for everyone and one per team. Clients join both: an open microphone in the team room, and push-to-talk to everyone. Hosts can mute participants. The backend issues LiveKit tokens with grants per role, and the LiveKit keys live in Secret Manager. Start with LiveKit Cloud (check its current free tier); self-hosting is an option later.
- **Presence:** who is online, for example with Realtime Database `onDisconnect`.
- Sharing pools between hosts, Cloud Tasks-based timers, App Check, and a "deploy your own copy" guide for other GDG chapters.

---

## 17. Change log

| Date | Change |
| --- | --- |
| 2026-11-26 | First version, agreed with Fatih |
| 2026-11-26 | Integrated Fatih's development rules (§1.6, §9, §18): httpOnly session cookie and same-origin check, files only through an authenticated route, language from a cookie, Docker everywhere, CI through `make`, git and PR rules, repository layer and audit fields, AES-256-GCM for the key cookie, build source cleanup |
| 2026-11-26 | Fatih approved the read-only client listeners. Production deploys: merges first, `make deploy` kept, and a temporary `deploy:main` hold of at most 4 hours (§10.8) |
| 2026-11-30 | Liveness check moved from `/healthz` to `/api/health`, because Cloud Run reserves `/healthz` (§7.9, §10.8.3) |
| 2026-11-30 | Production workflow details (§10.8): `workflow_dispatch` takes `reason` (`manual` or `hold`), scheduled runs deploy a `main` commit whose push run never ran, rollback targets the image tagged `previous` and is allowed during the freeze, and event mode uses the service-level minimum instances (`--min`), which creates no revision |

---

## 18. How the development rules were applied

Fatih's development rules from the reference project are part of this spec. This table shows where each rule lives here, how stack-specific rules were mapped, and where this project deliberately differs. The numbers refer to the sections of the original rules document. Report this mapping to Fatih in Turkish in your first plan, and ask him before changing any deviation.

| Rule in the reference document | Here | How it was applied |
| --- | --- | --- |
| 1 · Code and repository docs in English; replies to Fatih in Turkish; notes in `.claude/notes/`; comments explain the why | §0.2, §9.1 | As written. The participant setup guide is bilingual inside the app; its copy in `docs/` is English |
| 2 · Branches, Conventional Commits, no trailers, squash merge, PR title and description, `gh` | §1.6 | As written, plus a repository setting that allows only squash merges |
| 2 · Test on the test environment before merging when a change needs a real environment | §1.1 | Stricter: every PR that changes the running app, because merging deploys production |
| 3 · Docker everywhere, Makefile, emulators in compose with an offline demo project, dependencies added inside containers, a compose entry or Make target for everything | §9.2–§9.4 | Two languages, so each reference Dockerfile target is split into a frontend and a backend target; a reverse proxy gives one local origin |
| 3 · One image works in every environment; configuration at runtime | §7.4 | The static frontend reads its configuration from `/api/public-config` |
| 4 · CI runs `make test` and builds the production image; CI never deploys | §10.7 | As written. Deployable images are built by Cloud Build (Fatih's decision); the CI build is a check |
| 4 · Production is deployed deliberately with `make deploy` from a clean `main` | §10.8 | **Deviation (Fatih's decision, 26 November):** merges to `main` are the primary path. `make deploy` stays for manual redeploys, and the discouraged `deploy:main` label can put a PR on production for at most 4 hours. Every path uses the candidate flow and respects the freeze |
| 5 · Read the installed framework version's docs; pin exact versions | §9.6 | As written, also for `google-genai` and `firebase-admin` |
| 6 · The server is the only database client; rules deny all client access | §7.1, §7.5.1, §7.6 | **Deviation, approved by Fatih on 26 November:** clients read live game state with read-only Firestore listeners. Every write is server-side, the rules deny all writes, and readable documents hold nothing private |
| 6 · Repository layer with typed mapping, defaults and batched lookups | §7.5.1 | `backend/app/repositories/` with Pydantic models |
| 6 · `import "server-only"` | §7.5.1 | The backend is a separate service. In the frontend, an ESLint rule limits Firestore to read-only hooks in `src/lib/realtime/` |
| 6 · Audit fields with server timestamps; the UI shows the audit trail | §7.5.1, §8.3 | Email addresses appear only in documents clients can't read. The trail is shown in the host dashboard and in moderation |
| 6 · The Server Actions pattern, forms that keep input, server-side schema validation, error keys | §7.5.1, §8.3, §8.4 | FastAPI dependencies and Pydantic models; 422 responses carry keys only |
| 6 · Fail closed | §3.2, §7.4 | Participants may sign in freely, because they join with a room code; host features and misconfigured deployments fail closed |
| 6 · Pure logic in pure modules | §7.5.1 | `app/game/`, `app/domain/` and `src/lib/` |
| 7 · Sign-in through `/api/session` and an httpOnly session cookie; the browser keeps no auth session of its own | §7.6 | As written for the API and files. The Firebase SDK holds an in-memory session, created from the server session, only for the realtime listeners |
| 7 · Same-origin check on cookie-authenticated routes | §7.6 | Every state-changing method; a missing `Origin` is rejected |
| 7 · User HTML sanitised; third-party HTML sandboxed; remote images through a proxy | §7.7, §7.11 | No HTML input exists. Provider photos are hotlinked because their terms require it; server-side fetches accept only provider hosts and refuse private and metadata addresses |
| 7 · Files in a private bucket per environment, through one files repository, served by an authenticated and sandboxed route, with a size limit | §7.7 | As written; 10 MB, images only |
| 7 · Secrets per environment; never printed; Fatih runs the commands | §1.4 | As written, including the app's random keys |
| 7 · Tokens at rest encrypted with AES-256-GCM, with the key in Secret Manager | §6.2 | Participants' keys are never stored server-side; the key cookie is encrypted with AES-256-GCM |
| 7 · Signed webhooks | — | No inbound webhooks in Phase 1. Apply the rule to any webhook added later, for example LiveKit in Phase 2 |
| 8 · Bilingual UI with a switcher; language from a cookie, then `Accept-Language`, Turkish by default; catalogs; parity test; error keys; one time zone; Turkish sorting and case folding | §8.4, §7.2 | As written. Locale prefixes exist only because of the static export, and they never decide the language |
| 9 · Design tokens only, Google for Developers theme, shared components, environment badge | §8.1, §8.2, §8.6 | **Adapted (Fatih's decision):** a real game theme with its own identity, with Material-like components inside theatrical scenes; Google Sans if its licence allows |
| 10 · Vitest tests next to the code, `make test` before every PR, checks in the real app, backwards-compatible data changes | §11, §9.6 | Backend unit tests are colocated in `tests/` packages |
| 11 · Everything scripted and idempotent; explicit project; minimal resources and cleanup (3 images, build sources after 7 days); least privilege; the environment switch; clean commits; splitting the work | §1, §10 | Provisioning is Terraform (Fatih's decision), wrapped by scripts and `make` |
| 12 · README contents, one doc per subsystem, notes for Fatih in `.claude/notes/` | §9.8 | As written |

---

**Last word.** Ship small, prove it on test, keep production boring, and make the reveal moment delightful. When in doubt, ask Fatih: a two-line question costs less than a wrong assumption. Have fun building it, because people are going to have fun playing it.
