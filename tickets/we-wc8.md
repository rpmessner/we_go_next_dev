---
id: we-wc8
title: "CI fails on main: Codex adapter tests need the codex CLI, which the runner lacks"
type: bug
status: closed
priority: 0
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-13
closed: 2026-12-13
close_reason: "PR 17 merged by the owner on GitHub (5fd5550). Quality check passed on it and on every PR since (633 tests, 0 failures)."
---

Since 43c10e7 (we-cqa.10) seven tests launch the real codex CLI against an offline stub. The GitHub runner has no codex, so `mix quality` fails on main and on every pull request (run 49188091373: 633 tests, 7 failures, all `Codex exited without a completed answer`).

## Acceptance
- [ ] The CI workflow installs a pinned codex CLI before the quality gate.
- [ ] The Quality check passes on the pull request that adds it.
