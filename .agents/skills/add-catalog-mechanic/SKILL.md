---
name: add-catalog-mechanic
description: Use when the operator explicitly approves a discovered mechanic in an Analysis chat, including WoW Forever findings.
---

# Add a catalog mechanic

Turn one approved finding into authored code, not a data-stored rule. Approval
happens in chat over the Analysis MCP Tools. An observation is not a failure.

## 1. Pin the approval and evidence

Record the operator's approved boss, spell/variant, classification and intended
behavior, plus session/log and gold pull ids. Fetch the discovery evidence with
`discovery(pulls: [...])` and follow cursors with unchanged arguments. Read
`docs/ai-analysis/tracer-contracts.md` (Discovery), then the selected catalog's
comments. Check freshness through `session_context`; stale silver needs reimport,
not a gold-only rebuild. End with cited, current evidence and an explicit approval
for this classification; otherwise stop and ask.

Use these evidence gates before editing:

| Evidence | Decision |
|---|---|
| Sparse hits AND supported avoid/dodge intent for this damage variant | `:avoidable`, `:damage_taken`; document both signals. |
| Raid-wide pressure, shared soak damage, assigned tank damage | Never generic avoidable; retain the supported intent or `:unknown`. |
| Sparse assigned targets, ST/AOE suffix, large damage or killing blows alone | `:unknown` observation pending intent evidence. |
| Cast/marker/impact linkage and supported aim/collateral policy | `:targeted_cone`, `:cast`, using the existing cone rule shape. |
| Supported soak / spread / tank / healer intent | `:soak` / `:spread` / `:tank_mechanic` / `:healer_mechanic` observation. |
| Doubtful intent or unsupported attribution | `:unknown` observation; explain what would resolve it. |

Count scope totals once per candidate; discovery repeats them for each pull.
Compare per-pull players with roster and same-source hit clusters, not only
scope-wide distinct players. Clusters are not casts. Null cast/suffix evidence
stays unknown. Taking a soak or an assigned target hit is not proof of failure.
Forever may have no BigWigs data: cited log evidence must stand alone. Require
observable intent evidence, not a boss-mod prerequisite or invented corroboration.

If the approved label conflicts with the evidence, return the conflict and ask;
approval does not repair missing evidence. New thresholds, fact semantics,
schema changes or attribution policies require a separate product decision.

## 2. Locate the code owner and write the entry

Work from the repo root; the Mix app is `we_go_next/`. Inspect the working diff
before editing. Confirm product/channel from the log/operator, not a familiar
boss name. For WoW Forever use
`we_go_next/lib/we_go_next/game_data/raids/forever.ex`
(`WeGoNext.GameData.Raids.Forever`); otherwise resolve the observed game encounter
id through `WeGoNext.GameData.Raids.by_boss_encounter_id/1` and use that raid's
module. Unknown ownership/identity is a stop, not permission to borrow Retail IDs.

Follow the owning module's `CatalogHelpers.mechanic/4` shape. Set observed boss
and spell ids, name, evidence family, classification and truthful
`source_annotations` (log-only evidence uses `[:combat_log]`). Add a code comment
beside the entry with log/fixture identity, cited pulls and dates, sparse-hit
measurements, intent evidence, and why competing classifications were rejected.
Keep persistent rationale in `notes` too. Use the damage variant's id, not a
same-name cast/marker id; cone rules instead identify the cast and linked ids.

Forever starts empty. Add only the confirmed boss metadata to `bosses/0`, the
entry to `mechanics/0`, and wire `rule_criteria/0` to
`CatalogHelpers.rule_criteria(mechanics())` when adding its first supported rule.
Leave unobserved metadata unknown; keep its existing product/channel metadata.
Confirm `CurrentTier` includes the module and the approved entry is returned by
its catalog APIs before proceeding.

Only `:avoidable` + `:damage_taken`, and configured `:targeted_cone` + `:cast`,
currently seed failure criteria (`Mechanic.rule_seed_eligible?/1`). Unknown,
soak, spread, tank and healer observations do not promise new failure facts.
Reuse existing thresholds; a different hit tolerance or cone responsibility
policy needs explicit approval. End with one evidenced entry and a test of the
intended supported rule or observation-only behavior, not a broader catalog sweep.

## 3. Sync and rebuild in the authorized environment

Confirm the database target before any write. In an isolated dry run, export
`MIX_ENV=test`, the assigned `MIX_TEST_PARTITION` and `TEST_PORT`, and verify
`WeGoNext.Repo.config()[:database]` names that partition. Never point a dry run at
the shared dev database. For a real approved change, obtain authorization for the
operator's database if it is outside the session's write scope.

From `we_go_next/`, run:

```bash
mix we_go_next.sync_raid_rules --rebuild
```

This syncs the whole current catalog and rebuilds imported pulls, not just the
cited spell. Capture sync/rebuild counts and any failed stage. Earlier committed
stages may survive a failure: fix the cause and retry the same command, rather
than claiming rollback or success. End only with a successful command and the
correct environment recorded.

## 4. Verify through the failures Tool

Use the same log-scoped Analysis session, or start one for the verified target
database. Call `failures(pulls: [...], mechanic: "<spell id>")` for the cited gold
pulls; for a cone use its criterion cast id. Drain cursors with identical filters.
Compare per-player/pull failure counts and damage against the cited observations
and rule, including a negative control (unhit player/pull or excluded variant).
Evidence must name `gold.fact_failure`. Use `session_context` to distinguish stale
or missing data from genuinely empty output. Empty results alone prove neither
freshness nor success; a successful sync alone proves no failure attribution.

For observation-only entries, confirm no supported criterion/failure was added
and report that limit explicitly. Do not recast observations as avoidable just to
produce facts. Run the repo test/format/Credo/compile gates and report modified
files, approval, citations, before/after facts and remaining uncertainty. Commit
only when asked.

For a temporary dry run, remove only the test entry, sync/rebuild again in the
same isolated database, and verify its facts disappear. Preserve pre-existing
catalog entries and the operator's changes. Completion requires both positive
facts and cleanup evidence; a synthetic intent assumption must be labeled as a
pipeline test, never presented as a real discovered mechanic.
