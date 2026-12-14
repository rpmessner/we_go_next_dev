---
id: we-x0h
title: "wipe_cause: report no common blow when deciding killing blows don't repeat"
type: bug
status: closed
priority: 3
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-11-01
close_reason: "Merged 7c87e43. On dev, Sszorak pull 5 (gold 440) has three different deciding blows (Mutilate, Tempest, Fel Armor) and most_common now returns nil instead of Fel Armor. Repeated blows still rank by death count with spell-id tie break (unit test). Contract updated in Tool description and tracer-contracts.md. Suite 497/0, credo clean."
---

On Sszorak pull 5 (gold 440) the three deciding deaths have three different killing blows, each counted once, and most_common_deciding_killing_blow breaks the tie by spell id, naming Felthuzad's own Fel Armor (387846). A count-1 "most common" is noise, and on the break page's "repeating tonight" it would mislead. Return no most-common blow (or an explicit "no repeat") unless a blow occurs at least twice across the requested scope; bump the Tool's documented contract. Found during we-sfg.1 dev verification.
