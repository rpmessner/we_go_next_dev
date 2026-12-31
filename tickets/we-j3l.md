---
id: we-j3l
title: "Map WoW Forever class and spec from combatant info"
type: task
status: open
priority: 3
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: we-g3h
labels: []
created: 2026-12-13
closed: null
close_reason: null
---

## Problem
Forever COMBATANT_INFO carries 1489 in the slot where retail carries a spec id (probe 2026-12-13, we-g3h). WowClass returns nil class and nil role for it, so Forever players have no class or role in silver, and anything role-aware (tank/non-tank damage, targeted cone role policy) cannot work on Forever pulls.

## Acceptance
- [ ] What the value means is established from known Forever characters (at least three different classes/specs logged), not inferred from retail
- [ ] Forever players get a class and role in silver.player_info, or the ticket records why the log cannot supply them
- [ ] Retail mapping is unchanged
