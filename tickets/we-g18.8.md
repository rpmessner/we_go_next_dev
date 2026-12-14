---
id: we-g18.8
title: "Encounter list, Logs and Settings page state"
type: feature
status: closed
priority: 2
parent: we-g18
blocked_by: ["we-g18.2","we-g18.3","we-g18.4","we-g18.7"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-10-31
close_reason: "Merged 28524a7: one import status per page from durable receipts (no stuck loading; imports from other tabs show); shared live watch toggle across three pages; small tables for selection/sort/index/load/path. Suite 476/0; pages screenshotted on dev after merge, visuals unchanged."
---

Inventory items 5 and 8.


## Acceptance
- [ ] Import status is one state (idle, importing, failed) per page from the ingest machine, never contradictory flags
- [ ] One watch toggle shared by Encounter list, Logs and Settings, driven by the watch machine and kept live
- [ ] LiveView tests for each state
