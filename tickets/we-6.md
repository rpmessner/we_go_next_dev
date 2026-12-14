---
id: we-6
title: "Phase 2 — Mirror-key schema + snapshot serializer"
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

Add the opaque mirror keys + the snapshot serializer.

**Scope**

* Migrations: `source_encounter_key` on `gold.dim_encounter`, `criterion_key` on `gold.dim_mechanic_criterion` — columns + unique indexes (both DBs) + backfill of existing rows.
* Deterministic key computation: encounter key at gold build (hash over byte-range identity), criterion key at promotion (business identity + `criterion_semantics_hash`).
* Per-builder `@semantics_version` (co-located in each `gold/fact_failure/builders/*`) + `mechanic_type -> semantics_version` resolver.
* `Mirror.encode_encounter_snapshot/1` (gold rows -> payload, operator-local fields stripped).

**Acceptance criteria**

- [ ] Key determinism: same inputs -> same key.
- [ ] Threshold change -> new `criterion_key`.
- [ ] `semantics_version` bump -> new `criterion_key` with threshold unchanged.
- [ ] Guard test: every supported `mechanic_type` resolves to a `semantics_version`.
- [ ] An encounter missing source-identity inputs raises at publish time (no null-keyed rows).

Detail: `docs/PUBLIC_MIRROR_DESIGN.md` -> "Stable keys for idempotent upsert", phase 2.

## Notes
Migrated from Linear WE-6 on 2026-10-18 (hard cutover; Linear is now a frozen archive).
Linear status: Done. Linear priority: Medium.
Linear project: Public Gold Mirror.
Git branch: rpmessner/we-6-phase-2-mirror-key-schema-snapshot-serializer

- 2026-06-28 ryan messner: Starting Phase 2: mirror-key schema + snapshot serializer. First pass will inspect gold dim identity/backfill paths and add focused tests before implementation.
- 2026-06-28 ryan messner: Phase 2 implementation is in the local worktree.
  
  Changed:
  - Added gold mirror-key migration for source_encounter_key on gold.dim_encounter and criterion_key on gold.dim_mechanic_criterion, with backfill and unique indexes.
  - Added WeGoNext.Mirror.Keys for deterministic source encounter keys, criterion keys, and criterion_semantics_hash.
  - Added per-builder semantics_version/0 plus WeGoNext.Gold.FactFailure.Semantics resolver and guard coverage for all supported mechanic types.
  - Gold dim changesets now compute/store mirror keys. Criterion promotion updates criterion_key.
  - Added WeGoNext.Mirror.Snapshot.encode_encounter_snapshot/1, stripping source_file_path/source_head_sha256/start_byte/end_byte and referencing facts by player_guid + criterion_key.
  - Updated direct test fixtures to respect unique public criterion identity.
  
  Verification:
  - MIX_ENV=test mix ecto.migrate -> new migration applied cleanly.
  - mix test test/we_go_next/mirror/keys_test.exs test/we_go_next/mirror/snapshot_test.exs -> 7 tests, 0 failures.
  - mix test test/we_go_next/gold test/we_go_next/mirror -> 49 tests, 0 failures.
  - mix test -> 5 features, 175 tests, 0 failures, 3 skipped.
  - mix compile --warnings-as-errors -> passed.
  - mix credo --only warning -> passed, no issues.
  
  Moved to Done.
