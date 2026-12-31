---
id: we-cqa.9
title: "Keep the statechart models in step with the code"
type: task
status: closed
priority: 3
parent: we-cqa
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-12-13
close_reason: "PR 23 merged 2026-12-14 (3ab3c38). One command (MIX_ENV=test mix statecharts) runs TLC on every model and compares it with its transition table; exits 1 on a redirected table row, a removed model transition and a broken invariant (each planted and reverted). check-statecharts skill records module coverage. Not in CI yet and existing Watch drift left unchanged: filed as follow-up tickets."
---

## What to build
A guard so a change to a state table re-checks its TLA+ model. The models found five bugs before any code existed; this keeps that check alive after implementation. Covers every machine with a TLA+ model: the phase 2 ones in docs/ai-analysis/statecharts/ (app flow, pull pipeline, question lifecycle) and those in docs/state-machines/ from epic we-g18 (ruleset, ingest, watch, question runner and the rest listed in its inventory).

## Acceptance
- [ ] A project skill under .agents/skills/ (linked from .claude/skills/ like the existing two), written by a build, runs TLC on each model and compares the model's transitions with the implemented transition table; it fails on a deliberately broken table row and on a deliberately broken model, shown for at least one machine of each family
- [ ] The skill records which modules each model covers and the commit it was last confirmed at
- [ ] One command runs the whole check and exits nonzero on any mismatch, so it can be a gate

## Notes
- 2026-10-31 Ryan Messner: Widened (2026-10-31): the formal-verification guard covers every machine with a TLA+ model from epic we-g18 (ruleset, ingest, watch, question runner) as well as the phase 2 ones.
- 2026-12-13 coordinator: all seven blockers were closed and removed. Owner decision (question we-q-7d0e635eabea12f2, 2026-12-13): a build writes the skill and check by hand; the original first line (the operator runs /create-formal-verification-skill) is replaced by the first line above.
