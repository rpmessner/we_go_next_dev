---
id: we-g18.1
title: "Ruleset status machine and one sync flow"
type: feature
status: closed
priority: 1
parent: we-g18
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-10-31
close_reason: "Merged 0c9a1f4: ruleset lifecycle + sync flow tables (TLA+ models in docs/state-machines/ruleset-*); confirmed demotion bug reproduced by TLC and fixed test-first; sync reports failed stage + committed prefix; rebuild keeps progress. Dev check: two re-syncs keep ruleset 3 active and all 318 Sept 6 facts unchanged. Suite 424/0. Open product questions (kept current behaviour): archived->active reactivation, promote without activate."
---

Rules re-seeding writes status "draft" by default, demoting the active ruleset; transitions are unguarded. See inventory item 1.


## Acceptance
- [ ] TLA+ model + chart of ruleset status and the sync/activate/promote/rebuild flow under docs/state-machines/
- [ ] Ruleset transitions run through a table; illegal ones (archived -> draft, archiving the only active ruleset) are rejected
- [ ] Re-syncing never demotes the active ruleset (confirmed bug), test-first
- [ ] Sync, activate, promote and rebuild behave as one operation with clear partial-failure reporting
- [ ] Dev: syncing twice keeps the ruleset active and Sept 6 failure facts unchanged
