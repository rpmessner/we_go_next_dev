---
id: we-jl8
title: "Expose per-death survival data in the deaths Analysis Tool"
type: task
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
close_reason: "Committed 381d82c, merged 23f75b9: deaths Tool shows per-death survival (observed defensives/consumables, externals). Pull 5 paging unchanged (48 pages, max 8,076 B). Analysis tests 71/0 on main; full suite passes with the snap chromium shim (documented in AGENTS.md)."
---

EncounterDetail.deaths/1 already computes defensives, healthstones and potions per death (:survival), but the deaths Tool drops the field, so preventable-death questions (Q5/Q6) stay partial and force log_events digging. Add it to the Tool's result within the 8 KB cap. Found by we-c5q.13 research; coordinator verified tools/deaths.ex omits it.
