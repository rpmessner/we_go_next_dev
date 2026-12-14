---
id: we-g18.6
title: "One freshness classifier and a failure stamp per pull"
type: feature
status: closed
priority: 2
parent: we-g18
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-10-31
close_reason: "Merged d46d6c0: one Freshness classifier for documents/Analysis/wipe_cause/failure readiness (625 stamp combos checked); failure_derivation_version per pull; partial-rebuild marker + single transaction (TLA+ legacy ordering broke both rules). Dev: all Sept 6 pulls stamped v3, facts unchanged 318/1634. Suite 454/0."
---

Inventory item 7.


## Acceptance
- [ ] One pure classifier for document, silver death, failure and wipe-cause freshness, used by every caller
- [ ] A per-pull failure derivation stamp so stale failures are detectable with zero fact rows
- [ ] Rebuild steps are consistent: facts and document never disagree after a partial failure
