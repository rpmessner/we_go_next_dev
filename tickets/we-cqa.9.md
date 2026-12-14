---
id: we-cqa.9
title: "Keep the statechart models in step with the code"
type: task
status: open
priority: 3
parent: we-cqa
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: null
close_reason: null
---

## What to build
A guard so a change to a state table re-checks its TLA+ model. The models in docs/ai-analysis/statecharts/ found five bugs before any code existed; this keeps that check alive after implementation. /create-formal-verification-skill is user-invoked.


## Acceptance
- [ ] The operator runs /create-formal-verification-skill over the three implemented machines; the generated project skill checks each TLA+ model against its transition table and catches a deliberately broken row
- [ ] The skill records which modules each model covers and the commit it was last confirmed at

## Notes
- 2026-10-31 Ryan Messner: Widened (2026-10-31): the formal-verification guard covers every machine with a TLA+ model from epic we-g18 (ruleset, ingest, watch, question runner) as well as the phase 2 ones.
- 2026-10-31 Ryan Messner: Widened (2026-10-31): the formal-verification guard covers every machine with a TLA+ model from epic we-g18 (ruleset, ingest, watch, question runner) as well as the phase 2 ones.
- 2026-12-13 user: 2026-12-13 rationalization: all seven blockers are closed and were removed. This is the last open ticket in we-cqa. First acceptance line is an owner step: /create-formal-verification-skill is user-invoked.
