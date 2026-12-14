---
id: we-sja
title: "Verify Belo'ren Light/Void Dive classification (soak vs avoidable)"
type: bug
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-10-30
close_reason: "Committed c8edd7c (merged 8e2c077): Dives retyped to soak from 6 real Heroic pulls (all hits AOE on 6-9 players; BigWigs 'Soaks'). Dev after sync+rebuild: Belo'ren false failures 77 rows/119 hits -> 0."
---

march_on_quel_danas.ex authors the Dives (1_241_291, 1_241_292, 1_241_340 family) as :avoidable damage_taken, but BigWigs labels them soaks. If they are soaks, every soaker becomes a false avoidable failure. Check hit patterns on a real log (distinct targets per cast, ST/AOE suffix) before these criteria emit facts. Evidence: we-c5q.14 research.
