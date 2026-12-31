---
id: we-u3s
title: "Move ticket tracking to docket"
type: chore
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
close_reason: "PR 16 merged by the owner (20dbb4f). docket.toml and tickets/ are on main, .beads is gone, pre-commit runs docket check, AGENTS.md names docket, and the repo is in the owner's docket window config (PR 18 was approved on its Pull requests screen and the merge notice reached this coordinator)."
---

The repo has `tickets/` from an uncommitted foreman adoption but no `docket.toml`, so questions, holds and coordinator wakes do not work here.

## Acceptance
- [ ] `docket.toml` (prefix `we`) is committed; `docket check` passes and `docket question ls` runs.
- [ ] `tickets/` is committed and `.beads/` is removed.
- [ ] The pre-commit hook runs `docket check`.
- [ ] `AGENTS.md` names docket as the tracker.
- [ ] The repo is listed in the owner's docket window config so its go queue wakes the coordinator.
