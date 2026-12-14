# WoW Diagnostic Tool

> **Canonical agent context for this repo.** The tool-specific files at the repo root
> (`CLAUDE.md`, `GEMINI.md`, `.cursorrules`) and `we_go_next/CLAUDE.md` are symlinks to
> this file — **edit `AGENTS.md`, never the symlinks.**

## Purpose

A diagnostic tool for raid progression and Mythic+ dungeons. Diagnoses mechanic failures, coaches players privately, and improves group performance. Built for Hand of Algalon on Wyrmrest Accord.

**Primary Focus:** Make the medallion warehouse correct and operable over real combat logs so rules, rebuilds, diagnostics, encounter review, and stale-data states are visible from the UI.
**Secondary Focus:** Expand fact/dimension/criterion coverage once the warehouse semantics and operator workflow are solid.

## Long-Term Vision

**Between-Pull Diagnostic Dashboard**: A web application that runs alongside WoW and provides:

1. **Instant between-pull analysis** - What went wrong, who needs coaching, are we improving
2. **Strategy diagrams** - Annotated minimap images for Discord coordination
3. **Private coaching reports** - Per-player feedback for Discord DMs

**Note on "Live" Updates:** WoW buffers combat log writes during active combat (can delay minutes). True real-time during pulls would require an in-game addon. Our tool focuses on **instant analysis when encounters end** - the log flushes on `ENCOUNTER_END` and we process immediately. This is when feedback is actionable anyway (during runback/rebuff).

### Current Product Target

The old Midnight launch deadline has passed. The project is no longer organized around a date-driven MVP. The current target is a working local analysis loop over real data:

1. Import live and archived combat logs.
2. Keep current-tier raid mechanics defined as code and synced into the warehouse.
3. Rebuild failure facts explicitly when mechanic definitions or fact semantics change.
4. Keep ruleset/promotion internals hidden behind sync/rebuild commands.
5. Keep silver observations unopinionated unless they truly represent authored intent.
6. Explain empty and stale medallion states without requiring SQL.
7. Build encounter detail views from silver/gold read models.
8. Expand fact/dim/criterion coverage when the supporting data grain is defensible.
9. Keep frontend-visible encounter analysis in versioned local encounter documents.

### Mythic+ Support

The same combat log powers both raid and M+ analysis. Core features work identically:

- **Deaths** - Same tracking, M+ adds time penalty context (post-MVP)
- **Interrupts** - Critical for both; M+ kick rotations are life or death
- **Avoidable damage** - Same detection, M+ aggregates per-dungeon (post-MVP)

**MVP:** M+ analysis works out of the box (same analyzers as raid)
**Post-MVP:** M+-specific features (death timer cost, affix tracking, dungeon summaries)

### Current Phase: Medallion Frontend and Fact/Dimension Buildout

The original analyzer/UI MVP has been pruned from active routing. The current architecture work is moving new analytics onto a medallion-style backend:

- ✅ Working Elixir parser that reads WoW combat logs
- ✅ Parses encounter boundaries and combat events
- ✅ Death analyzer with killing blow and damage recap
- ✅ Damage taken analyzer with tank/non-tank separation
- ✅ Interrupt analyzer with missed kick detection
- ✅ Debuff analyzer with player/spell aggregation
- ✅ Failure analyzer with criteria-based mechanic tracking
- ✅ Pull Summary report with wipe cause, recommendations
- ✅ Phoenix LiveView dashboard with Summary tab
- ✅ File watcher for log monitoring
- ✅ Criteria system for marking trackable mechanics
- ✅ Bronze provenance and live/archive log reconciliation
- ✅ Silver projection tables keyed by `gold.dim_encounter.id`
- ✅ Gold `fact_failure` proof-of-concept derived from silver/gold tables
- ✅ Rules schema foundation for authored mechanic criteria
- ✅ Local encounter documents generated from silver/gold read models

The public mirror was shut down because of hosting cost and removed in we-g18.2.
Publishing may return as a static HTML/JS artifact on a free or cheap host.
Keep local document generation and `WeGoNext.Mirror.Keys`: gold dimensions use
its stable `criterion_key` and `source_encounter_key` functions. There is no
upload worker, public run mode, report-slug viewer, or remote document store.

**Current board focus:** make real current-tier failures appear from code-defined raid mechanics over real combat logs. Source-data imports from DBM, WowAnalyzer, and journal/reference metadata are scaffolding for authoring those code files, not a separate candidate/review/promotion product path.

### Key Differentiator

This is NOT just a damage meter. It's a **coaching tool** that:

