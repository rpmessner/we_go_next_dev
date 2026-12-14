---
id: we-u3s
title: "Move ticket tracking to docket"
type: chore
status: in_progress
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

The repo has `tickets/` from an uncommitted foreman adoption but no `docket.toml`, so questions, holds and coordinator wakes do not work here.

## Acceptance
- [ ] `docket.toml` (prefix `we`) is committed; `docket check` passes and `docket question ls` runs.
- [ ] `tickets/` is committed and `.beads/` is removed.
- [ ] The pre-commit hook runs `docket check`.
- [ ] `AGENTS.md` names docket as the tracker.
- [ ] The repo is listed in the owner's docket window config so its go queue wakes the coordinator.
