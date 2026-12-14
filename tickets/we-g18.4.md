---
id: we-g18.4
title: "Fix the encounter list admin gear-menu crash"
type: bug
status: closed
priority: 1
parent: we-g18
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-10-31
close_reason: "Merged 2493e46: gear menu (reset-only, dead) and reset UI removed; regression test with a real document hash key reproduced the crash first. Full suite 412/0."
---

Confirmed: toggle_menu and toggle_reset call String.to_integer on document hash keys. Inventory item 5.


## Acceptance
- [ ] A LiveView test reproduces the crash (toggle_menu with a document hash id), then passes
- [ ] The dead reset toggle on document records is removed or made real