- Identifies mechanic failures (who stood in fire, missed soaks, failed interrupts)
- Generates private feedback for individual players
- Builds boss profiles iteratively during progression
- Helps raid leaders diagnose wipes without public callouts

## Three Output Modes

### 1. Between Pulls (Primary - Analysis Report)

- What killed us / why we wiped
- Per-player mechanic failures with timestamps
- Comparison to previous attempts
- Actionable items for next pull
- Ready within seconds of encounter ending

### 2. In-Game Distribution (Optional - Post-MVP)

- we_go_next writes analysis to WoW SavedVariables
- Raid lead `/reload` → WeGoNext addon reads results
- Addon broadcasts to all raid members via addon comm
- Each player sees personalized performance breakdown
- No verbal callouts needed (MRT-style sharing)
- **Note:** MCP server used only for addon development, not during raids

### 3. Strategy Communication (Discord)

- Annotated minimap diagrams
- Position markers, movement arrows, assignments
- Can overlay actual death locations from combat data
- Exportable PNG images for Discord

## Iterative Boss Mechanics Building

Since you can't predict what mechanics cause problems during progression:

1. **Discovery Mode** - Surface "interesting events" (deaths, big damage, debuffs)
2. **Pattern Recognition** - Notice "people keep dying to X ability"
3. **Define in Code** - Add or refine the mechanic in the current-tier raid catalog
4. **Dashboard Updates** - Sync/rebuild so matching future and historical observations emit failures
5. **Save Profile** - Export boss config for future raid nights

## Data Sources

### Primary: WoW Combat Log (Used by Parser)

- **Retail:** `~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_retail_/Logs`
- **Forever:** `~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Logs`

Live files match `WoWCombatLog-*.txt`. Look under `warcraftlogsarchive/` for `Archive-WoWCombatLog-*.txt`.

This is the **only** data source the parser uses. These are raw combat log files written by the WoW game client in real-time during gameplay. Format:

```
11/22/2025 11:20:43.174-5  COMBAT_LOG_VERSION,22,ADVANCED_LOG_ENABLED,1,...
11/22/2025 11:39:35.297-5  ENCOUNTER_START,2887,"Plexus Sentinel",15,20,2652
11/22/2025 11:40:38.319-5  UNIT_DIED,0000000000000000,nil,...,Player-3676-0E1BB922,"Favikul-Area52-US",...
```

### Removed: Warcraft Logs CSV Exports

The historical `./data/` directory of manually downloaded Warcraft Logs CSV exports has been removed from the active repository.

Those exports were never bronze parser input and should not be reintroduced as an active data dependency. Historical session logs still mention them because they were used during early research and initial rule-seed curation.

Historical bundled seed evidence (the JSON seed path is retired) included:

- `Arcane Expulsion` spell `1214081`, avoidable, from historical Warcraft Logs export evidence and pull-summary docs
- `Void Burst` spell `1269183`, avoidable, from historical Warcraft Logs export evidence

Do not invent rule rows for old CSV spell names that do not have a reliable local spell ID mapping. New external evidence should enter through explicit source-data ingestion, not a checked-in ad hoc `data/` folder. Current failure definitions live in the raid code catalog.

### Future: Strategy Diagrams

- **Minimap Backgrounds**: Datamined arena maps for strategy diagrams (post-MVP)

### Future: Patch-Aware Rule Source Data

New patch/season mechanic source data should be handled by a later bronze/source-data ingestion path. Do not block PR1 on this. The near-term rules foundation should work with local curated data and keep a clean import path for future spell/encounter metadata updates.

## Current Architecture: Bronze, Silver, Gold, Rules

### Layer Ownership

- **Bronze/log ingestion** owns raw WoW combat log files and provenance. `combat_log_files` remains the operational catalog for live and Warcraft Logs archive files.
- **Silver** owns deterministic projections under the `silver` Postgres schema: damage taken, damage taken events, damage done, deaths, current interrupt/cast observations, debuff applications, and player info. Event-grain silver rows are allowed only for named downstream rule, classifier, fact, or UI needs; silver must not become a generic raw combat-log event warehouse. `silver.interrupt_opportunity` records kicks and watched cast windows. Only a matched completion under the pull's effective required interrupt criterion is a miss.
- **Gold** owns analytic dimensions/facts and public-safe product read models under the `gold` schema. Current fact proof: `gold.fact_failure`; known gap: the local encounter detail page is not yet fully backed by gold read models.
- **Mechanics catalog** is authored under `WeGoNext.GameData.Raids` and synced straight into `gold.dim_mechanic_criterion`. There is one live catalog, no ruleset/activation/promotion lifecycle. The `rules.ruleset` and `rules.mechanic_criterion` tables are dropped (we-g18.10).

