---
id: we-xf4.3
title: "Damage taken and interrupts Tools"
type: task
status: closed
priority: 2
parent: we-xf4
blocked_by: ["we-xf4.1"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-29
closed: 2026-10-29
close_reason: "damage_taken + interrupts (we-23 caveat) committed abd294a and merged to main; coordinator gate 313 tests/0 failures, credo clean; largest real pull pages <= 8,176 bytes. Forced: we-xf4.1 is open only for the operator live check, its code is merged."
---

## What to build
The remaining silver-read primitives (spec decision 2, builder-check caveat). Interrupt silver stays as is; we-23 owns fixing it.

## Interfaces
Consumes: Tool behaviour, registry, envelope and session id from the tracer ticket.


## Acceptance
- [ ] damage_taken(pulls, spell?, player?) returns silver player x spell hit counts and amounts
- [ ] interrupts(pulls) returns kickable casts, kicks and misses; its description and every result carry the we-23 caveat telling the agent to verify with log_events
- [ ] Envelope, evidence and cap hold on the largest real pull
- [ ] DataCase tests over real-log fixture slices plus schema tests
