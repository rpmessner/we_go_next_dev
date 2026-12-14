---
id: we-xf4.7
title: "Verdicts and session export"
type: task
status: closed
priority: 2
parent: we-xf4
blocked_by: ["we-xf4.1"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-29
closed: 2026-10-29
close_reason: "record_verdict + mix wgn.export_analysis committed 8d68521, merged to main with playbooks/startup; coordinator gate 378 tests/0 failures, credo clean; dev DB migrated. Forced: we-xf4.1 open only for operator live check."
---

## What to build
The retro and training data path for phase 1 (spec decisions 12, 13, 14).

## Interfaces
Consumes: analysis schema, session id and Tool-call rows from the tracer ticket. Produces: the session JSONL format that phase 2 and retros reuse.


## Acceptance
- [ ] record_verdict stores a structured verdict (correct / partly / wrong + correction text) linked to the analysis session and the answer it judges
- [ ] The analyst instructions tell the agent to call record_verdict whenever the operator judges an answer
- [ ] A mix task exports a session (or a night of sessions) as JSONL in the phase-2-compatible shape: messages from the Claude Code transcript joined with server-side Tool-call rows by session id, Tool name, args and order, plus verdicts and context
- [ ] Unmatched transcript calls or server rows are reported, not silently dropped
