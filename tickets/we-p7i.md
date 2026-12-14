---
id: we-p7i
title: "Build the combat-log NIF ReleaseSafe on a dirty CPU scheduler"
type: task
status: closed
priority: 2
parent: we-xf4
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-29
closed: 2026-10-29
close_reason: "ReleaseSafe + dirty_cpu (e47b8b1, on main): Twin Fangs parse ~2.9s->~1.2s median, boundary scan ~6.0s->~1.8s, byte-identical results; coordinator gate 280 tests/0 failures, credo clean, build check PASS"
---

## Why
`use Zig` in CombatLogParser builds Debug by default in dev and runs the NIF synchronously, so parsing one large pull blocks a BEAM scheduler for 1-4 s. Measured in docs/research/tool-read-paths.md (research/tool-read-paths branch, we-c5q.3): ReleaseSafe is 2-3x faster.

## Acceptance criteria
- `optimize: :safe` and `concurrency: :dirty_cpu` (or equivalent) on the parse NIFs.
- Before/after timing of the largest real pull recorded; import and silver tests still pass.
