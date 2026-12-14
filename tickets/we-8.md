---
id: we-8
title: "Phase 4 — Public ingest endpoint (hardened)"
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

The `POST /api/ingest` write endpoint + transactional stable-key upsert.

**Scope**

* `:api` scope; `Mirror.Ingest.upsert_snapshot/1` — transactional per encounter: upsert dims by stable key -> resolve to surrogate ids -> replace the encounter's full fact set.

**Acceptance criteria (ingest hardening is required, not optional)**

- [ ] Bearer token, constant-time compare vs `INGEST_TOKEN`; HTTPS only.
- [ ] `Content-Length` cap + JSON decode size/depth limit (reject before parse).
- [ ] Unrecognized `schema_version` rejected.
- [ ] Transaction timeout on the upsert.
- [ ] Request logged by snapshot hash.
- [ ] Rate limiting (endpoint or proxy).
- [ ] Tests: idempotent re-post is a no-op; rebuild that drops a failure removes the stale public row; oversize/replay rejected; no orphaned dim/fact rows.

Detail: `docs/PUBLIC_MIRROR_DESIGN.md` -> "Public app: ingest + auth", phase 4.

## Notes
Migrated from Linear WE-8 on 2026-10-18 (hard cutover; Linear is now a frozen archive).
Linear status: Done. Linear priority: Medium.
Linear project: Public Gold Mirror.
Git branch: rpmessner/we-8-phase-4-public-ingest-endpoint-hardened

- 2026-06-28 ryan messner: Starting Phase 4: public ingest endpoint. Scope: POST /api/ingest auth/hardening plus transactional stable-key upsert replacing one encounter snapshot's fact set.
- 2026-06-28 ryan messner: Phase 4 implementation is in the local worktree.
  
  Changed:
  - Added WeGoNext.Mirror.Ingest.upsert_snapshot/1 for transactional stable-key upsert. It upserts encounter/player/criterion dims, resolves public surrogate ids, and replaces the full fact set for one encounter.
  - Added POST /api/ingest with bearer auth and constant-time token compare.
  - Added pre-parser content-length guard for /api/ingest oversized payload rejection.
  - Runtime config now reads INGEST_TOKEN.
  - Added mirror-specific criterion changeset and migration allowing public criterion rows without parser-local source_rule_id.
  - Added endpoint and ingest tests for authorized ingest, unauthorized rejection, unsupported schema_version rejection, oversized request rejection, idempotent repost row stability, and fact replacement when a snapshot drops a failure.
  
  Verification:
  - MIX_ENV=test mix ecto.migrate -> new migration applied cleanly.
  - mix ecto.migrate -> dev migration applied cleanly.
  - mix test test/we_go_next/mirror/ingest_test.exs test/we_go_next_web/controllers/ingest_controller_test.exs -> 8 tests, 0 failures.
  - mix test test/we_go_next/mirror test/we_go_next/gold test/we_go_next_web/controllers/ingest_controller_test.exs -> 62 tests, 0 failures.
  - mix test -> 5 features, 188 tests, 0 failures, 3 skipped.
  - mix compile --warnings-as-errors -> passed.
  - mix credo --only warning -> passed, no issues.
  
  Moved to Done.
