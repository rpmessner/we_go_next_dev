# Analysis tracer contracts

## Tool interface

`WeGoNext.Analysis.Tool` declares `name/0`, `description/0`, `input_schema/0`,
and `run(args, session)`. JSON args have string keys. The session is a persisted
`WeGoNext.Analysis.Session`, not an MCP connection or the current FileWatcher log.
`Registry.tools/0` is the enabled module list. `Registry.definitions/0` produces
MCP definitions. The tracer enables only `session_context` and `list_pulls`.

Every evidence Tool input includes `session_id`, the UUID returned by the
`analysis-session` prompt or the `start_session` Tool. `start_session` takes only
optional `boss` and `log` strings and requires no prior session. `list_pulls` accepts optional `boss`, `night`, and
`cursor` strings. Boss matches an exact name or WoW encounter id. Night is a UTC
`YYYY-MM-DD` date, always within the session log. The session's optional boss
argument records intent; it does not hide other bosses in that log.

`run/2` returns `{:ok, envelope}` or `{:error, short_reason}`. Successful envelopes
have `data`, `evidence`, `truncated`, and `next_cursor`. `Result.page/5` accepts
ordered `{data_row, evidence_row}` pairs, JSON args, a `{tool_name, session_id}`
scope, an optional data renderer, and an optional byte cap. It measures the whole
JSON envelope, including evidence and cursor, against 8,192 bytes by default.
A row that cannot fit alone returns a Tool error instead of silently dropping data.

Cursors encode a row offset and a digest of the scope and filters. They are not
authentication tokens. Continuations use the same Tool, session, and filters.
Results are deterministic against unchanged source data; imports between pages
can change the ordering. Restart pagination after an import.

`session_context` limits each page to 3,072 bytes. Pull rows precede roster rows.
Freshness counts cover the entire log; freshness id lists cover the current page.
Null `pull_id` means the public import catalogue has no matching gold encounter.
`public_encounter_id` is bookkeeping, never the analytics pull id. Roster fields
come from silver without aliasing. Class and spec are numeric ids, or null when
unknown. Missing failure facts do not establish that a pull is fresh or clean.

## Damage-done target classes

`damage_done(pulls, player?, target_class?)` reads owner-attributed
`silver.damage_done` and returns one compact row per pull/player with total,
boss, priority and other damage. Class shares are fractions of that player's
**all-target** total, with zero shares for a zero total. `player` matches exact
name or GUID. `target_class` (`boss`, `priority`, `other`) selects players with
positive damage in that class; it never changes totals or share denominators.
Players without silver damage rows are not synthesized from the roster.

The encounter-scoped lists live in the raid catalogs' `damage_targets/0`.
`targets_verified` means NPC identities were checked against a real log, not
that the list is exhaustive or an official WCL ranking rule. Missing catalogs
and unverified bosses are explicit in evidence. Unknown NPCs remain **other,
not proven padding**. Priority intent is authored knowledge. No damage-done
time grain, phase weighting, DPS percentile, or spec comparison is inferred.

Each evidence row includes pull-start time, the target catalog and one largest
silver target/spell aggregate per nonempty class (ties by target GUID, then
spell id). These are bounded samples, not a complete spell breakdown. Compact
player rows paginate with the normal scoped cursor and 8,192-byte envelope cap.

## Discovery

`discovery(pulls?, night?)` ranks player-damage spells with no active catalog
mechanic in the requested session-log scope. Omit both filters for the whole log;
`night` is a UTC date, intersected with `pulls` when both are supplied. Ranking is
total silver damage descending, then spell id. It does not infer avoidability or
write catalog rules. Melee/environmental synthetic spell id 0 is not a candidate.

Coverage is per pull: active `gold.dim_mechanic_criterion`, boss, inherited
difficulty and inclusive/exclusive validity windows, including linked cone
impact and hit-debuff spell ids. An inactive or out-of-scope mechanic does not
hide a spell. A partly covered spell's totals count only its uncovered pulls.

Each data row is a candidate/pull citation and repeats the candidate's scope-wide
rank, damage, hits, distinct players, recurrence and killing-blow count. Do not
sum these repeated totals. Evidence gives per-pull totals, roster size, pull start
and first/last hit milliseconds. These are observations, not a claim that all
silver projections are fresh; use `session_context` for freshness diagnostics.

Silver lacks suffixes and casts. A filtered bronze parse enriches the candidate
spells only; the parser preserves terminal `ST`/`AOE` without per-hit file reads.
Shares use all bronze hits,
including unknown suffixes, as the denominator. Missing bronze or a silver/bronze
hit-count mismatch makes scope-wide shares null and `bronze_complete` false.
`bronze_hits` and `matched_hits` then describe only the available observations.