### Current Medallion Grain

- `gold.dim_encounter.id` is the analytics encounter grain.
- Silver tables use `encounter_dim_id`, not legacy `public.encounters.id`.
- `gold.dim_player` is conformed from `silver.player_info`.
- `gold.dim_mechanic_criterion` is the internal fact key table that facts reference.
- `gold.fact_failure` uses `(encounter_dim_id, player_dim_id, criterion_dim_id)` as its composite key.
- `silver.damage_taken_event` stores one row per player-targeted damage taken hit for the current damage-taken event families. It is broad within that family, but intentionally excludes player damage done, healing, casts, resources, buffs, and generic raw event payloads.

### Legacy Boundary

The existing frontend import flow and `public.encounters` are transitional app-domain surfaces used to load combat logs and bridge into the medallion pipeline. `public.mechanic_criteria`, legacy analyzer JSON cache output, and the old encounter detail analysis tabs are legacy-only and must not be used for new medallion views.

The legacy `/encounters/:id` analysis page has been pruned from active routing. Any replacement analysis page should be rebuilt against silver/gold/rules read models, not resurrected from cached analyzer output or the old public criteria flow.

### Mechanics/Rules Layer Decisions

- `mix we_go_next.sync_raid_rules [current_tier] [--rebuild]` writes the code catalog directly into gold. `seed_rules` with no args is a compatibility alias; JSON seeds and activate/promote/version flags are retired.
- Removed definitions become inactive on sync; dimension ids and stable criterion keys keep existing facts attached until rebuild. Backfills always use this live catalog.
- Optional `valid_from` (inclusive) / `valid_until` (exclusive) UTC instants scope a mechanic by pull start time. Undated keys are unchanged.
- `gold.dim_mechanic_criterion` validates thresholds by mechanic type:
  - `avoidable`: only `threshold["max_hits"]` as a non-negative integer
  - `interrupt`: optional `threshold["must_interrupt"]`, defaults to `true`
  - `targeted_cone`: first-class aim/cone mechanics such as Vaelgor & Ezzorak Dread Breath. The rule spell is the cast spell, while the threshold declares combat-log evidence:
    - `target_marker_spell_id`: pre-target marker debuff identifying the assigned/aiming player
    - `impact_spell_ids`: direct hit/miss damage spell IDs used to identify players clipped by the cone
    - optional `hit_debuff_spell_ids`: post-hit debuff/periodic damage IDs to keep linked with the same cone event
    - `max_safe_hit_count`: how many players may be hit without treating the aim as failed
    - `target_role_policy`: `any`, `tank`, or `non_tank`
    - `allowed_collateral_roles`: roles such as `tank` that can be intentionally included before a hit is counted as collateral
    - `position_evidence`: `ignored`, `optional`, or `required`
  - `soak`, `spread`, `stack`, `tank_mechanic`, `healer_mechanic`: empty threshold map until fact semantics exist
- Bootstrap current-tier mechanics through `WeGoNext.Rules.sync_current_tier_rules/1` or `mix we_go_next.sync_raid_rules`, not migrations.
- Supported `:avoidable` + `:damage_taken` code-defined raid mechanics are fact-eligible by default; do not require a manual `track: true` flag.
- `:targeted_cone` mechanics are not generic avoidable damage. They need a dedicated fact builder that attributes primary failure to the assigned/aiming target and records clipped players separately.
- Gold facts identify mechanics through `criterion_dim_id -> gold.dim_mechanic_criterion`. Sync does not delete these keys or their attached facts; rebuild replaces facts for each pull.

### Medallion Correctness Order

Current priority for real failure previews:

1. Keep current-tier raid mechanics defined as code under `WeGoNext.GameData.Raids.*`.
2. Sync code-defined mechanics and rebuild gold failure facts as one operator workflow.
3. Show real failure preview data from `gold.fact_failure` over imported logs.
4. Use DBM/WowAnalyzer/source-reference rows as evidence for authoring raid code, not as user-facing queues.
5. Expand fact semantics only when the supporting silver grain is defensible.

DBM/WowAnalyzer source-data work remains useful as provenance-rich evidence, but it is not a candidate queue and should not define active rules by itself.

DBM source import uses a focused static Lua declaration parser for `DBM:NewMod`, module metadata setters, `mod:NewSpecialWarning*`, and warning `SetAlert` calls. It does not execute Lua and its output remains `source_data.dbm_mechanic_candidate` source evidence only.

