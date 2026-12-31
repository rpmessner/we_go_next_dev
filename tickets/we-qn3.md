---
id: we-qn3
title: "A browser feature test fails about one run in four of mix quality"
type: bug
status: open
priority: 3
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: we-zo6
labels: []
created: 2026-12-13
closed: null
close_reason: null
---

## Problem
2026-12-13, wgn-tlaci worktree after merging main at 2201c5e: `mix quality` reported `7 features, 662 tests, 1 failure`. `mix test --failed` then ran one test that logs LiveView mount and update lines to the browser console (a Wallaby feature) and it passed; the next three full runs passed. The failing test name was not captured (output was tailed).

## Acceptance
- [ ] The failing test is identified by running the feature tests repeatedly with the full failure output kept (for example `mix test test/features --repeat-until-failure 30`)
- [ ] The cause is named (a wait that races LiveView, shared state between tests, or a real fault) and fixed at the cause, not by a retry or a sleep
- [ ] 30 consecutive runs of the feature tests pass
