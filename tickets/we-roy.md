---
id: we-roy
title: "Resolve combat_log_files paths after logs move to the archive"
type: task
status: closed
priority: 3
parent: null
blocked_by: ["we-ii3"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-29
closed: 2026-12-13
close_reason: "PR 24 merged 2026-12-14 (4b9ab11). Read-only resolver finds moved logs without rewriting recorded paths; the mix task reported Resolved 30/30 combat logs, 0 unresolved against the restored dev database. A real re-import and a live growing log were not verified: filed as a follow-up ticket."
---

## Why
10 of 29 `combat_log_files` paths are stale because logs were moved/renamed into the Warcraft Logs archive (`Archive-WoWCombatLog-*`). Anything that re-reads bronze by byte range (re-import, future Tools) breaks on those rows. Found in we-c5q.3 research.

## Acceptance criteria
- A read-only resolver maps a stale catalog path to its current live/archive file (matching on filename stem + size or header), without rewriting provenance silently.
- The UI or a mix task reports rows it cannot resolve.

## Notes
- 2026-12-13 user: 2026-12-13 rationalization: blocked on we-ii3. After the move to Omarchy every catalogued path is stale, not 10 of 29; decide there whether a restore rewrites paths before building a resolver.
