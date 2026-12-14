---
id: we-cqa.11
title: "Killing blow: pick the lethal hit, not a self-tick that lands after it"
type: bug
status: closed
priority: 1
parent: we-cqa
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-01
closed: 2026-11-01
close_reason: "Merged a7c234d. Rule: newest positive-overkill hit not dealt by the dying player, then newest non-self, then newest (coordinator changed it from 'oldest overkill' after dev recaps showed positive overkill repeating while alive and on Fel Armor self-ticks; 4 deaths would have kept Fel Armor). Dev force-reimport of 30 logs (backup /tmp/we_go_next_dev-before-we-cqa.11.dump): Fel Armor killing blows 32 -> 0, self killing blows 86 -> 3; Fel Armor gone from Tonight's repeating list on Sept 6; Sept 6 failure facts unchanged (318 rows, 1,634 hits). Reimport also projected 34 previously missing pulls in 6 logs (no duplicates). Not reimported: log 16 (we-ftc crash) and log 24 (missing live file, fingerprint bug), filed separately."
---

Found while checking the merged Tonight page on dev (2026-10-31). "Repeating tonight" listed Fel Armor (387846) as a killing blow on 8 wipes. silver.death rows show the warlock's own Fel Armor self-tick (~120 damage, source = target) landing 1-13 ms after the real lethal hit (e.g. 1246653 for 24,568 with 32,168 overkill). The killing blow is taken as the newest recap event (DeathAnalyzer.find_killing_blow, List.first(recap)), so a trailing self-tick wins. This skews silver.death killing_blow_spell_id/source, gold.fact_wipe_cause, the deaths and wipe_cause Tools, Tonight cards and recurrence.

Acceptance:
- [ ] The killing blow is the first hit with overkill > 0 in the recap (oldest to newest); with no overkill hit, the newest damage not dealt by the dying player to themself, else the newest event. Unit tests cover the Fel Armor shape (trailing self-tick with and without overkill).
- [ ] Silver death derivation version bumped so freshness marks old rows stale; wipe-cause derivation follows if it depends on it.
- [ ] Coordinator rebuild on dev: zero deaths with killing_blow_spell_id 387846 where an earlier overkill hit exists; Fel Armor drops out of Tonight's repeating list for the Sept 6 log; before/after counts recorded.


## Notes
- 2026-11-01 Ryan Messner: Correction to close reason: the log 16 crash is filed as we-kbn (not 'we-ftc'); the log 24 fingerprint bug is we-dla.
