---
id: we-g18.12
title: "Settings 'Last Loaded Log' disagrees with the displayed log"
type: bug
status: closed
priority: 3
parent: we-g18
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-10-31
close_reason: "Merged: Settings shows Displayed Log and Watched Log from FileWatcher; the encounter list's default log is registered as the displayed log. Verified on dev after restart: after loading /, Settings shows Displayed Log Archive-WoWCombatLog-090626_103607.txt, Watched Log None. Suite 483/0."
---

Seen on dev after we-g18.8 (2026-10-31): the encounter list shows Archive-WoWCombatLog-090626 (Sept 6) while Settings' Current Configuration says Last Loaded Log: WoWCombatLog-081926_205942.txt (Aug 19, pre-archive filename). Settings likely reads a stored last-loaded field instead of FileWatcher's displayed log from we-g18.7. Make it read the displayed log, or remove the stale field.


## Notes
- 2026-10-31 Ryan Messner: Coordinator dev check after merge (2026-10-31): Settings now shows 'Displayed Log: None' while the encounter list shows Archive-WoWCombatLog-090626 on a fresh browser load. The encounter list's default log selection (newest imported, when no filter is chosen) never goes through FileWatcher.display/1, so the two still disagree. Reopened for a follow-up in the same worktree.
