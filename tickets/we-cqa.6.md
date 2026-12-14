---
id: we-cqa.6
title: "Tonight break page: pull cards fill in as each pull ends"
type: feature
status: closed
priority: 2
parent: we-cqa
blocked_by: ["we-cqa.12","we-cqa.13","we-g18.7","we-sfg.1"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-11-01
close_reason: "All acceptance met with we-cqa.12/.13: cards fill per pull on a watched log (feature test replays a growing file), resets hidden, stale/failed states, per-boss recurrence from wipe_cause, boss health vs night best, Sept 6 replay (Eternal Venom on all 7 Twin Fangs wipes). Verified on dev with real data."
---

## What to build
The between-pull page the operator asked for: it builds up as each encounter finishes, so repeating mistakes are visible during the runback, with no question asked.

## Interfaces
Consumes: the wipe_cause Tool and gold.fact_wipe_cause from we-sfg.1.


## Acceptance
- [ ] The pull-pipeline transition table (docs/ai-analysis/statecharts/pull-pipeline) exists as data with a pure step; its four rules are property tests
- [ ] On a watched live log, each pull shows in progress, then a card after its checks finish: first death, top killing blow, boss health vs the night best
- [ ] Resets under 10 s never show; a failed step shows its error on the card; a rules change marks cards stale, including checks that finish on old rules
- [ ] Repeating tonight lists killing blows that recur across wipes, from the wipe_cause Tool
- [ ] Replaying the Sept 6 log reproduces the cards (Twin Fangs: Eternal Venom top killing blow on all 7 wipes)