Cast matching is deliberately conservative: a direct hit must have exactly one
same-source/same-spell `SPELL_CAST_SUCCESS` in the preceding 1,000 ms and file
order. Periodic hits remain unmatched. `targets_per_cast` gives min/max/mean
distinct targets over matched casts only, null when none match; `cast_sample`
cites one original byte offset and timestamp. Separate `hit_cluster_targets`
groups same-source, exact-timestamp hits; a cluster is **not** a proven cast.
Neither suffix nor sparsity establishes mechanic intent. The Sept 6 log has
no same-spell success casts for Fumes, Venom or Spit, so their cast sparsity is
unknown even though hit spread and recurrence are measurable.

Rows paginate without dropping pull citations under the normal 8,192-byte cap.
The executor retains the five-second deadline, read-only transaction and audit
recording. No new lifecycle, schema, cache or gold fact is introduced.

Performance: silver aggregates before catalog exclusion; rank/cursor selection
precedes bronze enrichment. Batches of 16 citation rows share one filtered parse
per pull, with at most four concurrent bronze reads. Each candidate still uses
all its uncovered pulls for scope-wide evidence, including on continuation pages.
Do not restore per-hit file reads: mount latency dominates on the real archive.
From `we_go_next/`, run `MIX_ENV=dev mix run --no-start
../scripts/bench_discovery.exs LOG_ID PULL_ID...` to check the real dev database
and original log against a 3 s first-page budget. The benchmark forces read-only
connections and does not start background workers; `DISCOVERY_DRAIN=1` checks all
night continuations against the unchanged executor boundary.

## Wipe-cause Promotion

`wipe_cause(pulls)` reads `gold.fact_wipe_cause`, silver deaths, encounter dimensions and freshness metadata.
`recurring_across_wipes` is a list of `{encounter_id, encounter_name, blows}` groups.
Each blow has `spell_id`, `spell_name`, and `pulls` (distinct current wipes of that boss).
Only blows on at least two wipes qualify; two bosses with one wipe each never qualify.
This summary includes all player deaths, not just deciding deaths, and matches Tonight.
Its envelope data has `deciding_deaths`, `most_common_deciding_killing_blow`,
`model_calls: 0` and `model_cost_usd: 0`. The most common blow counts deaths
across all requested pulls, breaks ties by spell id, and is null unless some
killing blow occurs at least twice (a count-1 "most common" is noise). Each fact row includes pull id, rank,
player, pull-relative death time, recorded killing-blow spell/source, catalog
mechanic/type, nullable avoidability, derivation version and rebuild time.
Evidence cites `gold.fact_wipe_cause`, pull start and `ms_into_fight`.

The approved rule is first three player deaths strictly before pull end minus
30 seconds; kills and resets under 10 seconds have no facts. This is not the
full WCL combat-resurrection/first-cluster heuristic. The first loss is not
proof of causation. `unknown` catalog intent and uncatalogued spells have null
avoidability. Joining catalog mechanics is boss- and damage-family-specific.

Per-pull status is `current`, `kill`, `reset`, `missing_or_stale_gold`, or
`stale_silver_deaths`. An empty result still emits a status row. Reimport stale
silver deaths before rebuilding gold; a gold rebuild cannot repair silver.
The encounter stamp records successful empty builds. The most-common summary
counts deciding deaths across the entire requested scope, not the current page,
and breaks frequency ties by spell id. Unknown killing blows do not compete.

`Analysis.BuiltInQuestions` binds “Why did this pull wipe?” to this Tool.
`answer("wipe_cause", args)` uses the same validated, read-only execution and
Tool-call recording as MCP, without a model. The future question picker can
call this boundary; this Promotion does not implement its lifecycle UI.

## Bronze escape hatch

`log_events` takes one positive gold `pull` id plus a `filters` object. Optional
keys: `event_types`, `source_guids`, `target_guids` (exact string lists),
`spell_ids` (integer list, 0 for synthetic melee/environmental), `time_min_ms`
and `time_max_ms` (inclusive nonnegative integer milliseconds from pull start).
Lists OR within a key; keys AND across. Empty lists are invalid. At least one
nonempty list or a narrower-than-pull time window is required. Results preserve
raw parser fields and file order; each evidence row has pull id, original log
timestamp, absolute byte offset and `bronze.combat_log` source. Follow the normal
result cursor with identical arguments; every page re-parses, never caches.

The Tool uses the session log's path and gold start/end bytes, not public import
byte bounds. Missing files name that path in a Tool error; there is no path
resolver. **Timestamp gotcha:** the NIF ignores timezone offsets when calculating
relative time. The Tool reads the original timestamp at the gold start byte;
formatting the UTC dimension timestamp would shift time-window matches by hours.
Raw cast/aura observations are not proof of cooldown availability on their own.

## Execution and recording

