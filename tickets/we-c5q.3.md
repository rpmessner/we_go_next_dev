---
id: we-c5q.3
title: "How can Tools read bronze, silver and gold fast enough over 1GB+ logs?"
type: decision
status: closed
priority: 2
parent: we-c5q
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: ["wayfinder:research"]
created: 2026-10-29
closed: 2026-10-29
close_reason: "Silver/gold answer most families in ms; anything else = filtered bronze re-parse of one pull (~0.2 s with in-NIF filter); NIF needs ReleaseSafe + dirty scheduler"
---

## Question

What read paths exist today, and what is missing, for Tools to answer agent queries in interactive time over real logs (the Sept 6 log is about 1.17 GB)?

- Bronze: `LogReader` byte offsets, encounter boundaries, the Zig NIF parser. Can a Tool re-parse one encounter's byte range on demand, and how long does that take on a real pull? Is there an index from encounter/pull to byte range?
- Silver/gold: which projections and facts already answer common questions (damage taken events, deaths, debuffs, interrupts, damage done, fact_failure)?
- What a Tool needs that no layer has (e.g. raw event slices filtered by unit/spell/time window) and the cheapest way to provide it without turning silver into a generic raw-event warehouse.
- Measured timings on a real log, not estimates.

This is local-codebase research: read the code, benchmark on a real log, report numbers.


## Notes
- 2026-10-29 Ryan Messner: Resolution (research, 2026-10-29, all numbers measured). Detail: docs/research/tool-read-paths.md + docs/research/scripts/ on local branch research/tool-read-paths (1c748f7).
  
  - Byte-range index already exists: gold.dim_encounter and public.encounters carry start_byte/end_byte; lookup 0.05 ms; parse_events/4 re-parses one pull on demand. (No LogReader module exists; the AGENTS.md listing is stale.)
  - Bronze re-parse of the largest pull (Twin Fangs, 106.7 MB, 368k events): 2.2-3.9 s on the dev Debug NIF build, 1.0-1.3 s ReleaseSafe on local disk, 1.4-1.75 s from /mnt/e. Median pull ~0.6 s ReleaseSafe. One parsed pull is ~200 MB BEAM heap: caching parsed pulls is not viable.
  - In-NIF substring prefilter prototype: largest pull 0.14-0.21 s and 7-9 MB result. The parse, not Elixir filtering, is the cost.
  - Recomputing silver at Tool time is not viable (3.7-4.8 s per pull).
  - Silver/gold are interactive: single-pull queries 0.03-1.7 ms; one spell across 26 pulls 18-20 ms; one player across all pulls 63-66 ms (seq scan); encounter document read 8-18 ms per MB.
  - Read path per question family: pull summary -> encounter document; failures -> gold.fact_failure; deaths/hits/debuffs/damage done/casts -> silver tables; anything else (heals, buffs, resources, raw event slices) -> filtered bronze re-parse scoped to one pull.
  - Prerequisites: ReleaseSafe + dirty_cpu NIF, a filtered parse entry point, Tool bronze reads from local disk, a resolver for moved archive paths (10/29 combat_log_files paths stale).
  - Not measured: typed field-level NIF filters, dirty-scheduler behaviour under LiveView load, truly cold /mnt/e, Sept 6 silver/gold (that log is not imported).
