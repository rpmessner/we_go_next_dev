---
id: we-cqa.7
title: "Entry points and the docked panel"
type: feature
status: closed
priority: 2
parent: we-cqa
blocked_by: ["we-cqa.5","we-cqa.6"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-11-01
close_reason: "Merged 23fe0f8. Suite 617/0; AppFlow TLC 262 states, dock 44. Dev: Tonight uses shared top nav. Entry links and dock verified by feature tests and screenshots in the build."
---

## What to build
The three ways into the Analysis tree from existing pages, and the docked-panel placement the operator wants tested alongside the full page.


## Acceptance
- [ ] Ask why on a Tonight card, Ask about this pull on encounter detail, and Ask about this mechanic on Failures open the question picker with that scope
- [ ] Encounter detail can show the session as a docked panel, with Open full analysis jumping to the question in the Analysis page
- [ ] Cancel returns to the page the picker was opened from
