---
id: we-5v4
title: "Damage-done Analysis Tool and per-encounter priority targets"
type: feature
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-10-30
close_reason: "Committed 3759304, merged 41cffbd: damage_done Tool (boss/priority/other per player per pull) + per-encounter target lists (verified on Sept 6 for Sszorak, Twin Fangs, Nymrissa). Checked against an independent raw-log computation; full suite 448/0 on main."
---

Operator decision (foreman, 2026-10-30): built-in questions start with the research's top 8, including low performers and padding. Those need (1) a damage_done Tool over silver.damage_done (player x target x spell already stored) and (2) a per-encounter list of bosses and priority adds, so boss and priority damage can be separated from padding (WCL ranks Damage to Bosses separately from Damage Done). Evidence: docs/research/built-in-analysis-questions.md.
