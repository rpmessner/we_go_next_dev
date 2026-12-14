---
id: we-c5q.10
title: "How do answers cite log evidence, and how do we check they are right?"
type: decision
status: closed
priority: 2
parent: we-c5q
blocked_by: ["we-c5q.1","we-c5q.7"]
related: []
supersedes: []
discovered_from: null
labels: ["wayfinder:grilling"]
created: 2026-10-29
closed: 2026-10-29
close_reason: "Every claim cites Tool evidence; 12-question reference set on Sept 6 rerun after changes; structured verdicts (record_verdict now, buttons later)"
---

## Question

How does the operator trust an answer?

- Citations: what every claim must point to (Tool call, encounter/pull, timestamps, players, spell ids), and how the UI renders them as links into the existing encounter views or raw log lines.
- Checking: how first-slice answers are checked against the question corpus and against gold facts or the WCL validation work, so a wrong answer is caught before it shapes coaching.


## Notes
- 2026-10-29 Ryan Messner: Related to future model training: operator verdicts/corrections captured while checking answers double as labels; capture them in a structured form, not free text only.
- 2026-10-29 Ryan Messner: Resolution (grilling via foreman requests, 2026-10-29); all recommendations accepted.
  1. Every factual claim cites Tool evidence, e.g. [Sszorak pull 4, 2:31, deaths]; uncited claims are marked as inference. Phase 1: plain-text citations; phase 2: links to the encounter detail tab/time and to raw log lines for log_events evidence.
  2. Reference set: one reference answer per corpus question on the Sept 6 log, drafted from deterministic silver/gold/bronze queries and verified once by the operator. Rerun after any change to Tools, Playbooks, instructions or model; grade against the references (operator or judge model). Prerequisite: import the Sept 6 log.
  3. Operator verdicts are structured: correct / partly / wrong + correction text. Phase 1: a record_verdict MCP Tool; phase 2: verdict buttons and a correction box per answer.
