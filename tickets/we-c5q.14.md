---
id: we-c5q.14
title: "What wipe conditions and mechanic failures recur across raids, and which can the warehouse detect?"
type: decision
status: closed
priority: 2
parent: we-c5q
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: ["wayfinder:research"]
created: 2026-10-30
closed: 2026-10-30
close_reason: "Taxonomy of 16 failure kinds on research/failure-taxonomy @ c680373; build order is an operator decision"
---

## Question

Across recent raid tiers, what are the recurring wipe conditions and mechanic-failure kinds (avoidable damage, missed interrupts, soaks, spreads/stacks, targeted cones and frontals, dispels, add control, tank swaps, enrage/DPS checks, healing checks), and how does each show up in the combat log so the medallion can detect it?

Operator brief (foreman, 2026-10-30): "do a search for various raids for common wipe conditions and mechanical failures that we can use to build out our library (the actual analysis engine in the medallion tiers doesn't actually do much at this point)".

Output: a taxonomy of failure kinds, each with the combat-log signature that detects it, an example mechanic from at least one recent raid, how WipeFest/WCL/WoWAnalyzer/DBM represent it, and a mapping onto rules.mechanic_criterion types (avoidable, interrupt, targeted_cone, soak, spread, stack, tank_mechanic, healer_mechanic), flagging kinds with no type yet. Local evidence: the WoWAnalyzer checkout (../WoWAnalyzer, AGPL, evidence only) and the DBM source import in docs/OPERATIONS.md.


## Notes
- 2026-10-30 Ryan Messner: Resolved by research: branch research/failure-taxonomy @ c680373 (local, not pushed; its .beads export is stale, never merge that file), docs/research/raid-failure-taxonomy.md. 16 failure kinds (12 player-level, 4 encounter-level: death cascade, enrage, DPS check, healing check). Existing criterion types cover 7 player kinds; only avoidable and targeted_cone have fact semantics. No type yet: dispel, debuff threshold, positional, add control, encounter wipe-cause. Silver gaps: SPELL_DISPEL, taunt/enrage/add-spawn casts, NPC lifetimes, boss HP at pull end, healing/heal-absorb, positions (NIF drops x/y/map/facing). Top 5: wipe cause from first deaths' killing blows (no new silver), avoidable coverage for the current raid, soak under-fill via distinct targets per cast, tank-swap stack thresholds via debuff stack_count, missed interrupts after #61. Coordinator-verified: catalog covers only Season 1 raids (no Sszorak/Twin Fangs/Nymrissa), explaining 0 failure facts on Sept 6; Belo'ren dives 1_241_291/1_241_292 authored :avoidable while BigWigs calls them soaks. Weak spot: WCL/Wipefest pages 403'd, their behaviour from search summaries.
