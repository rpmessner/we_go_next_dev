---
id: we-c5q.11
title: "What does an Analysis session record keep so a retro can find promotions?"
type: decision
status: closed
priority: 2
parent: we-c5q
blocked_by: ["we-c5q.4","we-c5q.7"]
related: []
supersedes: []
discovered_from: null
labels: ["wayfinder:grilling"]
created: 2026-10-29
closed: 2026-10-29
close_reason: "Transcript + server-side Tool-call log now; 'analysis' schema kept indefinitely; one JSONL export for retros and training"
---

## Question

What is recorded per Analysis session?

- Messages, every Tool call with inputs, outputs (or a reference to them), timings, tokens and cost, model and Playbooks used, and the log/encounter context.
- Export format that Claude Code can read for out-of-app retros (like `/retro` reads transcripts), and the retention policy.
- What lets a retro spot repeated operations: e.g. sequences of Tool calls that recur across sessions for the same question family.


## Notes
- 2026-10-29 Ryan Messner: Operator roadmap input (2026-10-29): we will eventually train our own models on past logs and sessions. Keep session records usable as training/distillation data: full inputs and Tool calls, model used, and the operator's verdict or correction on each answer (the label). Retention should not discard them by default.
- 2026-10-29 Ryan Messner: Context (2026-10-29): the agent-runtime decision is MCP first. Decide this ticket for both phases: phase 1 is Claude Code calling our Tools over MCP (Claude Code transcript and project instructions are the session record and context); phase 2 is the in-app LiveView loop.
- 2026-10-29 Ryan Messner: Resolution (grilling via foreman requests, 2026-10-29); all recommendations accepted.
  1. Phase 1 record = Claude Code transcript + server-side log of every Tool call (session id, Tool, args, result size, timing, truncation, errors).
  2. New 'analysis' Postgres schema, separate from bronze/silver/gold/rules: sessions (model, Playbooks, log/encounter context, tokens, cost, limits hit), messages, Tool calls with full results (each capped near 8 KB by the contract), verdicts. Phase 1 fills Tool calls and verdicts; phase 2 fills all. Kept indefinitely (training/distillation data).
  3. One JSONL export shape for both phases via a mix task (phase 1 joins the transcript with the Tool-call log); one retro procedure reads both, and it is the training-data format.
