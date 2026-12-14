---
id: we-g3h
title: "Probe: does WoW Forever write a readable combat log?"
type: task
status: open
priority: 1
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: null
close_reason: null
---

Operator can play Forever from Thursday 2026-11-05. In Forever: Advanced Combat Logging on, /combatlog, a dungeon or boss pulls, /combatlog, normal logout. Then check _forever_/Logs for WoWCombatLog*.txt, the COMBAT_LOG_VERSION line, the advanced fields our parser reads, and ENCOUNTER_START/END; import it and note any parser differences. Blocks the Forever end-to-end check of the discovery-to-rules flow.


## Notes
- 2026-10-31 Ryan Messner: Operator decision (2026-10-31): the app watches one folder, and for Forever it will be /mnt/e/World of Warcraft/_forever_/Logs. First probe step: set Settings > Logs Folder Path to that folder (no multi-folder feature).
- 2026-12-13 user: 2026-12-13 rationalization: the Forever client now runs under Proton on this machine; its log folder is ~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Logs (the /mnt/e path above is gone). Checked today: that folder has no WoWCombatLog file yet. Still needs the owner in game with Advanced Combat Logging on.
