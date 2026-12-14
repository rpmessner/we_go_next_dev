---
id: we-cqa.4
title: "Answer tabs: evidence, what it checked, and verdict"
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
Checking an answer: the operator sees the evidence behind each citation in either mode, what the agent did and did not check, and records a verdict. Checking evidence is what caught the Feign Death error in phase 1.


## Acceptance
- [ ] Answer, Evidence, What it checked and Verdict tabs on each answer
- [ ] Clicking a citation opens the side inspector with raw rows (timestamps, byte offsets) or jumps to the Death Recap row with a Back to the answer bar; both modes available
- [ ] What it checked groups Tool calls by Tool and scope with page counts; raw calls on demand
- [ ] Verdict buttons (correct, partly, wrong + correction) write analysis.verdicts linked to the question
