---
id: we-1xz
title: "Soak under-fill and tank-swap stack checks"
type: feature
status: deferred
priority: 3
parent: null
blocked_by: ["we-sfg.1","we-sja"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: null
close_reason: null
---

Third in the operator-approved library order (foreman, 2026-10-30). Soak under-fill: distinct targets per soak cast in silver.damage_taken_event against the expected soakers; tank-swap thresholds: debuff stack_count in silver.debuff_application. Both need the soak and tank_mechanic criterion types to gain fact semantics. Evidence: docs/research/raid-failure-taxonomy.md.
