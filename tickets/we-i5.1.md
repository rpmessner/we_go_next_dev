---
id: we-i5.1
title: "Encounter document: finish the observed-mechanic and damage-taken rows"
type: task
status: closed
priority: 3
parent: we-i5
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-13
closed: 2026-12-13
close_reason: "PR 20 merged. Encounter document schema 3: top three affected players per spell, missing catalog evidence, classified damage rows with muted background damage; coordinator re-ran mix quality (640 tests, 0 failures) and reviewed diff and screenshots. Stored documents read stale until mix wgn.rebuild_documents."
---

Residue of we-27 and we-28, whose main scope was delivered by other work (death rows with killing blow, recap window and survival context; observed mechanics with affected players, counts, damage, evidence family and classification).

## Acceptance
- [ ] Each observed-mechanic row in the encounter document lists its top affected players (name, hits or applications, damage).
- [ ] A catalog mechanic expected for the boss but absent from the pull is reported as missing evidence (the Void Fall case), not silently omitted.
- [ ] Damage-taken spell rows carry the catalog classification, so unavoidable or background damage (the Dark Upheaval case) can be de-emphasized in the detail UI.
- [ ] A real-encounter fixture test asserts each of the three.
