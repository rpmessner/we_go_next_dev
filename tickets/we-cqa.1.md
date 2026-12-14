---
id: we-cqa.1
title: "Agent loop: one question runs headless in the app"
type: feature
status: closed
priority: 2
parent: we-cqa
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-10-31
close_reason: "Merged 6e1a942. Live run 2026-10-31: Q1 on Sept 6 answered correctly (Kahnu 2:35 Mutilate), 10 model requests, 9 Tool calls incl. wipe_cause, ~$0.40 with caching (vs $4.20 Claude Code baseline); export matched all calls. Recorded in docs/ai-analysis/agent-loop.md."
---

## What to build
The riskiest piece first: the in-app agent loop, without UI. Asking a question starts a process that runs the question-lifecycle machine, calls the model, runs the Tools it asks for, records everything, and ends with an answer.

## Interfaces
Produces: the question process API (start a question with scope and text, send events such as cancel or continue, subscribe to progress), the question table, and the messages table. Consumed by every later phase 2 ticket.


## Acceptance
- [ ] The question-lifecycle transition table (all states and events from docs/ai-analysis/statecharts/question-lifecycle) exists as data with a pure step; its five rules are property tests over random event sequences
- [ ] A supervised process per running question drives the loop: Messages API over Req with prompt caching, Tool calls through the existing registry and executor, each recorded in analysis.tool_calls
- [ ] Messages are stored (new analysis messages table) and mix wgn.export_analysis exports an in-app session in the same JSONL shape as phase 1
- [ ] A mix task asks Q1 about Sept 6 Sszorak pull 5 and prints a cited answer (one paid call, recorded)
- [ ] API key read from the environment; never in tracked files; tests use a stubbed API
- [ ] Gates: mix test, mix credo, mix format, zero warnings
