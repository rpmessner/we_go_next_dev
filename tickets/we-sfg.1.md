---
id: we-sfg.1
title: "promote-analysis skill, proven on the wipe-cause fact"
type: feature
status: closed
priority: 2
parent: we-sfg
blocked_by: ["we-sk0"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-10-30
close_reason: "Merged ac54151. Dev: migrated, rebuilt; 31 wipe-cause rows on Sept 6, pull 440 = Kahnu/Mädz/Felthuzad as specced; WCL compare only pull 451's 3 documented Eternal Venom id diffs; built-in answers with 0 model calls. Rerun Q1/Q4: both judged correct, $1.37/35 calls and $0.63/21 calls vs $4.20/74 and $1.16/38 (partly) before; each called wipe_cause once (attribution caveated in the index). promote-analysis skill shipped."
---

Write the project-local promote-analysis skill (writing-for-agents) and prove it by running it once on the first promotion: the wipe-cause fact (the first deaths of a pull and their killing blows, the AI's own Q1/Q4 method; top of the failure taxonomy's build list; needs no new silver).

Needs a tight-spec before building: gold output shape and grain, derivation stamp, how "wipe cause" is decided (first N deaths? deaths before the wipe call?), the four verification checks wired as tests, and how the built-in question is registered as deterministic. Evidence: docs/research/raid-failure-taxonomy.md, docs/ai-analysis/reference-set (Q1, Q4), WCL report aW7mTPNrXwLcM2DR.


## Notes
- 2026-10-30 Ryan Messner: Spec approved (foreman 2026-10-30): docs/specs/promotion-wipe-cause.md. First 3 player deaths before a 30 s wipe cutoff; gold.fact_wipe_cause; deterministic wipe_cause Tool bound to the built-in 'Why did this pull wipe?'; four verification checks; baseline Q1+Q4 rerun. Starts after we-sk0 merges.
