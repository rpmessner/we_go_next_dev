---
id: we-xf4.5
title: "log_events Tool"
type: task
status: closed
priority: 2
parent: we-xf4
blocked_by: ["we-xf4.1","we-xf4.4"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-29
closed: 2026-10-29
close_reason: "log_events committed 81711f7, merged to main; Twin Fangs filtered call 115-145 ms; coordinator gate 388 tests/0 failures, credo clean"
---

## What to build
The escape-hatch Tool for anything silver/gold does not answer: defensives, potions, casts, auras, resources (spec decisions 2, 6, 7). Never cache parsed pulls.

## Interfaces
Consumes: filtered parse function (NIF ticket); Tool behaviour, envelope and session id (tracer).


## Acceptance
- [ ] log_events(pull, filters, time window) re-parses only that pull's byte range (from gold.dim_encounter start/end bytes) through the filtered NIF entry point\n- [ ] Results carry byte-offset evidence, respect the cap and paginate with a cursor\n- [ ] A filtered call on the Twin Fangs pull returns in <= 0.5 s (timing assertion on the fixture)\n- [ ] Missing or moved log file returns a clear tool error, not a crash