WowAnalyzer timeline source import exists as an evidence-only path for the local AGPL-licensed checkout. It stores static timeline source rows under `source_data.wowanalyzer_timeline_candidate` with file/line, comments, repository revision, and license provenance. It must not be treated as active rules or fact input by itself.

## Character List

All characters on **Wyrmrest Accord** (US)

### Main Raiding Character

- **Mittwoch** - Warlock (Demonology/Affliction)
- **Guild**: Hand of Algalon
- **Current Content**: Midnight Season 1 raids: The Voidspire, The Dreamrift, and March on Quel'Danas

### Alts

Nekoken (Druid), Elehal (Mage), Kitsuneken (DK), Kumaken (Shaman), Pannonica (DH), Kossil (Priest), Shoryuken (Monk), Kyouken (Rogue), Tatsuken (Warrior), Soryuken (Evoker), Kekonen (Paladin)

## Project Organization

### Directory Structure

```
we_go_next_dev/
├── we_go_next/                     # Phoenix/Elixir web app (Mix project)
│   ├── lib/
│   │   ├── we_go_next.ex                  # Main API
│   │   ├── we_go_next/
│   │   │   ├── analyzers/                 # Analysis modules
│   │   │   │   ├── death_analyzer.ex      # Death tracking ✓
│   │   │   │   ├── damage_taken_analyzer.ex # Damage tracking ✓
│   │   │   │   ├── interrupt_analyzer.ex  # Interrupt tracking ✓
│   │   │   │   └── debuff_analyzer.ex     # Debuff tracking ✓
│   │   │   ├── encounter.ex               # Encounter data structure
│   │   │   ├── encounter_store.ex         # ETS-backed encounter cache
│   │   │   ├── log_reader.ex              # File parsing with byte offsets
│   │   │   ├── importer.ex                # Incremental log import
│   │   │   ├── bronze/                    # Bronze reconciliation helpers
│   │   │   ├── silver/                    # Silver Ecto schemas
│   │   │   ├── gold/                      # Gold dimensions/facts
│   │   │   ├── rules.ex                   # Rules context
│   │   │   ├── rules/                     # Catalog sync flow table
│   │   │   ├── combat_log_file.ex         # Ecto schema for log files
│   │   │   ├── encounters/
│   │   │   │   └── encounter.ex           # Ecto schema for encounters
│   │   │   ├── accounts.ex                # User management
│   │   │   ├── application.ex             # OTP application
│   │   │   └── repo.ex                    # PostgreSQL Ecto repo
│   │   └── we_go_next_web/
│   │       ├── endpoint.ex                # Phoenix endpoint
│   │       ├── router.ex                  # Routes
│   │       ├── live/
│   │       │   ├── encounter_live/
│   │       │   │   ├── index.ex           # Encounter list LiveView
│   │       │   │   └── show.ex            # Encounter detail LiveView
│   │       │   └── settings_live.ex       # Settings LiveView
│   │       ├── components/                # Reusable components
│   │       └── controllers/               # Error handling
│   ├── mix.exs                            # Project config
│   └── priv/repo/migrations/              # Database migrations
├── tools/                          # Local spell/dungeon reference JSON
├── docs/
│   ├── sessions/                   # Immutable session logs
│   ├── historical/                 # Archived plans and research
│   ├── ARCHITECTURE.md             # Current medallion warehouse architecture
│   ├── OPERATIONS.md               # Import, rules, rebuild, and reimport workflows
│   ├── ROADMAP.md                  # Current board-aligned roadmap
│   └── VISION.md                   # Product direction and priorities
├── CLAUDE.md                       # This file
└── analysis_output_*.txt           # Parser output files
```

### Session Documentation

- Location: `docs/sessions/YYYY-MM-DD_description.md`
- **Immutable**: Never edit old session logs, always create new ones
- **Exception**: If information is later found to be incorrect, you may:
  1. ~~Strike through~~ the incorrect text using `~~strikethrough~~`
  2. Add a clarification remark (e.g., "_[Note: This was incorrect, see session X]_")
- These are the **only** allowable modifications to historical session logs

## Quick Reference

### Key Locations

- **Repo Root**: `/home/rpmessner/dev/games/wow-addons/we_go_next_dev/`
- **Phoenix App**: `/home/rpmessner/dev/games/wow-addons/we_go_next_dev/we_go_next/`
- **Retail logs**: `~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_retail_/Logs`
- **Forever logs**: `~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Logs`
- **Session Logs**: `docs/sessions/`

### Documentation

