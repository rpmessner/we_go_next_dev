---
id: we-c5q.7
title: "What is the contract every Tool follows?"
type: decision
status: closed
priority: 2
parent: we-c5q
blocked_by: ["we-c5q.6"]
related: []
supersedes: []
discovered_from: null
labels: ["wayfinder:grilling"]
created: 2026-10-29
closed: 2026-10-29
close_reason: "WeGoNext.Analysis, module per Tool + registry; {data, evidence, truncated, next_cursor} ~8 KB; real names; read-only/deterministic/5 s/is_error; real-log fixture tests"
---

## Question

What shape does every Tool have?

- Definition: name, description for the model, input schema, and where Tools live in the codebase (likely their own context over the medallion, not inside silver/gold).
- Results: size bounds, truncation and pagination, and how results reference evidence (encounter, pull, timestamps, log byte offsets) so answers can cite them.
- Guarantees: read-only, deterministic for the same inputs, time limits.
- Testing: how a Tool is tested against real-log fixtures.


## Notes
- 2026-10-29 Ryan Messner: Resolution (grilling via foreman requests, 2026-10-29); all five recommendations accepted.
  1. Home: new WeGoNext.Analysis context (lib/we_go_next/analysis/), one module per Tool implementing a behaviour (name/0, description/0, input_schema/0 as JSON schema, run/2 with args and session context). A registry module lists enabled Tools as data. Tools call existing silver/gold/document/bronze read functions and never own tables.
  2. Result envelope: JSON {data, evidence, truncated, next_cursor}. Evidence names each row's source (pull id, timestamps, byte offset for log_events). Cap about 8 KB; over the cap, truncate with a cursor.
  3. Real character names go to the model (no aliasing). Revisit only if the guild objects.
  4. Read-only DB transaction, no file writes; deterministic for the same inputs and data; 5 s limit per call; errors and timeouts return to the model as is_error, never crash the session.
  5. Tests: DataCase over real-log fixture slices asserting envelope and evidence; schema test for agent args; size test on the largest real pull; timing assertion for log_events on the Twin Fangs fixture.
