---
id: we-rk8
title: "Settle the model and table differences the statechart check found"
type: task
status: closed
priority: 3
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: we-cqa.9
labels: []
created: 2026-12-13
closed: 2026-12-13
close_reason: "PR 27 merged 2026-12-14. All six differences settled from the running code: three were model faults (Select during rotation, Directory from idle_off, failed-projection Finish) and are now modelled; idle expiry was unreachable and its table row removed; the two question calling_tool rows are kept as guards with reasons in coverage.md. Watch is now compared both ways (42 states). Coordinator re-ran mix statecharts (exit 0, 11 models) and mix quality (662 tests, 0 failures); a reintroduced disagreement exits 1."
---

## Why
The we-cqa.9 build left existing drift unchanged (PR 23 body): `Watch.tla` and the watch transition table disagree on three transitions, and three defensive rows in the ingest and question tables are not reachable in their models.

## Acceptance
- [ ] For each of the three Watch transitions: say whether the model or the code is right, with evidence from the running code, then change the wrong one. Do not edit a model only to make the check pass
- [ ] For each of the three unreachable defensive rows: either show the event that reaches it and add it to the model, or record why the row stays as a guard
- [ ] `MIX_ENV=test mix statecharts` exits 0 with no recorded exceptions left unexplained; use the check-statecharts skill
