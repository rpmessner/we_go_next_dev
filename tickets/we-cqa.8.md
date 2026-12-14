---
id: we-cqa.8
title: "Built-in question picker"
type: feature
status: closed
priority: 2
parent: we-cqa
blocked_by: ["we-5v4","we-cqa.2","we-sfg.1"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-11-01
close_reason: "Merged 85a47f6 (branch commits 0050363, 6d3495c, c5023ee); migrations 20261101181000/190000 on dev (backup /tmp/we_go_next_dev-before-we-cqa.5.dump). Suite 587/0, page TLC 145,860 states. Dev: saved Sszorak pull 5 answer shows Answer/Evidence/What it checked/Verdict tabs, breadcrumb and inline citation links. Markdown rendering defect found on dev filed separately."
---

## What to build
Common questions as selectable options, per the operator. Promoted methods answer instantly; the rest run through the agent with a Playbook.

## Interfaces
Consumes: wipe_cause (we-sfg.1), damage_done and priority targets (we-5v4). Produces: the built-in registry that later promotions add to.


## Acceptance
- [ ] The picker offers the top 8 built-in questions from docs/research/built-in-analysis-questions.md plus a free-text option, scoped to night, encounter or pull
- [ ] Built-ins are data: name, scope, and either a deterministic Tool binding or a Playbook
- [ ] A deterministic built-in (Why did this pull wipe?, via wipe_cause) answers with zero model calls (question lifecycle draft -> computing)
- [ ] Low performers and padding built-ins use the damage-done Tool and priority-target list from we-5v4
