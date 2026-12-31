---
id: we-pwg
title: "Include boss damage and death logged within 100 ms after ENCOUNTER_END on kills"
type: feature
status: deferred
priority: 4
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: we-w8t
labels: []
created: 2026-12-13
closed: null
close_reason: null
---

## Problem
Measured in we-w8t (2026-12-13, builds/we-w8t/report.md): on 27 of 27 retail kills the boss death is logged 2 to 78 ms after ENCOUNTER_END, and on 26 the killing blow is too (2 to 7 ms). The pull's byte range stops at the END line, so that hit and the boss death are left out. On retail the missing damage is at most 0.084% of the pull; on the one Forever kill it was 10% (213 of 2,276). No late boss events on 52 wipes; nothing after 100 ms.

## What to build
Bounded lookahead on kills only: boss damage and boss UNIT_DIED up to 100 ms after END, stopping before the next ENCOUNTER_START, matched to verified boss GUIDs. Recorded end time and fight duration do not change. The bronze resume cursor stays separate from the extra read range.

## Acceptance
- [ ] Taragaman fixture reaches 2,276 damage done; a retail kill with a +78 ms boss death includes it
- [ ] Wipes unchanged; no event from the next pull or from trash is included
- [ ] Live and archive imports give identical results, and a repeated import is stable
- [ ] Covers a split write at end of file, same-timestamp lines, and multi-unit bosses
- [ ] Derivation stamps bumped so old pulls read stale
