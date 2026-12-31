# Operations

This document covers the local workflows needed to drive real combat logs through the medallion pipeline.

## Running the App

```bash
cd we_go_next
mix setup
mix ecto.setup
mix phx.server
```

Open `http://localhost:4000`.

## Importing Logs

1. Open `/settings`.
2. Save the logs folder for one client. Replace `~` with your full home directory before pasting the path into Settings.

   - Retail: `~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_retail_/Logs`
   - Forever: `~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Logs`

3. Open `/`.
4. Select a combat log and click **Import**.

Retail archives live in `warcraftlogsarchive/` inside the logs folder.
Settings currently stores one `wow_logs_path` string, and the singleton watcher
scans one directory. A second concurrently watched location is not supported.
Whether to add multiple folders or keep manual switching is an operator product
decision; this catalog change does not change Settings or the active watch.

Imports are incremental by `combat_log_files.last_parsed_byte`. Re-importing an unchanged log should add zero encounters.

The importer inserts completed boss encounters, not challenge-mode run markers.
Challenge-mode start/end records and orphan encounter ends are skipped with a
warning containing the file path and byte offset. Other boss pulls still import.
Only completed boss pulls advance the cursor, so trailing skipped records may
be scanned and logged again on later syncs. This preserves an earlier open pull
until its end arrives.

### Check moved logs

After moving logs, save the new Logs folder in Settings. From `we_go_next/`, run
`mix wgn.log_paths`. It reports unresolved row IDs, reasons and original paths,
then a count. It does not start the watcher or change the catalog.

- `missing`: check the folder and its `warcraftlogsarchive/` subfolder.
- `identity_mismatch`: the filename matches but the saved fingerprint does not.
  Without a usable fingerprint, the replacement must match the recorded size.
- `ambiguous`: more than one copy matches. Keep only one matching copy in the search paths.

The picker shows a resolved log once. Re-import uses that file but keeps the
original catalog path. The existing live-to-archive reconciliation below still
updates a missing live log moved into **its own** Logs folder's archive.

### Live/archive fingerprints

`combat_log_files.head_bytes` records the actual fingerprint sample length.
Empty/short heads are provisional and refresh on import/sync as the file grows;
4,096-byte heads stay fixed. Archives match a short head using its exact saved
prefix length, never a guessed length from `file_size`. Legacy nonempty hashes
with unknown lengths still require a full-head match. Missing/empty hashes use
the existing user/filename/size fallback and emit a warning. Reconciliation
repairs empty legacy fingerprints on the next discovery or missing-file sync.

Hash repairs also update existing gold provenance for the old path/hash without
changing pull IDs, document keys, or derivation stamps. Force reimport is still
needed to rebuild stale silver/gold rows. See
[`docs/state-machines/fingerprint`](state-machines/fingerprint/README.md)
for the policy table and model checks.

The Settings page says “Import” and “Current Log” because live append tracking
is tied to the selected current log. WoW appends only to the newest active log.
Older logs and archive logs are useful for review and force-reimport, not live
append tracking.

Log rotation is automatic while the app is open: the file watcher's poll also
scans the logs directory, and when WoW creates a newer `WoWCombatLog-*.txt`
(new session) it is imported, tracking switches to it, and open pages refresh
their log dropdowns via a `{:log_rotated, file, count}` broadcast. Opening `/`
arms this detection even before any log is imported for the session.

### WoW Forever catalog readiness

`WeGoNext.GameData.Raids.Forever` (`forever`) is an empty product grouping in
`current_tier`. Discovered bosses and verified mechanics belong there; no Retail
mechanics are copied or reclassified. Empty sync adds no criteria. Sync without
`--rebuild` does not rebuild facts:

```bash
mix we_go_next.sync_raid_rules forever
mix we_go_next.sync_raid_rules current_tier
```

The addon kit's September 18 snapshot confirms the Retail/Mainline client
(`WOW_PROJECT_MAINLINE`), interface `16001`, build line `1.60.x`, last observed
build `1.60.1.69893`, and Midnight restrictions. It describes the then-beta folder
`_classic_beta_`; the operator confirms the current product folder is `_forever_`.
Catalog metadata uses `product: "wow"`, `channel: "forever"` to identify the
catalog, not to infer a release channel or classify imported logs.

### WoW Forever logs

Use the same import steps as Retail. With Advanced Combat Logging on, the
2026-12-13 Forever log reports build `1.60.1`, log version `22` and project `18`.
It does not identify the release channel. Trash alone won't produce a pull.

