---
title: Mechanic discovery
scope: global
encounter_ids: []
question_families: ["mechanics"]
status: active
---
# Mechanic discovery

Use for questions about uncatalogued damage or new mechanics, including WoW
Forever. Discovery proposes observations; the operator approves catalog changes
in chat. This Playbook is read-only.

1. Establish the session log, boss, gold pull ids and freshness with
   `session_context` and `list_pulls`. State missing/stale projections before
   interpreting candidates. Scope is explicit: selected `pulls`, UTC `night`, or
   the whole session log. Both filters intersect.
2. Call `discovery(pulls?, night?)`. Follow every `next_cursor` with the same
   filters and session until the requested scope is complete. Each row cites a
   pull but repeats scope-wide candidate totals: count those totals once per
   spell, not once per row. Ranking is damage volume, not failure likelihood.
3. For each candidate, present this evidence card:
   - Boss, spell id/name; cited gold pull ids and pull-start timestamps.
   - Scope-wide damage, hits, distinct players, recurrence and killing blows;
     per-pull players hit / roster, hit count and first/last hit milliseconds.
   - Bronze completeness, ST/AOE shares and unknown suffix coverage;
     `targets_per_cast` and `cast_sample` when available. Describe
     `hit_cluster_targets` as same-source/timestamp clusters, not proven casts.
   - Proposed classification from the table below, confidence, supporting
     intent evidence, alternative explanation and the missing discriminating
     evidence. Cite the Tool and pull for each factual claim.
4. Resolve intent only as far as the evidence allows. Use bounded `log_events`
   for the candidate's spell/source/time window, inspect casts, markers and
   roles, and compare like pulls. Cite original timestamps/byte offsets when
   using bronze. Missing bronze or mismatched hit counts leaves suffix shares
   unknown; absent cast matches leaves cast sparsity unknown. ST, AOE, high
   damage, killing blows and sparse targets alone never prove avoidability.

| Proposal | Required distinction |
|---|---|
| avoidable | Sparse impacts AND evidence that those hits should be avoided, rather than assigned targeting, raid pressure, tank duty or soaking. |
| targeted cone | Cast/target marker and impact linkage identifying the aiming player and collateral; damage counts alone cannot assign aim failure. |
| soak | Evidence of intended shared damage/participation; taking the hit is not itself failure. |
| spread | Evidence of separation/placement intent; splash alone does not identify who failed. |
| tank | Evidence of assigned tank damage, combo or swap intent; sparse tank hits are expected duty. |
| healer | Evidence of healing/dispel responsibility; damage volume alone does not prove healer failure. |
| unknown observation | Intent or attribution remains doubtful, including raid-wide pressure without an individual failure rule. |

5. End with candidates and unresolved questions, not new failure claims. Separate
   observed hits from inferred intent. Raid-wide, soak and tank damage never
   become generic avoidable damage. Forever may have no BigWigs data: use cited
   log evidence on its own merits, without borrowing Retail IDs or inventing
   boss-mod corroboration. If it cannot establish intent, stay unknown.
6. Ask which exact candidate/classification the operator approves. On explicit
   chat approval, hand off to the project `add-catalog-mechanic` skill at
   `.agents/skills/add-catalog-mechanic/SKILL.md`. Approval of discovery is not
   approval to invent fact semantics. Soak/spread/tank/healer/unknown can remain
   catalog observations without failure facts. No in-app approval, stored-rule
   queue, automatic catalog edit or sync happens during discovery.
