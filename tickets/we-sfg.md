---
id: we-sfg
title: "Promotion: AI analysis methods become verified gold code"
type: epic
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-12-13
close_reason: "All four children closed: promote-analysis skill proven on the wipe-cause fact, discovery Tool, discovery Playbook, Forever catalog module. Promotion is now a standing skill, not open work. README: no change needed."
---

Operator decision (foreman, 2026-10-30): formalize Promotion (GLOSSARY.md). A method the AI keeps using in Analysis sessions, and that the operator judged correct, becomes deterministic gold code, and the matching built-in question stops needing the model (question lifecycle: draft -> computing). Delivered as a project-local promote-analysis skill, proven end to end on the wipe-cause fact first.

Verification a promotion must pass: reproduces the operator-verified reference set evidence for the questions it covers; agrees with the cited facts of verdict-correct sessions; matches Warcraft Logs where WCL has the same metric; and fails on a deliberately broken variant. Then the baseline is rerun to show cost dropping at equal grades.
