---
id: we-c5q.4
title: "Where does the agent loop run, and are Tools also exposed over MCP?"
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
close_reason: "MCP endpoint over the Tools first (Claude Code as chat), then in-app GenServer-per-session loop over Req; 40 requests / 10 min / cancel"
---

## Question

How is the in-app agent loop built and hosted?

- In-app loop in Phoenix (process per Analysis session, provider client, streaming to LiveView, Tool execution in-process).
- Whether the same Tools are also exposed over MCP so Claude Code can call them during development and retros, and whether that comes first as the cheapest way to try Tools before the in-app UI exists.
- Failure, cancellation, and limits per session (turns, tokens, spend).

Decide using the provider/client research.


## Notes
- 2026-10-29 Ryan Messner: Resolution (grilling via foreman requests, 2026-10-29); all three recommendations accepted.
  1. In-app loop: one GenServer per Analysis session under a DynamicSupervisor, Anthropic Messages API over plain Req with a small SSE parser, text streamed to LiveView over PubSub, Tool calls under Task.Supervisor with the contract's timeout.
  2. MCP first. A dev-only MCP endpoint exposes the same Tool modules so real sessions run from Claude Code before any session UI exists; Claude Code transcripts serve as the first session records and /retro-style reviews read them. The in-app loop follows with the Tools already proven.
  3. Limits per session: 40 model requests, 10 minutes wall clock, operator cancel that stops the turn and keeps the record.
