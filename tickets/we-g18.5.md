---
id: we-g18.5
title: "Harden the question runner adapter"
type: feature
status: closed
priority: 2
parent: we-g18
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-10-31
close_reason: "Merged 4376b49: runner stops on terminal states and restarts from snapshot; boot recovery of orphaned questions without paid replay; failed writes reported; MCP verdict through the table. TLA+ (process loss/stop/recovery) 271 states, 6 rules hold. Suite 434/0; dev boot recovery ran clean."
---

Inventory item 6. The question table itself is done (we-cqa.1).


## Acceptance
- [ ] TLA+ model extended with process stop and restart recovery, chart regenerated
- [ ] The runner stops after terminal states; questions orphaned by a restart are recovered to a resumable state at boot
- [ ] A failed write does not crash the runner silently
- [ ] MCP record_verdict goes through the machine
