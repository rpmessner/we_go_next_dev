---
id: we-1xz
title: "Soak under-fill and tank-swap stack checks"
type: feature
status: deferred
priority: 3
parent: we-i4
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: null
close_reason: null
---

Third in the operator-approved library order (foreman, 2026-10-30). Soak under-fill: distinct targets per soak cast in silver.damage_taken_event against the expected soakers; tank-swap thresholds: debuff stack_count in silver.debuff_application. Both need the soak and tank_mechanic criterion types to gain fact semantics. Evidence: docs/research/raid-failure-taxonomy.md.

## Notes
- 2026-12-13 user: 2026-12-13 rationalization: moved under we-i4 (fact semantics); both blockers (we-sfg.1, we-sja) are closed and were removed. Still deferred by the operator's library order; un-defer when soak and tank-swap fact semantics are wanted.
