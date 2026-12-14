---
id: we-xf4
title: "AI analysis phase 1: Tools over MCP"
type: epic
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-29
closed: 2026-10-30
close_reason: "Phase 1 done: all 10 acceptance checks have evidence (live session + verdict + export; 12 Tools over MCP; size cap; log_events 0.35-0.46s on real pulls; read-only/loopback tests; reference set operator-verified rev 2; Opus 5.5 baseline recorded; medallion untouched by phase 1 itself, the we-6l9 silver fix was separately approved; gates green). Follow-ups: we-c5q.12 session screen prototype, phase 2."
---

Spec: docs/specs/ai-analysis-phase1.md (decisions and verification plan live there). Decision map: we-c5q.

## Goal

Let the operator run real Analysis sessions from Claude Code over the logs on file. Claude Code calls our starter Tools through a dev-only MCP endpoint, and every Tool call and verdict is recorded so retros can find promotions.

## Why

The operator wants analysis to grow through use: an expensive model explores early in a raid tier, operations it repeats get promoted into Tools and Playbooks, and later sessions get cheaper and more automated. Phase 1 is the cheapest way to start collecting that usage. Claude Code is the chat, so no session UI or API client is needed before real sessions exist. Success for the operator is asking the 12 corpus questions (`docs/ai-analysis/question-corpus.md`) about the Sept 6 raid between or after pulls and getting cited answers, with a record good enough to review afterwards.

## Non-goals

- The in-app agent loop, Anthropic API client, LiveView session screen, and spend-cap enforcement (phase 2; decisions locked on the map).
- Composite Tools (pull comparison, unruled-spell ranking, coaching notes). They must emerge through Promotion. Shipping them now defeats the point.
- Auto-runs, in-app retro, DB-backed Playbooks, model routing (Jev), name aliasing.
- Any exposure beyond the operator's machine: no public mirror, no raider access.
- Initiative 7's defensive/consumable silver grain. `log_events` stands in for it.
- Anti-goal: Tools that write anything, or that turn silver into a generic raw-event warehouse.

## Acceptance checks

1. **End to end, outside the code.** In Claude Code, the operator connects to the MCP endpoint, starts the `analysis-session` prompt and asks corpus Q1 about a Sszorak pull from Sept 6. The answer cites Tool evidence for every factual claim, and each Tool call it made appears as a row in the `analysis` Tool-call table.
2. **All 11 Tools listed over MCP** (7 starter plus 4 session-support), each with passing tests per the verification plan.
3. **Size cap holds.** On the largest real pull (Twin Fangs, about 107 MB, 368k events), every starter Tool's result stays at or under the cap, or truncates with a usable cursor.
4. **`log_events` speed.** A filtered `log_events` call on that pull returns in at most 0.5 s on the ReleaseSafe build, from local disk. Baseline: 1.04–1.34 s unfiltered ReleaseSafe and 2.2–3.9 s Debug (we-c5q.3).
5. **Read-only and loopback-only are enforced.** A test shows a Tool attempting a write fails inside its read-only transaction, and an MCP request from a non-loopback address is rejected.
6. **Verdicts land.** Saying "that's wrong, it was X" in a session produces a structured verdict row linked to the session.
7. **Export works.** Exporting a real session yields JSONL in which each Tool call from the transcript is matched to its server-side row.
8. **Reference set.** All 12 reference answers are checked in and operator-verified. One graded run of the 12 questions is recorded as the baseline score; phase 1 sets no pass threshold.
9. **Medallion untouched.** No silver, gold or rules schema changes. Import behaviour of `parse_events/4` is unchanged: existing import and silver tests pass.
10. **Gates.** `mix test` (feature tests need a working chromedriver), `mix credo`, `mix format`, zero compile warnings.

## Ask-first boundaries

- Adding any dependency other than a single MCP server library, or upgrading Req.
- Any change to silver, gold or rules schemas or projections, or to `parse_events/4` behaviour.
- Any write path from a Tool, or binding the endpoint beyond localhost or outside dev.
- Adding a Tool beyond the starter and session-support set, or any composite Tool.
- Calling the Anthropic API from the app.
- Writing boss Playbooks before a retro proposes them.
