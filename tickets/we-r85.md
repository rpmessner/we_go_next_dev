---
id: we-r85
title: "Raid sync must retire mechanics that are no longer in the catalog"
type: bug
status: closed
priority: 1
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-10-30
close_reason: "Committed 050523c + e2fe6af: raid sync retires catalog-absent rules in the same transaction; promotion carries it to gold; rebuild drops the facts. Test-first (retire-on-sync test red then green); full suite 417/0; dev verified: Belo'ren 77 -> 0 rows with no manual step, Sept 6 unchanged 318/1634, sync reports 32/32 failure-ready."
---

Rules sync is additive: a mechanic retyped or removed in the code-defined catalog keeps its old rule active, so its failure facts survive sync + rebuild. Found by we-sja: Belo'ren's Dives retyped from avoidable to soak would still leave 77 false failure rows (119 blamed hits) on dev, and the build proposed retiring them by hand, which violates the AGENTS.md rule that ruleset/promotion plumbing stays hidden behind sync/rebuild. Fix: a raid sync makes the ruleset match the catalog (criteria absent from the catalog payload become inactive), promotion carries that to gold, and rebuild drops their facts. Done when: syncing after the Belo'ren change removes those 77 rows on dev with no manual step, and a test pins retire-on-sync.
