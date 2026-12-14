---
id: we-xf4.2
title: "Pull summary, deaths and failures Tools"
type: task
status: closed
priority: 2
parent: we-xf4
blocked_by: ["we-xf4.1"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-29
closed: 2026-10-29
close_reason: "pull_summary/deaths/failures committed aeb164e, merged to main with tools-b registry; coordinator gate 338 tests/0 failures, credo clean; largest real pull pages <= 8,134 bytes. Forced: we-xf4.1 open only for operator live check."
---

## What to build
Three primitive Tools over existing medallion read models (spec decisions 2, 3, 6): encounter documents for pull_summary, silver deaths, gold.fact_failure. No silver/gold schema or projection changes.

## Interfaces
Consumes: Tool behaviour, registry, envelope and session id from the tracer ticket.


## Acceptance
- [ ] pull_summary(pull) returns the encounter-document overview, roster and pull signals
- [ ] deaths(pulls) returns deaths with killing blow and recap from silver
- [ ] failures(pulls, player?, mechanic?) returns gold.fact_failure rows across pulls
- [ ] Each result uses the envelope with evidence (pull id, timestamps) and stays under the cap or truncates with a working cursor on the largest real pull
- [ ] DataCase tests over real-log fixture slices plus a schema test for the args the agent sends
