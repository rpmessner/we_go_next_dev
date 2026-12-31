---
id: we-ii3
title: "Restore the dev database and combat logs on this machine"
type: task
status: closed
priority: 1
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-13
closed: 2026-12-13
close_reason: "PR 19 merged (docs name the Proton log folders and restore steps). we_go_next_dev restored from the 2026-11-22 dump: coordinator query shows 30 combat_log_files, 505 gold.dim_encounter, 4,504 gold.fact_failure; Sept 6 night, /failures (318 failures, 18 pulls) and Settings folder verified by build screenshots in builds/we-ii3/evidence. Stale /mnt/e catalogue paths remain for we-roy."
---

Found 2026-12-13: after the move to Omarchy this machine has no `we_go_next_dev` database (only a devserve preview and a test database) and no WoWCombatLog or Archive-WoWCombatLog files under the Forever client or the mounted Windows drives. Nothing that needs real data can be verified here: the Sept 6 reference set, catalog checks against real pulls, re-import.

## Acceptance
- [ ] The combat-log archive (the 30 logs the old dev database catalogued, including Sept 6) is on this machine at a known path.
- [ ] `we_go_next_dev` exists, either restored from a dump of the old database or rebuilt by importing the archive, synced and rebuilt.
- [ ] The app at localhost:4000 shows the Sept 6 night with failures.
- [ ] AGENTS.md "Data Sources" and "Quick Reference" name the real log paths (they still say /mnt/g).

## Notes
- Needs the owner to say where the old logs and database live (old WSL disk, Windows drive, backup).
- 2026-12-13 user: 2026-12-13 coordinator: found both on this machine, so no owner input is needed. Database dump: ~/Archive/wsl/pg-dumps/we_go_next_dev.dump (81 MB, taken 2026-11-22; source database was 1447 MB). Logs: ~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_retail_/Logs (6 live WoWCombatLog files) and its warcraftlogsarchive/ folder (138 archive files, including Archive-WoWCombatLog-090626_103607.txt, the Sept 6 night).