- **Docs Index**: `docs/README.md` - Active documentation map
- **Vision**: `docs/VISION.md` - Product direction and priorities
- **Architecture**: `docs/ARCHITECTURE.md` - Current medallion warehouse architecture
- **Operations**: `docs/OPERATIONS.md` - Import, rules, rebuild, and reimport workflows
- **Roadmap**: `docs/ROADMAP.md` - Current board-aligned roadmap
- **Historical Archive**: `docs/historical/` - Superseded plans and research
- **Sessions**: `docs/sessions/` - Historical session logs

### Running the App

```bash
cd we_go_next
mix compile
mix phx.server              # Start web UI at http://localhost:4000
# OR
mix run test_parse.exs      # CLI: Analyzes most recent combat log
```

## Project Tracking (docket)

Tickets are Markdown files in `tickets/`, managed with `docket` (prefix `we`, config in `docket.toml`) since 2026-12-13. Beads (`bd`) held them from 2026-07-19 until then; `.beads/` is gone and `bd` must not be used.

- Everyday commands: `docket ready` (unblocked work), `docket ls`, `docket show <id>`, `docket new`, `docket close --reason`, `docket dep`, `docket tree`. Run `docket check` after edits.
- **Initiatives are epic tickets `we-i1`…`we-i7`** (plus `we-i0`, the superseded Public Gold Mirror); issues are children of their initiative. The initiative docs in `docs/initiatives/` still hold scope/rationale; the tickets hold exact status.
- New working documents go where `docket doc path` says (`builds/<ticket-id>/`, `notes/`, `docs/specs/`). `docs/sessions/`, `docs/historical/`, `docs/initiatives/` and `docs/research/` are legacy folders: edit existing files there, add none.
- **Linear team `WE` is a frozen archive** (hard cutover 2026-07-19). `WE-###` ids were preserved as `we-###`; each migrated bead carries its Linear URL as `external_ref` and migration provenance in notes. For archive reads only, `scripts/linear.sh` + `LINEAR_API_KEY` still work (team `WE` id: `afac6458-4753-4e43-8cdc-05b5a0ed5052`). Never write to Linear here, and never use the `mcp__linear__*` MCP tools — they auth to a different workspace (`wow-ui-o-matic`) on top of the board being frozen.
- **Gas City factory:** this repo is a rig of the city at `~/gc` (shared with the ui-o-matic rig); the repo-tailored pack lives in **`.gascity/`** (quality-loop formula: implement → `mix quality` exec check → evidence → adversarial review → human gate bead; the factory never merges). Roles: `wgn.triager` (labels `factory-ok`/`needs-spec` — the throughput valve), `wgn.backlog-polecat` (dispatches ONE factory-ok bead per wake), `wgn.proposer` (files `proposal` beads; humans promote), plus the stock reviewer running the adversarial pass. Provider split: reasoning roles → Claude Fable 5, implementation lane → Codex gpt-5.6-sol (presets in `~/gc/city.toml`). Orders in `.gascity/orders/` are manual-trigger until first supervised runs. The interactive shell aliases `gc` to `git commit` — always call **`command gc`**, and pass `--city ~/gc` when running from this repo. **Cockpit:** start with `scripts/cockpit.sh` (not bare `mux start`) — it pins the cockpit to the same tmux server gc agents use (`[session] socket = "default"` in `~/gc/city.toml`) so `scripts/cockpit-relinker.sh` (cockpit window 1) can link agent windows natively into slots 6+ (mayor at 6); never `gc session attach` from inside tmux — it nests clients. Airmux owns windows 1–5; the relinker is a port of ui-o-matic's — keep fixes in sync. Gotchas and go-live steps: `docs/sessions/2026-07-19_gascity-factory-setup.md` and `2026-07-19_factory-roles-and-model-split.md`.

## Technical Details

### Combat Log Events for Diagnostics

- `SPELL_DAMAGE` - Avoidable damage (standing in bad)
- `SPELL_INTERRUPT` - Interrupt assignments (and missed)
- `SPELL_AURA_APPLIED` - Debuffs that shouldn't happen
- `UNIT_DIED` - Deaths with cause analysis
- `SWING_DAMAGE`, `SPELL_PERIODIC_DAMAGE` - Damage patterns

### Advanced-block semantics and pet attribution (verified on live 12.x logs)

- The 19-field advanced block (`infoGUID, ownerGUID, hp, maxhp, ...`) pertains
  to the **source** on `SWING_DAMAGE` but to the **target** on
  `SPELL_DAMAGE`/`SPELL_PERIODIC_DAMAGE`/`RANGE_DAMAGE`. Only pet *melee* lines
  carry the owning player's GUID; pet *spell* lines do not.
