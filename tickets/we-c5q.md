---
id: we-c5q
title: "AI analysis layer: LLM agent over the logs, growing its Tools through use"
type: epic
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: ["wayfinder:map"]
created: 2026-10-29
closed: 2026-12-13
close_reason: "Wayfinder map reached its destination: all 14 decision tickets closed, phase 1 built (we-xf4) and phase 2 built (we-cqa, one guard ticket left). The 'Not yet specified' list in the body (Auto-run, in-app retro, tier automation, routed selection, evaluation over time) stays as the record of unplanned future work. README: no change needed."
---

## Destination

An approved spec, split into build tickets, for phase 1: the starter Tools in a WeGoNext.Analysis context, exposed over a dev-only MCP endpoint so real Analysis sessions run from Claude Code, with the Tool-call log, record_verdict, analyst instructions, Playbooks and the Sept 6 reference set. Plus the locked phase 2 decisions (in-app loop, tiers, caps, analysis schema) that the phase 1 build must not contradict. (Redrawn 2026-10-29: the phase 2 session screen is prototyped after phase 1 has real sessions.)

## Notes

- Vocabulary: `GLOSSARY.md` (Analysis session, Tool, Playbook, Auto-run, Promotion, Retro). Every session uses these terms.
- Charting decisions (2026-10-29, with the operator):
  - Local operator only. The first slice is driven by chat; context-driven Auto-runs come after Tools are built out through use.
  - The layer sits on top of the medallion: Tools read bronze, silver and gold. The medallion stays the reproducible source of truth.
  - Promotion targets are Tool (code), Playbook (data), Auto-run and medallion output. Only Tool and Playbook are designed in this map.
  - Retro proposes promotions and the operator approves them. Tool code lands as normal reviewed repo changes. The in-app agent never writes or runs generated code. Playbooks are stored data.
  - First retros run outside the app (Claude Code over exported session records, like `/retro`). An in-app retro comes later.
- Skills: grilling and domain-modeling for decisions; research, prototype; ui-patterns and ux-critique for session UI.
- Respect the medallion layer boundaries in `AGENTS.md`. Never reintroduce legacy analyzer-cache or `public.mechanic_criteria` surfaces.

## Decisions so far

- [Which provider, client and model options fit a tool-using agent loop in Phoenix? (we-c5q.2)](we-c5q.2): Anthropic Messages API over plain Req, a supervised session process streaming to LiveView; prompt caching mandatory (cached session roughly $0.84 Opus, $0.42 Sonnet, $0.03 Haiku); Jev only later, called directly.
- [How can Tools read bronze, silver and gold fast enough over 1GB+ logs? (we-c5q.3)](we-c5q.3): silver/gold answer most question families in milliseconds; everything else is a filtered bronze re-parse of one pull (about 0.2 s with an in-NIF filter, about 1 s without), never a cached parsed pull or Tool-time silver recompute.
- [Which real questions must the first slice answer? (we-c5q.1)](we-c5q.1): 12 questions across wipes, deaths, mechanics, coaching and own play (docs/ai-analysis/question-corpus.md); a third are cross-pull, two need Initiative 7's defensive grain.
- [What starter Tools does the first slice ship? (we-c5q.6)](we-c5q.6): primitives only, one per layer read (list_pulls, pull_summary, deaths, failures, damage_taken, interrupts, log_events); composites are left to emerge through Promotion; raw log_events ships before Initiative 7.
- [What is the contract every Tool follows? (we-c5q.7)](we-c5q.7): WeGoNext.Analysis context, one module per Tool plus a registry; result envelope {data, evidence, truncated, next_cursor} capped near 8 KB; real names; read-only, deterministic, 5 s, errors back to the model; real-log fixture tests.
- [Where does the agent loop run, and are Tools also exposed over MCP? (we-c5q.4)](we-c5q.4): MCP first so Claude Code drives real sessions early; then a GenServer-per-session in-app loop over Req; 40 requests, 10 minutes, cancel.
- [What should each model tier cost, and when does the season policy switch tiers? (we-c5q.5)](we-c5q.5): Opus 5.5 first, fixed per session by operator choice; $5 per session and $50 per night caps; automatic switching stays in the fog.
- [What does the agent know up front when a session starts? (we-c5q.8)](we-c5q.8): one set of analyst instructions in priv/analysis/ (MCP prompt now, system prompt later); a 2-3 KB active-log snapshot; boss plus global Playbooks auto-load, others via Tools.
- [How do answers cite log evidence, and how do we check they are right? (we-c5q.10)](we-c5q.10): every claim cites Tool evidence or is marked inference; a 12-question reference set on the Sept 6 log is rerun after changes; verdicts are structured data.
- [What does an Analysis session record keep so a retro can find promotions? (we-c5q.11)](we-c5q.11): transcript plus server-side Tool-call log in phase 1; an 'analysis' schema kept indefinitely; one JSONL export for retros and training.
- [How are Playbooks stored, scoped and loaded into a session? (we-c5q.9)](we-c5q.9): Markdown in priv/analysis/playbooks/ under git; front-matter scope by boss and question family; created only from approved retros, retired not deleted, version recorded per session.

## Not yet specified

- Phase 2 session screen: its ticket stays open and waits on real phase 1 sessions, then resolves by prototype.

- Auto-run: which log-state changes (new pull, encounter end, import finished) trigger which Tools, and how results reach the session.
- Medallion promotion rung: when an Auto-run is stable enough to become a deterministic silver/gold/document output, and who decides.
- In-app Retro: moving the out-of-app retro into the product (session browser, promotion proposals, approval flow).
- Season policy automation: switching model tiers automatically as Tool coverage grows (depends on the tier policy decision).
- Routed selection (roadmap): a typed-decision router model such as TypeSafe Jev picks the model and reasoning effort per request, and later which Tools to call or Auto-run. Early access since 2026-09-15; vendor-reported pricing and accuracy unverified.
- Evaluation over time: measuring whether promotions actually make sessions cheaper and answers better across a tier.

## Out of scope

- Raider-facing or public-mirror access to Analysis sessions (local operator only).
- Training our own models on past logs and session records (a later effort; this map only keeps the data usable for it, see the session record ticket).
