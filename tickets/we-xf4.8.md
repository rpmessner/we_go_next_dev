---
id: we-xf4.8
title: "Sept 6 reference set and baseline run"
type: task
status: closed
priority: 2
parent: we-xf4
blocked_by: ["we-xf4.2","we-xf4.3","we-xf4.5","we-xf4.6","we-xf4.7"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-29
closed: 2026-10-30
close_reason: "Reference set revision 2 operator-accepted 2026-10-30 (8594b29 + verification commit). Evidence: live Q1 session 3e11529b with verdict row + matched export; baseline Opus 5.5 4 correct/8 partly/0 wrong (6/6 after Feign Death overrides), $31.75, artifacts in reference-set/baselines/2026-10-29-opus55; deaths verified against WCL aW7mTPNrXwLcM2DR (313=313); Q12 verified against WCL."
---

## What to build
The acceptance and regression harness for phase 1 (spec decision 15, acceptance checks 1, 6, 7, 8), using docs/ai-analysis/question-corpus.md. Needs the operator for reference verification and the live session.

## Interfaces
Consumes: every Tool, Playbooks/instructions, verdicts and export.


## Acceptance
- [ ] The Sept 6 log (Archive-WoWCombatLog-090626_103607.txt) is imported and its pulls appear in list_pulls
- [ ] 12 reference answers checked in, drafted from deterministic silver/gold/bronze queries (Q5, Q6 and Q8 from bronze events) and verified by the operator
- [ ] A documented procedure reruns the 12 corpus questions and grades answers against the references
- [ ] E2E: an operator-run Claude Code session answers corpus Q1 with Tool citations, its Tool calls are rows, a verdict lands, and the export matches the transcript (spec acceptance checks 1, 6, 7)
- [ ] Baseline score of one graded run recorded (no pass threshold in phase 1)