- Pet/guardian damage-done attribution therefore needs two evidence sources,
  combined in a full pass before aggregation (`Silver.Projector.pet_owner_map/1`):
  `SPELL_SUMMON` (mid-encounter summons — wild imps, Xuen, Grimoire pets) and
  swing-line `ownerGUID` (permanent pets summoned before the pull, which log no
  `SPELL_SUMMON` in the encounter slice). Both paths together attributed 100%
  of pet damage on a real Twin Fangs pull; unattributable pet damage is dropped.
- The Zig NIF emits `owner_guid` only when `infoGUID == source_guid` and the
  owner is a `Player-` GUID (`priv/native/combat_log_parser.zig`).

### Tech Stack

- **Backend**: Elixir (streams, pattern matching, fault tolerance)
- **Web Framework**: Phoenix with LiveView (real-time updates)
- **Database**: PostgreSQL with Ecto (encounter persistence, incremental parsing)
- **State Management**: OTP GenServers, ETS cache backed by DB
- **Diagrams**: Image generation with minimap backgrounds (future)

## Recent Updates

### 2026-10-31: Public mirror retired

- Removed upload intent, credentials, publishing controls, report slugs, public routes, and hosted deployment configuration (we-g18.2).
- Local JSON documents and stable gold identity keys remain. Old mirror plans describe retired infrastructure, not current architecture.

### 2026-05-18: Failures View and Legacy Analysis Pruning

- Added `/failures` as the first medallion-backed UI, reading grouped mechanic failures from `gold.fact_failure` and gold dimensions.
- Closed the PR1 backend acceptance gate and moved PR2 UI work behind medallion read models.
- Pruned the legacy encounter detail route and tab components that read cached analyzer JSON and `public.mechanic_criteria`.
- Removed the legacy public criteria/context, spell-preference model, analyzer JSON cache modules, and analysis backfill path. `public.encounters` remains only as transitional import bookkeeping.

### 2026-05-17: Medallion and Rules Foundation

- Reworked gold/silver failure fact path away from legacy public-domain tables.
- Added `gold.dim_encounter` as the analytics encounter grain.
- Re-keyed silver projections to `encounter_dim_id`.
- Added `gold.dim_mechanic_criterion` as the current criterion snapshot table.
- Added `rules` schema with `rules.ruleset` and `rules.mechanic_criterion`.
- Added idempotent rules seed path via `priv/rules/initial_mechanic_rules.json` and `mix we_go_next.seed_rules`.
- Seeded initial local evidence rules for `Arcane Expulsion` and `Void Burst`.
- Refactored importer encounter insertion to distinguish inserted vs existing rows so future rebuild hooks run only for new encounters.
- Documented the broader rules-layer plan; this plan is now archived at `docs/historical/rules_layer_refactor.md`.

### 2025-11-28: MVP Core Complete - Pull Summary Implementation (Legacy, Since Pruned)

- Implemented `PullSummary` analyzer that aggregates all analyzer outputs
- Added "Summary" tab as default view in encounter detail LiveView
- Summary includes: wipe cause, deaths breakdown, critical failures, players needing coaching, recommendations
- Updated roadmap: all non-negotiable MVP features now complete
- Documented the end-to-end testing plan; this plan is now archived at `docs/historical/INTEGRATION_ROADMAP.md`
- Next step: wire up log selection UI and live file watching for real-time demo

### 2025-11-27: Criteria System and Failure Detection (Legacy, Since Pruned)

- Implemented criteria system for tracking specific mechanics
- Added FailureAnalyzer that checks damage/interrupts against criteria
- Failures tab shows mechanic failures by player and by mechanic
- UI allows clicking abilities to mark them as "avoidable", "must interrupt", etc.

### 2025-11-26: Project Renamed to "we_go_next"

- Renamed from generic "combat_log_parser" to raid-themed "we_go_next"
- Name references raid progression phrase ("we go next" after wipes)
- Updated all module namespaces: `CombatLogParser` → `WeGoNext`, `CombatLogParserWeb` → `WeGoNextWeb`
- Migrated database: `combat_log_parser_dev` → `we_go_next_dev`
- All 25 source files updated, project compiles and runs successfully

### 2025-11-25: Phase 1 Complete, Between-Pull Focus Confirmed

- All four core analyzers complete (death, damage, interrupt, debuff)
- Clarified that WoW buffers combat log writes during combat (not suitable for true real-time)
- Confirmed between-pull analysis as primary focus - log flushes on encounter end
- "Live dashboard" renamed to "between-pull dashboard" throughout docs

### 2025-11-24: Added Mythic+ as Secondary Goal

- M+ analysis works automatically (same combat log, same analyzers)
- Raid progression remains primary focus for MVP
- M+-specific features (death timers, affix tracking) planned for post-MVP

