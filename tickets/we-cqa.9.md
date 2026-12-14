---
id: we-cqa.9
title: "Keep the statechart models in step with the code"
type: task
status: open
priority: 3
parent: we-cqa
blocked_by: ["we-cqa.1","we-cqa.5","we-cqa.6","we-g18.1","we-g18.3","we-g18.5","we-g18.7"]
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
