---
id: we-xf4.4
title: "Filtered parse entry point in the combat-log NIF"
type: task
status: closed
priority: 2
parent: we-xf4
blocked_by: ["we-p7i"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-29
closed: 2026-10-29
close_reason: "parse_events_filtered/5 committed 687bdf0, merged to main; selective filters 92-220 ms on the Twin Fangs pull; parse_events/4 identical on 368,632 events; coordinator gate 328 tests/0 failures, credo clean, build check PASS"
---

## What to build
The bronze read path for log_events (spec decisions 7, 18; measurements in docs/research/tool-read-paths.md on branch research/tool-read-paths). It may share line-parsing code with parse_events/4 only if parse_events/4 results stay identical.

## Interfaces
Produces: a filtered parse function taking a log path, byte range and filter spec, returning events with byte offsets. Consumed by the log_events Tool ticket.


## Acceptance
- [ ] A new NIF entry point parses one byte range with filters on event types, source/target GUIDs, spell ids and a time window, dropping non-matching lines before building terms
- [ ] parse_events/4 results are unchanged: existing import and silver tests pass
- [ ] On the largest real pull (Twin Fangs, ~107 MB) a selective filter returns in <= 0.5 s on the ReleaseSafe build from local disk (baseline 1.04-1.34 s unfiltered); timings recorded
- [ ] Tests against real-log fixtures cover each filter kind and an empty result
