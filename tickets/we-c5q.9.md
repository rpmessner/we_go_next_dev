---
id: we-c5q.9
title: "How are Playbooks stored, scoped and loaded into a session?"
type: decision
status: closed
priority: 2
parent: we-c5q
blocked_by: ["we-c5q.8"]
related: []
supersedes: []
discovered_from: null
labels: ["wayfinder:grilling"]
created: 2026-10-29
closed: 2026-10-29
close_reason: "Markdown + git in priv/analysis/playbooks/; front-matter scope (global/boss, encounter ids, question families, status); retro-approved only, retire not delete, version recorded per session"
---

## Question

How do Playbooks work in the first slice?

- Storage (database table or files in the repo) and versioning.
- Scope (global, per boss/encounter, per question type) and how a session picks which to load.
- How an approved Playbook is saved from a retro, and how the operator edits or retires one.


## Notes
- 2026-10-29 Ryan Messner: Context (2026-10-29): the agent-runtime decision is MCP first. Decide this ticket for both phases: phase 1 is Claude Code calling our Tools over MCP (Claude Code transcript and project instructions are the session record and context); phase 2 is the in-app LiveView loop.
- 2026-10-29 Ryan Messner: Resolution (grilling via foreman requests, 2026-10-29); all recommendations accepted.
  1. Storage: Markdown files in priv/analysis/playbooks/, versioned and reviewed through git, read by both the MCP endpoint and the in-app loop. Saving from the app (DB-backed) waits for the in-app retro (fog).
  2. Front matter: title, scope (global | boss), encounter_ids (game encounter ids), question_families (wipes, deaths, mechanics, coaching, own-play), status (active | retired). Auto-load matches scope + encounter_ids; list_playbooks filters on question_families.
  3. Lifecycle: created or changed only from approved retro proposals (or written by the operator); edits are commits; retire via status, never delete; each session records loaded Playbooks with their git commit.
