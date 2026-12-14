---
id: we-cqa
title: "AI analysis phase 2: in-app Analysis"
type: epic
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: null
close_reason: null
---

## Goal
Run Analysis sessions inside the app: a log-scoped Analysis page with a question tree, the agent loop in-app over the Anthropic API, built-in questions (deterministic ones skip the model), and a Tonight break page that fills as each pull ends.

## Why
Phase 1 proved the Tools, citations, verdicts and reference set through Claude Code. The operator wants analysis in the app: between pulls (course correction, repeating mistakes) and after the raid, without a terminal, with spend under control, and getting cheaper as methods are promoted into gold (epic we-sfg).

## Decisions (locked; detail in the sources)
- Agent loop: Anthropic Messages API over Req, a supervised process per running question, streaming to LiveView, prompt caching mandatory; Opus 5.5 by operator choice per session; $5/session and $50/night caps, 40 requests, 10 minutes, cancel (wayfinder map we-c5q: we-c5q.2, .4, .5).
- Screens: docs/ai-analysis/session-screen-design.md (operator decisions: breaks and after-raid first plus a build-up Tonight page; both placements and both evidence modes; a hierarchical night > encounter > pull > question tree, no scrolling transcript; built-in questions). Mockups: claude.ai/artifact/5HbrEmQKhXMxWmFyFZ9Uq7.
- State machines: docs/ai-analysis/statecharts/ (app flow, pull pipeline, question lifecycle), TLC-checked; the implemented tables must match them and their rules become property tests. Operator answers: built-ins with a deterministic Tool answer without the model; at a limit, stop and offer continue once; Tonight cards appear after checks.
- Built-in questions: docs/research/built-in-analysis-questions.md, top 8 (operator decision).

## Non-goals
Public or raider access; Jev model routing; in-app retro; Auto-runs beyond the Tonight checks; any Tool write path other than verdicts.

## Acceptance checks
- A typed question about the Sept 6 log is asked, answered with citations and judged entirely in the app, with Tool calls, messages and the verdict recorded and exportable.
- Limits, cancel, continue and retry behave as the question-lifecycle model says, proven by property tests from its rules.
- A built-in with a deterministic Tool answers with zero model calls.
- On a live log, each pull ends with a Tonight card after its checks; a short reset never shows; a rules change marks cards stale.
- The TLA+ models stay in step with the code through a formal-verification skill.

## Ask-first boundaries
Changing the caps or limits; a model other than the operator's per-session choice; binding beyond localhost; schema changes outside the analysis schema; paid runs beyond a few verification questions.
