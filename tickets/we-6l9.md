---
id: we-6l9
title: "Feign Death is counted as a death in silver.death"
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
close_reason: "Committed 580ad18, merged to main (04f6470). Parser emits unconscious_on_death; silver skips feigns and prunes on reprojection; new silver death stamp (v2) with stale reporting. Dev log 30 reimported: deaths equal WCL report aW7mTPNrXwLcM2DR player-for-player on all 16 shared pulls (313 = 313; was 322); pull 440 first death Kahnu 155.271s; all pulls stamped v2. Tests: builder full suite 399/0 failures; coordinator feign+analysis 71/0; mix credo clean. Reference re-versioning tracked on we-xf4.8."
---

UNIT_DIED carries a trailing unconsciousOnDeath flag. Feign Death logs UNIT_DIED with flag 1; real deaths log 0. Nothing in the Zig parser or the silver projector reads it, so every hunter feign becomes a silver.death row.

Evidence (Sept 6 log, combat_log_files id 30): only Mädz (BM hunter) ever logs flag 1, 10 times; every other player's UNIT_DIED lines carry 0. On Sszorak pull 5 (gold 440), Mädz's 0:20.5 and 1:32 "deaths" are flag-1 feigns (Mädz keeps casting afterwards, with no resurrection); the real death is 2:51. The real first death on that pull is Kahnu at 2:35 (Mutilate).

Found by the Analysis layer: the Opus 5.5 baseline run (we-xf4.8) inferred Feign Death on Q1/Q4 from post-death casts and the judge flagged it. The live Q1 session and the Q1/Q4 reference answers both named the feign as the first death.

Impact: death counts, first-death and death-recap read models, survival/defensive analysis (Q5/Q6/Q10), and Analysis Tools `deaths` / `log_events` consumers.

Done when: the parser emits the flag, silver excludes flagged rows from deaths (or marks them), the death derivation stamp is bumped, the Sept 6 log rebuilds with Mädz's pull-440 deaths reduced from 3 to 1, and a real-log test covers a feign line. Then re-version reference answers Q1/Q2/Q3/Q4/Q5/Q6/Q10 against the rebuilt silver. Medallion change: ask-first under the phase 1 spec.


## Notes
- 2026-10-30 Ryan Messner: WCL cross-check (report aW7mTPNrXwLcM2DR, v1 deaths tables, 2026-10-30): on all 16 pulls WCL shares with us (it drops the 5.0s/0.0s Sszorak resets 436/437) our silver.death matches WCL player-for-player except Mädz: +1 on 439, 442, 443, 444; +2 on 440, 441; plus 1 on reset 436 (9 boss-pull feigns; the 10th flag-1 line is trash). Totals 322 ours vs 313 WCL. Post-fix target: silver.death equals WCL on all 16 shared pulls (313), Mädz 1 death on 440 at 171.398s (Tempest), first death on 440 Kahnu 155.271s (Mutilate). Gold 440 = WCL fight 13 (Sszorak #3).
