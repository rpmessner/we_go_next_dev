---
id: we-9
title: "Phase 5 — Parser upload + outbox"
type: task
status: closed
priority: 2
parent: we-i0
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-06-28
closed: 2026-06-28
close_reason: null
---

Auto-publish snapshots from the parser, reliably.

**Scope**

* Add `Req`. `Mirror.Upload.publish/1` POSTs to `<public>/api/ingest` with bearer token.
* `mirror_uploads` outbox: keyed/coalesced by `source_encounter_key`, states `pending|published|stale|error`, `last_error`, `published_at`; bounded concurrency + rate limit; optional `batch_id` for observability only.
* Publish intent emitted from `Gold.RebuildEncounter.rebuild/2` after a successful gold rebuild (NOT from `FactFailure.Rebuilder`). Publish failure must never break a rebuild.
* Token stored via `Accounts.SecretBox` in a new encrypted `users` column (mirror the `warcraft_logs_api_key_encrypted` pattern); public base URL as a plaintext setting.

**Acceptance criteria**

- [ ] Rebuild -> outbox row -> successful POST -> `published`; a failed POST -> `error` + retry.
- [ ] Re-rebuild marks the row `stale` -> re-publish.
- [ ] Mass rebuild does not storm the endpoint (coalesce + rate limit verified).
- [ ] Token never logged or rendered back.

Detail: `docs/PUBLIC_MIRROR_DESIGN.md` -> "Upload mechanism (parser side)", phase 5.

## Notes
Migrated from Linear WE-9 on 2026-10-18 (hard cutover; Linear is now a frozen archive).
Linear status: Done. Linear priority: Medium.
Linear project: Public Gold Mirror.
Git branch: rpmessner/we-9-phase-5-parser-upload-outbox

- 2026-06-28 ryan messner: Starting Phase 5: parser upload + outbox. Scope: Req upload client, mirror_uploads outbox keyed by source_encounter_key, publish intent after successful gold rebuild, retry/error states, and token/base-url settings.
- 2026-06-28 ryan messner: Phase 5 implementation is in the local worktree.
  
  Changed:
  - Added Req dependency for parser-side upload.
  - Added mirror_uploads outbox with unique source_encounter_key coalescing, states pending/published/stale/error, attempt metadata, and batch processing.
  - Added WeGoNext.Mirror.Upload to POST snapshots to <public>/api/ingest with bearer auth.
  - Added encrypted mirror upload settings on users via Accounts.SecretBox: public base URL + ingest token.
  - Gold.RebuildEncounter.rebuild/2 now enqueues mirror upload intent after successful fact rebuild when the encounter has a source_encounter_key.
  - Added tests for encrypted token storage, rebuild enqueue intent, outbox coalescing, successful publish, error recording, and no-network upload request shape through injected post_fun.
  
  Verification:
  - mix deps.get -> Req resolved/fetched.
  - MIX_ENV=test mix ecto.migrate -> new migrations applied cleanly.
  - mix ecto.migrate -> dev migrations applied cleanly.
  - mix test test/we_go_next/accounts_test.exs test/we_go_next/mirror/outbox_test.exs test/we_go_next/gold/rebuild_encounter_test.exs -> 11 tests, 0 failures.
  - mix test test/we_go_next/mirror test/we_go_next/gold test/we_go_next/accounts_test.exs -> 66 tests, 0 failures.
  - mix test -> 5 features, 193 tests, 0 failures, 3 skipped.
  - mix compile --warnings-as-errors -> passed.
  - mix credo --only warning -> passed, no issues.
  
  Moved to Done.
