---
id: we-cqa.5
title: "Follow-ups and tree navigation"
type: feature
status: closed
priority: 2
parent: we-cqa
blocked_by: ["we-cqa.2"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-11-01
close_reason: "Merged 85a47f6 (branch commits 0050363, 6d3495c, c5023ee); migrations 20261101181000/190000 on dev (backup /tmp/we_go_next_dev-before-we-cqa.5.dump). Suite 587/0, page TLC 145,860 states. Dev: saved Sszorak pull 5 answer shows Answer/Evidence/What it checked/Verdict tabs, breadcrumb and inline citation links. Markdown rendering defect found on dev filed separately."
---

## What to build
Moving around the tree without scrolling through old answers, per the operator: follow-ups nest, and the navigation rules from the app-flow model are enforced.


## Acceptance
- [ ] A follow-up asked on an answer becomes a child question under it in the tree
- [ ] The app-flow rules hold as tests: Cancel on the picker returns where it was opened; Back from a Death Recap jump returns to the answer; every question has a scope (night, pull or mechanic)
- [ ] Breadcrumb shows the current position in the tree
