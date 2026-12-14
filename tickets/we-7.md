---
id: we-7
title: "Phase 3 — Gold-only public read models"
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

Build the read models the public app needs — gold-only, no silver, no `Accounts`.

**Scope**

* NEW per-encounter failure-breakdown read model (which players failed which criteria this pull; counts + total damage). NOT `Gold.EncounterDetail` (it reads 8 silver tables).
* Gold-backed encounter list from `dim_encounter`.
* Confirm the failures-summary read path (`FailureSummary.list_grouped_failures/1` + `group_by_player/1`) is `Accounts`-free, or wrap it thinly.

**Acceptance criteria**

- [ ] `DataCase` tests assert the new read models query only `gold.*` (no `silver.*`, `rules.*`, `public.*`, or `Accounts`).
- [ ] Per-encounter breakdown returns correct counts/damage against seeded gold rows.

Detail: `docs/PUBLIC_MIRROR_DESIGN.md` -> "What gets mirrored", phase 3.

## Notes
Migrated from Linear WE-7 on 2026-10-18 (hard cutover; Linear is now a frozen archive).
Linear status: Done. Linear priority: Medium.
Linear project: Public Gold Mirror.
Git branch: rpmessner/we-7-phase-3-gold-only-public-read-models

- 2026-06-28 ryan messner: Starting Phase 3: gold-only public read models. Scope: encounter list, per-encounter failure breakdown, and tests guarding the read models against silver/rules/public/Accounts dependencies.
- 2026-06-28 ryan messner: Phase 3 implementation is in the local worktree.
  
  Changed:
  - Added WeGoNext.Gold.PublicReadModels as the dedicated public gold-only read model boundary.
  - Added list_encounters/1 for source_encounter_key-backed encounter navigation with aggregate failure totals.
  - Added encounter_failures/1 for per-encounter player/criterion breakdowns using player_guid + criterion_key identity.
  - Added tests for aggregate correctness, per-encounter breakdown correctness, not_found behavior, query-table guard against silver/rules/public/account tables, and static Accounts-free source check.
  
  Verification:
  - mix test test/we_go_next/gold/public_read_models_test.exs -> 5 tests, 0 failures.
  - mix test test/we_go_next/gold test/we_go_next/mirror -> 54 tests, 0 failures.
  - mix test -> 5 features, 180 tests, 0 failures, 3 skipped.
  - mix compile --warnings-as-errors -> passed.
  - mix credo --only warning -> passed, no issues.
  
  Moved to Done.
