---
id: we-c5q.5
title: "What should each model tier cost, and when does the season policy switch tiers?"
type: decision
status: closed
priority: 2
parent: we-c5q
blocked_by: ["we-c5q.2"]
related: []
supersedes: []
discovered_from: null
labels: ["wayfinder:grilling"]
created: 2026-10-29
closed: 2026-10-29
close_reason: "Opus 5.5 first tier, fixed per session by operator choice; $5/session and $50/night caps"
---

## Question

What is the model tier policy across a raid season?

- Which models make up the expensive tier (early in a tier, little Tool coverage) and the cheap tier (later, rich Tools and Playbooks).
- What signal moves a boss or question type from one tier to the other (Tool coverage, retro findings, operator choice), and whether the operator can override per session.
- Spend limits per session and per raid night.

The first slice uses one tier; this decision fixes which and leaves room for the rest.


## Notes
- 2026-10-29 Ryan Messner: Operator roadmap input (2026-10-29): consider a typed-decision router (TypeSafe Jev, e.g. OpenRouter's Jev Router) for per-request model and reasoning-effort selection, possibly Tool selection later. Weigh it as a tier-switching mechanism; the first slice still uses one tier.
- 2026-10-29 Ryan Messner: Resolution (grilling via foreman requests, 2026-10-29).
  1. First tier: Opus 5.5 (operator chose it over the recommended Fable 5.1). Cached session about $0.84 per the cost model.
  2. Model fixed per session (switching drops the prompt cache), chosen by the operator with Opus 5.5 as default. Later, retros mark well-covered question families and the app suggests a cheaper tier; automatic routing (e.g. Jev) stays in the fog.
  3. Spend caps: $5 per session, $50 per raid night, warning at 80 percent, computed from API usage, shown live, session stops cleanly at the cap; caps are settings. In the MCP-first phase Claude Code's own plan/billing applies instead.