### 2025-11-24: Project Pivot to Diagnostic Tool

- Shifted from personal DPS analysis to raid-wide diagnostic focus
- Former launch-driven framing was tied to Midnight expansion raids; current work is board-driven medallion UI and fact/dimension buildout
- Three output modes: live dashboard, between-pull analysis, strategy diagrams
- Iterative boss criteria building for progression
- Private coaching focus (not public callouts)

### 2025-11-23: WoWAnalyzer Research

- Studied WoWAnalyzer architecture patterns
- Identified normalizer pipeline approach
- Created initial roadmap (now superseded by diagnostic focus)

### 2025-11-22: Combat Log Parser Working

- Built Elixir parser for WoW combat logs
- Successfully parsed 603MB log with 20 encounters
- Foundation established for real-time processing

## Development Philosophy

### PRIME DIRECTIVE: Real Data Through Medallion UI

The tool must make real combat logs usable through the medallion path without requiring IEx, SQL, or manual database repair.

When making scope decisions:

- Prefer frontend flows that unblock real-data dogfooding over deeper backend modeling in isolation.
- Keep fact/dim/criterion semantics explicit and rebuildable.
- Build facts only when the supporting silver grain and rule semantics are defensible.
- Make stale, missing, and empty states diagnosable in the UI.
- Do not reintroduce legacy analyzer-cache tabs or `public.mechanic_criteria`.

If scope pressure appears:

1. Prefer real failure preview from code-defined current-tier raid mechanics.
2. Collapse rule sync/rebuild plumbing before adding more source-data automation.
3. Never infer a miss from `success = false` alone. Reimport old silver rows for cast-start evidence.
4. Bump failure derivation stamps when fact semantics change so stale-data diagnostics can identify rows that need rebuild.
5. Ship clear readiness diagnostics before adding more failure types.

### Other Principles

- **Progression-focused**: Build what we need as we discover problems
- **Private coaching**: Help players improve without embarrassment
- **Iterative**: Start generic, add boss-specific criteria during prog
- **Between-pull focus**: Analysis ready during runback when it's actionable

## How We Build: Spec / Verifier / Environment

