---
id: we-g18.10
title: "Collapse rulesets into one live mechanics catalog"
type: feature
status: closed
priority: 1
parent: we-g18
blocked_by: ["we-g18.6"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-10-31
close_reason: "Merged eab11d6: one live catalog synced into gold.dim_mechanic_criterion; rules tables dropped; valid_from/valid_until per mechanic; rebuilt_at UTC fix. Dev: backup taken, migrated, synced 32 mechanics + rebuilt 452 encounters; Sept 6 failure facts identical before/after (318 rows, 1,634 hits, digest 62bed991...)."
---

Operator decision (foreman, 2026-10-31): the ruleset/promotion model is obsolete; there should be one ruleset representing the latest live version. Mechanics changing for logs after a date is rare (about two bosses in three expansions), so handle it with optional per-mechanic effective dates in the code catalog instead of rulesets. Supersedes the two policy questions from we-g18.1 (archived reactivation, draft promotion). Starts after we-g18.6 merges because freshness reads failure readiness.


## Acceptance
- [ ] Sync writes the code catalog straight into gold.dim_mechanic_criterion (the fact key table); no ruleset, activation or promotion step remains
- [ ] Mechanics removed from code become inactive on sync; criterion_key keeps existing facts attached
- [ ] A mechanic can carry optional valid_from / valid_until in code; the fact builder applies it by pull start time; a test pins a date-scoped change
- [ ] rules.ruleset (and rules.mechanic_criterion unless a reader proves it is needed) dropped by migration after callers move; the ruleset lifecycle table from we-g18.1 shrinks to sync -> rebuild, its TLA+ model and chart updated
- [ ] mix we_go_next.sync_raid_rules keeps working as the one operator command; Sept 6 failure facts unchanged on dev (318 rows / 1,634 hits)

## Notes
- 2026-10-31 Ryan Messner: Operator confirmed (foreman, 2026-10-31): 'Yes, that shape' — one live catalog synced from code straight into gold.dim_mechanic_criterion, optional per-mechanic valid_from/valid_until, drop rules.ruleset and the promote step (rules.mechanic_criterion goes too unless a reader proves it is needed).
