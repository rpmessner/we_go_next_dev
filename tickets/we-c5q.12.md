---
id: we-c5q.12
title: "What does the Analysis session screen look like and how does it behave?"
type: decision
status: closed
priority: 2
parent: we-c5q
blocked_by: ["we-c5q.10","we-c5q.11","we-c5q.8","we-xf4.8"]
related: []
supersedes: []
discovered_from: null
labels: ["wayfinder:prototype"]
created: 2026-10-29
closed: 2026-10-30
close_reason: "Resolved: design brief docs/ai-analysis/session-screen-design.md, mockups, TLC-checked statecharts docs/ai-analysis/statecharts/; built as epic we-cqa"
---

## Question

What does the Analysis session UI look like in LiveView?

- Where it lives relative to the encounter detail view, and how the active log/encounter is chosen.
- Streaming answers, visible Tool calls (collapsed by default?), citations, loading/error/cost states.
- Session history and export.

Resolve with a rough prototype the operator reacts to (use ui-patterns for states and copy; ux-critique on the rendered prototype).


## Notes
- 2026-10-29 Ryan Messner: Context (2026-10-29): the agent-runtime decision is MCP first. Decide this ticket for both phases: phase 1 is Claude Code calling our Tools over MCP (Claude Code transcript and project instructions are the session record and context); phase 2 is the in-app LiveView loop.
- 2026-10-29 Ryan Messner: Decision (foreman request, 2026-10-29): prototype after phase 1, not now. This ticket stays open, waiting on phase 1 having real Analysis sessions; prototype from what those show (which Tool calls the operator wants visible, how citations are used, what gets corrected). Wire a blocking dep on the phase 1 build epic once it exists.
- 2026-10-29 Ryan Messner: Now blocked by we-xf4.8 (Sept 6 reference set and baseline run), the point where phase 1 has real Analysis sessions.