Three disciplines, not a post-hoc checklist (lineage: Karpathy's three-layer model, adopted from the `agent-orchestration-app` charter). They're the _method_ — when something feels off, the question to reach for is "which layer is this?"

- **Spec** — state the objective precisely enough that nothing is left to assume, with a measurable done-condition. For medallion work that means a concrete observable outcome ("`Arcane Expulsion` failures appear in `/failures` for log X after sync + rebuild"), never "improve the warehouse" or "clean up the projector." If you can't name the row, count, or UI state that proves it done, the spec isn't ready — plan it into tickets first (see the `~/dev` working agreement) and give a short rundown for pushback _before_ executing.
- **Verifier** — close the loop with automated checks _plus evidence_, not an eyeball pass or an assertion. The evidence is what was actually observed (the failing→passing test, the fact-row count before/after a rebuild, the readiness diagnostic), not "looks done." `mix test` + `mix credo` (zero compile warnings) are the floor; real-data dogfooding through the medallion UI is the proof for anything touching facts/dimensions. A "done" without referenced evidence is not verified — use the `verify-before-claiming` skill.
- **Environment** — enforce safety in code, not in prose. Branch before committing; commit/PR only when asked; never auto-merge; don't reintroduce legacy `public.mechanic_criteria` or analyzer-cache surfaces; bump failure-derivation stamps when fact semantics change so stale rows are mechanically detectable. A rule you merely intend to follow is not a boundary — a check or a guard is.

The constraint that keeps all three honest: **you can outsource the doing, not the understanding.** Every change ultimately resolves against a person reading the diff and its evidence.

## Quality Loop

Treat each correctness/quality pass as a loop with a real loss function (adapted from the `ui-o-matic` quality-ratchet loop). "Make it better" is too vague to act on; "rebuild `fact_failure` so missed-interrupt counts stop double-counting, dropping the row count from N to the expected M" is actionable.

1. Collect the relevant signal (a failing test, a stale/empty medallion state, missing failures over a real log, a credo finding).
2. Pick one narrow hypothesis.
3. Patch only the files that hypothesis needs.
4. Run checks (`mix test` — `--failed` / `path:line` to stay fast; `mix credo`; `mix precommit` when present).
5. Compare before/after on a stable, comparable signal (test pass count, credo warning count, fact-row deltas, readiness diagnostics, parse throughput).
6. Human reviews the diff plus that evidence.
7. Commit (granular, per phase) — only when asked.

**Ratchet vs rubric.** A _ratchet_ is a mechanical check emitting a stable, comparable output (tests → green, credo warnings → 0, fact-row deltas, derivation stamps, a repeatable parse benchmark). A _rubric_ is human/LLM judgment, and is not a ratchet until it produces a repeatable, low-noise output. Prefer ratchets; when a review finding recurs, promote it into a check (a test or a credo rule) so the loop catches it next time instead of a human re-finding it.

**Performance.** Measure before optimizing, with a repeatable benchmark, then compare before/after — don't guess at the hot path. The combat-log parser / Zig NIF and the silver projectors are the realistic hot paths; benchmark the specific stage rather than eyeballing it.

## Testing

**State tables and TLA+:** When changing `WeGoNext.StateTable` or a consumer, model or TLC config, use the `check-statecharts` skill (`.agents/skills/check-statecharts/SKILL.md`).

### Use the lowest faithful test layer

Unlike the `ui-o-matic` addon — which can only get real behavior out of a live WoW client and so leans on in-game probes — everything here is testable inside the Elixir/Phoenix stack. Put each test at the cheapest layer that can faithfully assert the behavior: don't push pure logic up into a slow feature spec, and don't fake out behavior that only the full stack exercises.

- **Unit (`ExUnit`, no DB)** — pure logic: `LogReader`/parser decoding, projector transforms, fact/threshold math, criterion validation, source-data parsers. Fast lane; most coverage lives here.
- **Context/integration (`DataCase`, DB)** — silver projections and gold fact rebuilds against seeded rows, rules sync, migrations, anything keyed on `encounter_dim_id`. Assert the rebuild/read-model output, not internals.
- **LiveView / controller (`ConnCase`, `Phoenix.LiveViewTest`)** — `/failures` and other medallion read-model views, plus their empty/stale/missing states and the settings/import flows.
- **Feature (`Wallaby`, page objects)** — end-to-end real-data dogfooding (import → encounter → failure preview). Slowest; reserve for the cross-cutting flow and use the page-object pattern below.

### Feature Tests with Page Objects

Feature tests (Wallaby integration tests) **must use the page object pattern**. This keeps tests readable and maintainable.

**Page objects location:** `test/support/pages/`

**Pattern:**

```elixir
# Good - using page objects
session
|> HomePage.navigate()
|> HomePage.ensure_page_loaded()
|> HomePage.select_log_file()
|> HomePage.click_import()
|> HomePage.wait_for_encounters()
|> HomePage.click_first_encounter()
|> EncounterDetailPage.ensure_page_loaded()

# Bad - raw selectors in tests
session
|> visit("/")
|> assert_has(css("h1", text: "WoW Raid Diagnostic Tool"))
|> execute_script("var select = document.querySelector...")
|> click(css("button[type='submit']"))
```

**Available page objects:**

- `HomePage` - Encounter list, log selection, import/refresh
- `EncounterDetailPage` - Encounter detail view, tabs, assertions
- `SettingsPage` - Path configuration, file watching

**Creating new page objects:**

1. Create `test/support/pages/your_page.ex`
2. `use Wallaby.DSL`
3. Add `navigate/1`, `ensure_page_loaded/1` functions
4. Add action functions (`click_*`, `fill_in_*`)
5. Add assertion functions (`assert_*`)

**Reference:** See `~/dev/fun/tilex/test/support/pages/` for the original pattern.

### Sandbox blind spots

Every test runs inside the SQL sandbox's transaction, so code that only works inside a transaction passes the suite and fails in dev. Example: `Repo.insert!(..., mode: :savepoint)` raises "transaction is not started" outside a transaction; gate it on `Repo.in_transaction?()`. Run new write paths once against dev before calling them done.

### Caching

Explore all other alternatives before reaching for ets table caching

### Running Tests

```bash
# All tests
mix test

# Feature tests only
mix test test/features/

# Specific test
mix test test/features/minimal_flow_test.exs

# With Credo
mix credo
```

Feature tests fail with Wallaby `invalid session id` on this WSL host because the snap chromedriver cannot launch the `/snap/bin/chromium` wrapper from inside its namespace. Put a `google-chrome` symlink to `/snap/chromium/current/usr/lib/chromium-browser/chrome` in a directory under `~/snap/chromium/common/` and prepend that directory to `PATH` for the run. Parallel worktrees also need `MIX_TEST_PARTITION` and `TEST_PORT` set.

<!-- BEGIN FOREMAN -->
## Tickets

Use `docket` for tickets and document paths. Run `docket check` after edits. See the globally linked `tickets` skill (`~/.agents/skills/tickets/SKILL.md`).
<!-- END FOREMAN -->