`Analysis.call_tool/2` resolves the session, validates inputs with `Arguments`,
and calls `Executor.run/3`. `Arguments` supports the JSON Schema subset listed
in its module documentation, including nested objects and arrays. A Tool needing
other schema keywords must extend that validator with tests. Each execution uses a supervised, unlinked task with
a five-second deadline and a read-only Postgres transaction. The operator-approved
`start_session` Tool is the sole session-creation exception: it runs under the same
task deadline without the read-only transaction, and its call is recorded against
the newly created session. All evidence Tools retain read-only enforcement. Statement timeout
is also five seconds. Tool code must not write files. The two tracer Tools read
only existing database rows; neither reparses logs nor rebuilds medallion data.

The executor returns errors without stack traces or internal exception messages.
The caller records success or failure outside the read-only transaction in
`analysis.tool_calls`. `result` is the full bounded envelope sent in MCP text
content, `result_size` measures its encoded JSON bytes, and `duration_ms` measures
execution through result preparation, excluding audit insertion. Error envelopes
also have `error`; MCP returns them with `isError: true`.

Unknown or missing sessions produce audit rows with a null session foreign key.
The original args retain the supplied id. Existing sessions and calls have
restricting foreign keys and no automatic expiration. Verdicts are added by a separate additive migration; their recording-path write
exception and JSONL export contract are in [session-export.md](session-export.md).
Playbooks and messages are not part of the tracer migration.

## Playbooks

`priv/analysis/playbooks/*.md` holds reviewed Markdown with front matter. The
supported front matter is five scalar/array fields: `title`, `scope` (`global`
or `boss`), `encounter_ids` (JSON array of positive game encounter ids),
`question_families` (JSON array drawn from `wipes`, `deaths`, `mechanics`,
`coaching`, `own-play`), and `status` (`active` or `retired`). Duplicate, missing
or invalid fields fail closed. Use the shipped global file as the authoring
example. Boss Playbooks must name at least one encounter id.

Startup loads active global and matching boss Playbooks. `list_playbooks` filters
active metadata by `question_family`; `get_playbook` fetches active Markdown by
catalogue id, with ordered body parts and standard cursor pagination. Retired
Playbooks are never returned. `analysis.sessions.loaded_playbooks` stores unique
`{id, git_commit}` pairs for startup and subsequent successful fetches; the commit
is repository HEAD, or null when git is unavailable. The provenance update runs
outside the read-only Tool transaction and locks the session row to preserve
concurrent loads. Old sessions default to an empty list; they are not backfilled.

## MCP transport

`POST /analysis/mcp` uses stateless Streamable HTTP with JSON responses and MCP
protocol revision `2025-03-26`. Initialization advertises Tools and prompts.
Notifications return HTTP 202; GET returns 405 because there is no SSE stream.
The negotiated March revision supports request batches, except initialization.
There is no MCP transport session id. Invoking `prompts/get` for
`analysis-session` always inserts a new Analysis session, even after reconnects.
Prompt arguments are positional: optional `boss` first, optional `log` second.
Blank or whitespace-only values are absent. `log` accepts an imported
`combat_log_files.id` string or a case-insensitive filename fragment (including
numeric fragments such as `090626`). An exact id in the log catalog wins over
filename matching. An unimported id returns choices, not another log.
Without `log`, startup selects the latest non-null `last_parsed_at`,
breaking ties by log id. Unknown or ambiguous logs return ordinary prompt text,
not protocol errors: no session is created, and the five most recent imports
are listed with id, filename, last-import UTC date and encounter count. Unknown
bosses start with boss unset and a warning. Boss names and game encounter ids
resolve against pulls in the selected log.

Prompt-less clients (including `claude -p`) call `start_session(boss?, log?)`.
It uses exactly the same startup path, returns `{session_id, instructions}` in
the standard bounded result envelope, and records the call. Instructions include
the loaded Playbooks. A log-selection response has a null session id and an audit
row with no session foreign key. Unusable log selection never mints a session.

Only dev enables the endpoint; tests enable it explicitly for protocol checks.
The plug checks the socket peer, Host, and optional Origin before reading JSON.
Only loopback peers and localhost hosts/origins pass. Forwarded headers cannot
relax the check. Dev's existing `0.0.0.0` binding and Tidewave remain unchanged.
Requests are limited to 64 KiB. No authentication is added beyond local access.

### Transport choice

The maturity check found [Anubis MCP](https://github.com/zoedsoupe/anubis-mcp),
the maintained Hermes successor, with Streamable HTTP server support. The tracer
uses a thin Plug endpoint instead: this ticket needs only synchronous JSON
responses, notifications, and no transport session state. It adds no dependency
or provider client. The protocol tests cover this limited implementation.

Sources checked for this choice:

- [MCP Streamable HTTP, 2025-03-26](https://modelcontextprotocol.io/specification/2025-03-26/basic/transports)
- [MCP initialization lifecycle](https://modelcontextprotocol.io/specification/2025-03-26/basic/lifecycle)
- [Anubis transport documentation](https://anubis-mcp.hexdocs.pm/transports.html)

The connection command and operator verification steps are in the build report.