The Ragefire Chasm fixture (zone `389`) imports one Taragaman the Hungerer
kill (`2733`, 13.692 s). Group size is five, but only Aughra appears. Expect
2,063 damage done, 412 taken and no player deaths inside the pull. The killing
Earth Shock lands 2 ms after `ENCOUNTER_END`, outside that total. The parser
preserves ten talent triples and `1489` in the spec slot. In Forever, this slot
identifies class, not specialization. Silver records Aughra as Shaman, with no
spec ID. Force reimport previously imported Forever logs
for the corrected class names and colors in Encounter Details. No Forever
mechanics are active.

The [Forever 1.60.1.71619 client table](https://wago.tools/db2/ChrSpecialization/csv?build=1.60.1.71619)
has one row per class. In `WoWCombatLog-122026_213837.txt`, same-pull casts
confirm Mage (`1482`, Arcane Explosion, combatant line 751), Druid (`1484`, Cat
Form and Rejuvenation, line 736), Hunter (`1485`, Auto Shot, line 738), and
Priest (`1487`, Flash Heal and Power Word: Shield, line 737). The local Forever
logs matched all nine class IDs to class-specific casts.

The same Paladin logs `1486` with Seal of Command and Repentance talents
(line 747), and again with Holy Shield and Improved Righteous Fury talents
(line 261350). The class code stays the same across builds. Talent ranks are
preserved but not read: the combatant line declares no role. Role therefore comes
from the same melee-hit fallback as any player with no spec (the two players
who took the most NPC melee damage are tanks, everyone else is Unknown). It
can mislabel, as with solo Aughra. The client table's default DPS role is not
used. Retail spec mapping is unchanged.

### Planned Durable Import Orchestration

Task `#98` defines the target import contract for the Reactor/Oban refactor.
Until tasks `#99` through `#104` land, imports still run through the current
inline path. After the refactor:

```text
/ or /settings import action
  -> Oban :log_sync job
  -> completed encounter boundary scan
  -> public.encounters rows
  -> Oban :medallion_build jobs
  -> Reactor per-encounter build
  -> silver rows and gold facts
  -> PubSub completion events for LiveView refresh
```

Operators should think of log import as durable queued work, not as a
LiveView-owned task. Refreshing or closing the browser should not cancel an
import or medallion build.

Expected queues:

- `:log_sync` for initial imports, manual current-log syncs, watcher-triggered
  syncs, and force reimports.
- `:medallion_build` for bounded per-encounter parse/project/rebuild work.
- `:gold_rebuild` for rules-triggered and operator-triggered gold-only
  rebuilds.

Normal syncs enqueue medallion builds only for newly inserted encounter
boundaries. Existing encounters are not silently rebuilt.

## Force Reimport

Use **Reimport** / **Confirm Reimport** on `/` for a fully imported log.

This deletes the log's transitional `public.encounters` rows and sets a replay cursor (`combat_log_files.reparse_from_byte`) to zero. The next import reparses the whole file and reruns silver/gold for every encounter boundary still in it. `last_parsed_byte` never moves backwards. An interrupted replay resumes on the next sync.

Force reimport is a replay, not a replacement (operator decision, 2026-10-31). Warehouse rows and documents for pulls that are no longer in the source file stay. Gold encounter identity can be shared between copies of the same log (live and archive), so nothing is deleted on the assumption that a missing pull is gone. Logs rarely shrink; if one does, its old pulls remain visible.

Use force reimport when:

- parser boundary behavior changed,
- silver projection logic changed,
- previously imported encounters need to be regenerated from raw log bytes.

Do not force reimport just because rules changed.

### Death projection freshness

`gold.dim_encounter.silver_death_derivation_version` records the silver death
projection version, including pulls with no deaths. `NULL` means unstamped/old;
version 2 excludes `UNIT_DIED` events whose `unconsciousOnDeath` flag is 1
(Feign Death). Version 3 selects the newest positive-overkill hit not dealt
by the dying player, then the newest non-self hit, then the newest hit
(overkill repeats on 12.x hits while a player is still alive). Wipe-cause version 2 uses the same
selected hit for its spell/source names. Both stamps must be current after
reimport; gold-only rebuild cannot fix an old silver killing blow.
Analysis `session_context` reports `stale_death_pull_ids` and a
log-wide count. Encounter documents copy the stored silver stamp and show a
stale banner when it is missing or outdated. Gold-only and document-only
rebuilds cannot repair silver or advance its stamp.

After applying migrations, force reimport the affected log from `/logs`, or run
this for log 30 from the Phoenix app directory:

```bash
mix run -e 'log = WeGoNext.Repo.get!(WeGoNext.CombatLogFile, 30); IO.inspect(WeGoNext.Importer.import_log(log.file_path, log.user_id, force_reimport: true))'
```

This reprojects silver and rebuilds gold/documents through the normal import
path. It prunes obsolete death rows, not just upserts real deaths. Regenerate
local documents after verifying the corrected counts.

## Current-Tier Mechanics Bootstrap

The preferred current-tier path is to sync code-defined raid mechanics and
rebuild failure facts. Treat the checked-in raid modules as the durable mechanic
source. Sync writes directly to `gold.dim_mechanic_criterion`; ruleset and
promotion tables no longer exist. Removed definitions become inactive without
deleting their keys or attached facts. Optional `valid_from` (inclusive) and
`valid_until` (exclusive) UTC instants scope a definition by pull start time.

Sync the current Midnight catalog (Season 1 raids, The Venomous Abyss, and
Nymrissa Wavecaller in Midnight Lairs). New failure criteria are limited to
avoidable damage checked against real logs; other new bosses remain catalog
observations:

```bash
mix we_go_next.sync_raid_rules
```

Sync and rebuild in one command:

```bash
mix we_go_next.sync_raid_rules current_tier --rebuild
```

The curated source lives in `we_go_next/lib/we_go_next/game_data/raids/`.
DBM/WowAnalyzer/journal data and AI-assisted research can help update those
files, but the checked-in raid modules are the durable source of curated rules.

For compatibility, `mix we_go_next.seed_rules` with no path also uses the
current-tier catalog:

```bash
mix we_go_next.seed_rules
```

JSON seed paths and activate/promote/failure-ready/version/name flags are retired.
Sync alone makes mechanics failure-ready. `--rebuild` refreshes existing pulls;
if rebuild fails, sync stays committed and the command reports its failed stage.

## Rebuild Failures

Use failure rebuild when mechanic definitions or gold computation changed but silver rows are still valid:

```bash
mix wgn.rebuild_gold
```

Rebuild for one encounter:

```bash
mix wgn.rebuild_gold --encounter-id 123
```

All rebuilds use the live catalog. An empty catalog produces zero failures, not
a skipped rebuild; readiness explains that mechanics need syncing.

The task uses `WeGoNext.Gold.RebuildEncounter`, the same boundary used by the importer.

### Planned Durable Rebuild Orchestration

After the Reactor/Oban refactor, explicit rebuilds should use `:gold_rebuild`
jobs instead of a direct long-running loop in a UI process. The gold rebuild job
key is:

```text
{"gold_rebuild", dim_encounter_id}
```

This prevents duplicate concurrent rebuilds for the same encounter. All
backfills use the current catalog and its optional per-mechanic validity dates.

The smallest-rebuild rule remains unchanged:

- catalog changed: sync, then enqueue gold rebuild jobs,
- gold fact logic changed: enqueue gold rebuild jobs,
- silver projection changed: force reimport affected logs,
- parser or boundary logic changed: force reimport and purge only when identity
  or offset assumptions changed.

Gold-only rebuilds should not reparse combat logs. They read existing silver
rows and call `WeGoNext.Gold.RebuildEncounter`.

## Durable Job State

The Oban refactor should expose progress and failures through PubSub plus the
database, not process-local task state.

Expected progress events:

- `:log_sync_started`
- `:log_sync_progress`
- `:encounter_build_enqueued`
- `:encounter_build_finished`
- `:medallion_job_failed`

If an import appears stuck after the refactor, inspect Oban jobs first. Retry
state belongs to Oban. LiveView screens should refresh from database rows and
recent PubSub events rather than owning the running process.

Retry expectations:

- missing live files reconcile against Warcraft Logs archive paths before
  failing,
- unchanged or incomplete current logs should no-op cleanly,
- per-encounter medallion builds can safely rerun because silver upserts and
  gold encounter rebuilds are idempotent,
- an empty catalog completes with zero failures; readiness asks for a sync.

## Import DBM Source Annotations

DBM import reads installed Midnight DBM Lua modules as source evidence. It statically extracts module metadata, special warning declarations, alert tokens, source file/line provenance, and tentative mechanic hints. It does not execute Lua, sync active mechanics, or rebuild gold facts.

Default local import:

```bash
mix wgn.import_dbm --build-key local
```

Explicit source root:

```bash
mix wgn.import_dbm \
  --root "/mnt/e/World of Warcraft/_retail_/Interface/AddOns/DBM-Raids-Midnight" \
  --build-key local
```

Imported rows are stored in `source_data.dbm_mechanic_candidate`. Treat them as
source annotations and scaffolding input for code-defined raid mechanics, not as
runtime rules.

## Import Reference Metadata

Source-data reference metadata resolves spell names, encounter names, build
scope, and encounter-to-spell evidence. It does not activate rules or rebuild
facts.

Import the local spell-name export:

```bash
mix wgn.import_reference_metadata --build-key 11.2.5
```

Import explicit exported metadata:

```bash
mix wgn.import_reference_metadata \
  --file /path/to/reference_bundle.json \
  --build-key 11.2.5 \
  --channel ptr
```

Supported JSON inputs are intentionally narrow:

- spell-id/name maps such as `tools/spell_names.json`,
- bundles with `spells`, `encounters`, and optional `encounter_spells` arrays.

Use source metadata imports to help update code-defined raid mechanic catalogs.
Use failure rebuilds after code-defined mechanics have been synced.

## Import WowAnalyzer Timeline Source Annotations

WowAnalyzer timeline import reads the local AGPL-licensed WowAnalyzer checkout as source evidence. It extracts encounter timeline spell IDs and comments from static TypeScript boss files, records repository revision/license provenance, and infers tentative mechanic hints for curated raid modules. It does not copy runtime code into the medallion fact path, sync active mechanics, or rebuild gold facts.

Default local import:

```bash
mix wgn.import_wowanalyzer --build-key local
```

Explicit source root:

```bash
mix wgn.import_wowanalyzer \
  --root /home/rpmessner/dev/games/wow-addons/WoWAnalyzer/src/game/raids/vs_dr_mqd \
  --repo-root /home/rpmessner/dev/games/wow-addons/WoWAnalyzer \
  --build-key local
```

Imported rows are stored in `source_data.wowanalyzer_timeline_candidate` with source file/line, comments, `repository_revision`, and `repository_license` (`AGPL-3.0-or-later` for the local checkout). Treat these rows as source annotations and scaffolding input for code-defined raid mechanics.

## Import Warcraft Logs API Evidence

Warcraft Logs API import stores flat JSON bronze artifacts and catalogs them in source-data. It does not import local combat logs, sync active mechanics, or rebuild gold facts.

Configure credentials in the web UI:

1. Open Settings.
2. Save a Warcraft Logs client name and API key.
3. The API key is encrypted before it is stored and is never rendered back to the page.

Associate a WCL report with an imported local log:

1. Open the home page.
2. Find the imported log row.
3. Paste a WCL report URL into the row's Warcraft Logs URL field.
4. Save the link.

The URL parser stores the report code and, when present, the fight id from URLs like:

```text
https://www.warcraftlogs.com/reports/abc123#fight=17&type=damage-done
```

Fetch WCL damage-done table data for a report/fight and save it as a bronze artifact:

```bash
WARCRAFT_LOGS_ACCESS_TOKEN=... mix wgn.import_warcraft_logs \
  --report-code abc123 \
  --fight-id 17 \
  --preset damage-done \
  --build-key local
```

Fetch and immediately compare the WCL damage-done table against a parsed gold encounter:

```bash
WARCRAFT_LOGS_ACCESS_TOKEN=... mix wgn.import_warcraft_logs \
  --report-code abc123 \
  --fight-id 17 \
  --preset damage-done \
  --compare-encounter-dim-id 163 \
  --build-key local
```

Import an already saved response payload:

```bash
mix wgn.import_warcraft_logs \
  --file /path/to/response.json \
  --report-code abc123 \
  --fight-id 17 \
  --query-name Events
```

Optional request provenance:

```bash
mix wgn.import_warcraft_logs \
  --file /path/to/response.json \
  --report-code abc123 \
  --fight-id 17 \
  --query-name Events \
  --query-file /path/to/query.graphql \
  --request-params-file /path/to/request_params.json \
  --build-key local
```

Imported artifacts are stored under `var/bronze/warcraft_logs/reports/<report-code>/fights/<fight-id>/` by default. Pass `--bronze-root /path/to/root` to use a different local artifact root.

Imported rows are cataloged in `source_data.warcraft_logs_api_fetch` and versioned through `source_data.source_import` by response hash. Treat them as comparison evidence for local silver/gold projections, not as rule or fact input.

Programmatic damage-done comparison:

```elixir
fetch = WeGoNext.SourceData.list_warcraft_logs_api_fetches(report_code: "abc123", fight_id: 17) |> hd()
WeGoNext.SourceData.compare_warcraft_logs_damage_done(163, fetch)
```

## Inspect Source Annotations

Use the source-data context to inspect parsed source rows while updating raid
mechanic code:

```elixir
WeGoNext.SourceData.list_dbm_candidates(encounter_id: 3306)
WeGoNext.SourceData.list_wowanalyzer_timeline_candidates(encounter_id: 3306)
WeGoNext.SourceData.list_warcraft_logs_api_fetches(report_code: "abc123", fight_id: 17)
```

Supported filters include `:encounter_id`, `:spell_id`, and
`:inferred_mechanic_type`. WowAnalyzer timeline rows also support
`:timeline_type` and `:event_type`.

Rows include source file/line provenance, labels/role filters where available,
comments, and inferred mechanic hints. They are scaffolding input for
code-defined raid catalogs, not active rules.

## Local encounter documents

The medallion build writes `encounters/<source_encounter_key>.json` and
`index.json` through `WeGoNext.Documents.Store.FileSystem`. The frontend reads
these files locally. A database restore does not restore `we_go_next/documents/`.
If another checkout already has the matching files, set `DOCUMENTS_ROOT` to
that directory before starting Phoenix. If the files are missing, run
`mix wgn.rebuild_documents` from `we_go_next/` to regenerate all pulls.

To regenerate one pull:

```bash
mix wgn.rebuild_documents --encounter-id <encounter_dim_id>
```

The public mirror and upload feature were removed in we-g18.2. There are no
publishing controls or report-slug routes. Publishing may return as a static
HTML/JS artifact on a free or cheap host.

After reviewing and backing up the local database, apply the removal migration
with `mix ecto.migrate`. It deletes upload/report tables, the per-log publishing
flag, and stored remote-document credentials. Stable gold keys and local
encounter documents are retained. The migration cannot recover deleted data.

## Diagnosing Empty Failures

The `/failures` page has a Data Readiness panel that checks the common empty-state causes:

- current-tier mechanics have not been synced,
- synced mechanics have not been made fact-ready,
- no gold encounters in the selected date range,
- no supported silver observations matching synced mechanics,
- no gold facts for the selected range,
- fact rows that no longer match the current synced mechanics,
- fact rows that were built before the current failure logic.

`gold.fact_failure.derivation_version` is stamped during rebuilds. If fact
failure semantics change, bump `WeGoNext.Gold.FactFailure.Derivation` and
rebuild gold facts; existing rows with an older or missing derivation version
will be reported as stale.

Interrupt diagnostics use known interruptible cast windows from code-defined
encounter data. Previously imported logs may need force reimport after silver
projection changes.

Useful SQL for deeper inspection:

```sql
SELECT count(*) FROM gold.dim_mechanic_criterion WHERE active;
SELECT criterion_key, spell_id, active, valid_from, valid_until
FROM gold.dim_mechanic_criterion ORDER BY spell_id;
SELECT count(*) FROM gold.dim_mechanic_criterion;
SELECT count(*) FROM silver.damage_taken;
SELECT count(*) FROM silver.interrupt_opportunity;
SELECT count(*) FROM gold.fact_failure;
```

## Rebuild Policy

Treat medallion layers as derived data:

- Bronze combat logs are the source of truth.
- Silver can be regenerated from bronze.
- Gold can be regenerated from silver and code-defined mechanics.

When a computation intentionally changes, prefer explicit rebuilds over trying to preserve old idempotency assumptions:

| Change | Action |
| --- | --- |
| Mechanic definitions only | Sync mechanics, rebuild gold |
| Gold fact SQL/semantics | Rebuild gold |
| Silver projection | Force reimport affected logs |
| Parser/boundary logic | Force reimport affected logs |
| Log identity/provenance bug | Purge/reconcile only with a clear reason |

This matches real medallion warehouse practice: immutable source inputs, versioned or replaceable derived partitions, and explicit backfills when transform behavior changes.

## Browser test environment

On this WSL host, Wallaby selecting `/snap/bin/chromium` creates sessions that
immediately fail with `invalid session id`. The installed
`/usr/bin/chromium-browser` wrapper works. Remove `/snap/bin` from the test
command's `PATH` so Wallaby discovers that wrapper; do not change app code to
work around the browser launch failure. Set `MIX_TEST_PARTITION` and `TEST_PORT`
per worktree, and create/migrate only that partition's test database.
