---
id: we-g18.11
title: "Encounter list shows reset pulls as wipes"
type: bug
status: closed
priority: 2
parent: we-g18
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-10-31
close_reason: "Merged: pulls under 10 s are kept out of the encounter list and its counts (regression test first). Dev screenshot after merge: Sept 6 shows 16 encounters, 13 wipes, resets gone. Suite 481/0."
---

Seen on dev after we-g18.8 (2026-10-31): the Sept 6 Sszorak pulls 1 and 2 (0:04 and 0:00) render as WIPE on the encounter list and count toward "15 wipes". The pull pipeline model already treats pulls under 10 s as resets that are never shown as pulls; the encounter list should match (hide them, or show them as resets without counting them as wipes). The old reset grouping was dead and removed in we-g18.4.
