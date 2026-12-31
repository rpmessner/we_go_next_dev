---
id: we-g3h
title: "Probe: does WoW Forever write a readable combat log?"
type: task
status: closed
priority: 1
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-12-13
close_reason: "PR 22 merged. A real Forever log (build 1.60.1, log version 22, project 18) imports through the unchanged parser and importer: one Taragaman the Hungerer kill, roster, damage rows; fixture and tests added, Forever catalog info updated. Follow-ups filed: we-j3l (class/spec mapping), we-w8t (lethal hits after ENCOUNTER_END), we-293 (id-dependent test). Not covered: multi-player pulls, player deaths, pet ownership."
---

Operator can play Forever from Thursday 2026-11-05. In Forever: Advanced Combat Logging on, /combatlog, a dungeon or boss pulls, /combatlog, normal logout. Then check _forever_/Logs for WoWCombatLog*.txt, the COMBAT_LOG_VERSION line, the advanced fields our parser reads, and ENCOUNTER_START/END; import it and note any parser differences. Blocks the Forever end-to-end check of the discovery-to-rules flow.


## Notes
- 2026-10-31 Ryan Messner: Operator decision (2026-10-31): the app watches one folder, and for Forever it will be /mnt/e/World of Warcraft/_forever_/Logs. First probe step: set Settings > Logs Folder Path to that folder (no multi-folder feature).
- 2026-12-13 user: 2026-12-13 rationalization: the Forever client now runs under Proton on this machine; its log folder is ~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Logs (the /mnt/e path above is gone). Checked today: that folder has no WoWCombatLog file yet. Still needs the owner in game with Advanced Combat Logging on.
- 2026-12-13 user: 2026-12-13 22:05 coordinator: owner reports trash pulled in RFC with /combatlog. Checked the Forever Logs folder while Wow.exe was still running: no WoWCombatLog file; Config.wtf (last written 21:15) has no advancedCombatLogging line. Inconclusive until the client has exited: retail creates the file as soon as logging starts, so either Forever does not write one, logging was not on, or it only appears at exit.
- 2026-12-13 user: 2026-12-13 22:10 coordinator, partial probe result. Forever DOES write a readable log: _forever_/Logs/WoWCombatLog-121326_220536.txt (244 lines, Ragefire Chasm trash). Header: COMBAT_LOG_VERSION,22,ADVANCED_LOG_ENABLED,1,BUILD_VERSION,1.60.1,PROJECT_ID,18 (retail today: version 22, build 12.1.5, PROJECT_ID 1). Same log version as retail; SPELL_DAMAGE and SWING_DAMAGE carry the advanced block in the retail shape; ZONE_CHANGE present. Events seen: SWING_DAMAGE(_LANDED), SPELL_DAMAGE, SPELL_CAST_SUCCESS/FAILED, SPELL_AURA_*, SPELL_PERIODIC_DAMAGE, UNIT_DIED, PARTY_KILL, SWING_MISSED. Not yet seen, because no boss was pulled: ENCOUNTER_START/END and COMBATANT_INFO. The file appeared only on the second /combatlog (the first toggle evidently turned logging off or was not on). Remaining: a boss pull, then import and note parser differences.
