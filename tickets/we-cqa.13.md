---
id: we-cqa.13
title: "Boss health at pull end: silver projection and Tonight night-best"
type: feature
status: closed
priority: 1
parent: we-cqa
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-01
closed: 2026-11-01
close_reason: "Merged 734ecc2, migration 20261101010000 on dev (backup /tmp/we_go_next_dev-before-we-cqa.13.dump), all 30 logs force-reimported ok: 505 pulls, 0 stale boss-health stamps, 480 with health (rest show unavailable). Dev cards: Sszorak pull 2 61.2% remaining, night best 17.7%; kills show Killed. Raw-log oracle matched every unit on all 18 Sept 6 pulls in the build."
---

Operator decision (2026-11-01, foreman): "Build it now: new projection ticket blocks closing we-cqa.6". Tonight cards show "Boss health unavailable" because the warehouse has no boss-health data.

Evidence available: on SPELL_DAMAGE/SPELL_PERIODIC_DAMAGE/RANGE_DAMAGE the 19-field advanced block describes the TARGET (current hp, max hp); on SWING_DAMAGE it describes the source (AGENTS.md, verified on 12.x). So player damage into a boss carries the boss's hp/maxhp.

Acceptance:
- [ ] A pull-grain silver projection (not event grain) stores, per boss unit, max hp, last observed hp and when it was last observed, with a derivation stamp so freshness marks old pulls stale until reimport. Default boss rule unless evidence says otherwise: the hostile NPCs whose max hp is at least half the largest max hp observed in the pull; encounter health = sum(last hp) / sum(max hp). Multi-boss encounters (Twin Fangs) must be covered by a real-log test; document the rule and its limits.
- [ ] Kills show 0%; logs without advanced logging, or pulls with no boss observation, show the existing unavailable state, never a guess.
- [ ] Tonight card shows remaining boss health and the night best (lowest remaining across earlier and later wipes of the same encounter and difficulty), marking the best pull.
- [ ] Sept 6 replay check: boss health per pull matches an independent read of the raw log (script oracle) for at least the Twin Fangs and Sszorak wipes.
- [ ] Coordinator: dev migration + force reimport; cards show health on the Sept 6 log.
