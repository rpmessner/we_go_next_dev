---
id: we-zo6
title: "Run the statechart check in CI"
type: chore
status: in_progress
priority: 3
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: we-cqa.9
labels: []
created: 2026-12-13
closed: null
close_reason: null
---

## Why
we-cqa.9 (PR 23) added one command, `MIX_ENV=test mix statecharts`, that runs TLC on every TLA+ model and compares it with its transition table. It is not in CI, so drift is caught only when someone runs it by hand.

## Acceptance
- [ ] CI runs `MIX_ENV=test mix statecharts` on every pull request, with Java and TLC installed on the runner (pinned version, cached)
- [ ] A pull request with a deliberately broken table row fails that job; shown once, then reverted
- [ ] Blocked on the Watch drift ticket if the check does not exit 0 on main in CI
