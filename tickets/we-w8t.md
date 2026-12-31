---
id: we-w8t
title: "Lethal hits logged just after ENCOUNTER_END are left out of the pull"
type: task
status: closed
priority: 4
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: we-g3h
labels: []
created: 2026-12-13
closed: 2026-12-13
close_reason: "Measured, no code change. Retail: 27/27 kills log the boss death after ENCOUNTER_END (2-78 ms), 26/27 the killing blow (2-7 ms); most damage left out 0.084% of a pull; 0/52 wipes; nothing after 100 ms. Forever: 1/1, 213 of 2,276 left out. Recommendation: a 100 ms boss-only tail on kills, filed as we-pwg (backlog). Evidence in builds/we-w8t/."
---

## Problem
In the Forever Taragaman kill (we-g3h, 2026-12-13) the killing Earth Shock and the boss UNIT_DIED are logged 2 ms and 10 ms after ENCOUNTER_END, so pull damage totals stop short of the kill. Unknown whether retail logs do the same.

## Acceptance
- [ ] Checked on at least five retail kills and the Forever fixture: how often the lethal hit or boss death falls after ENCOUNTER_END, and by how much
- [ ] A recommendation with the evidence: leave as is, or extend the pull boundary by a small fixed tail; no semantics change in this ticket
