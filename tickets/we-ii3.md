---
id: we-ii3
title: "Restore the dev database and combat logs on this machine"
type: task
status: open
priority: 1
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-13
closed: null
close_reason: null
---

Found 2026-12-13: after the move to Omarchy this machine has no `we_go_next_dev` database (only a devserve preview and a test database) and no WoWCombatLog or Archive-WoWCombatLog files under the Forever client or the mounted Windows drives. Nothing that needs real data can be verified here: the Sept 6 reference set, catalog checks against real pulls, re-import.

## Acceptance
- [ ] The combat-log archive (the 30 logs the old dev database catalogued, including Sept 6) is on this machine at a known path.
- [ ] `we_go_next_dev` exists, either restored from a dump of the old database or rebuilt by importing the archive, synced and rebuilt.
- [ ] The app at localhost:4000 shows the Sept 6 night with failures.
- [ ] AGENTS.md "Data Sources" and "Quick Reference" name the real log paths (they still say /mnt/g).

## Notes
- Needs the owner to say where the old logs and database live (old WSL disk, Windows drive, backup).
