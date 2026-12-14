---
id: we-c5q.8
title: "What does the agent know up front when a session starts?"
type: decision
status: closed
priority: 2
parent: we-c5q
blocked_by: ["we-c5q.4","we-c5q.7"]
related: []
supersedes: []
discovered_from: null
labels: ["wayfinder:grilling"]
created: 2026-10-29
closed: 2026-10-29
close_reason: "Instructions in priv/analysis/ (MCP prompt now, system prompt later); 2-3 KB active-log snapshot; boss + global Playbooks auto-load"
---

## Question

What context does an Analysis session start with?

- The active log state: which log, encounter, pull, roster, and whether the medallion is fresh or stale for it.
- System instructions, glossary, and which Playbooks load (all, matched by boss, or chosen by the agent).
- What is left for the agent to fetch with Tools instead of preloading, given cost and prompt caching.

This is also where Auto-runs will later attach.


## Notes
- 2026-10-29 Ryan Messner: Context (2026-10-29): the agent-runtime decision is MCP first. Decide this ticket for both phases: phase 1 is Claude Code calling our Tools over MCP (Claude Code transcript and project instructions are the session record and context); phase 2 is the in-app LiveView loop.
- 2026-10-29 Ryan Messner: Resolution (grilling via foreman requests, 2026-10-29); all recommendations accepted.
  1. Analyst instructions (role, Tool use, citation rules, glossary) live as files under priv/analysis/. Phase 1 serves them as an MCP prompt (e.g. 'analysis-session') that starts a Claude Code session; phase 2 uses the same files as the in-app system prompt.
  2. Preload only a compact active-log snapshot (about 2-3 KB): the log, its pulls (boss, number, outcome, duration, ids), roster with class/spec/role, medallion freshness (stale stamps, unimported pulls). Everything else comes through Tools. Phase 1: MCP resource or session_context Tool; phase 2: placed after the cached instructions. Auto-runs attach here later.
  3. Playbooks: the selected boss's Playbooks plus one global Playbook auto-load; list_playbooks and get_playbook Tools fetch others.
