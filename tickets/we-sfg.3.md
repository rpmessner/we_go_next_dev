---
id: we-sfg.3
title: "Playbook: turn an approved discovery into a catalog rule"
type: feature
status: closed
priority: 1
parent: we-sfg
blocked_by: ["we-sfg.2"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-11-01
close_reason: "Merged 9f98138. mechanic-discovery Playbook served live over MCP (list_playbooks mechanics, commit 9f98138); add-catalog-mechanic skill at .agents/skills with .claude symlink. Isolated dry run on Sept 6 fixture: Corrosive Spit omitted/added/removed moved facts 46->142->46, per-player oracle match. Suite 496/0. No new real mechanic found; Fumes and Venom stay raid-wide observations."
---

Operator decision (foreman, 2026-10-31): approval happens in the chat (Claude Code), which edits the code catalog and syncs. Data-stored rules for in-app approval are deferred until the Analysis page exists.


## Acceptance
- [ ] A versioned Playbook (or project skill) the chat follows when the operator approves a finding: classify the mechanic from the discovery evidence, write the catalog entry in code, run mix we_go_next.sync_raid_rules --rebuild, and confirm the new failure facts for the cited pulls
- [ ] Encodes the we-sk0 evidence rules: avoidable only when hits are sparse and intent supports it; raid-wide, soak and tank damage never become avoidable; doubtful cases stay unknown observations
- [ ] Dry run on a retail log: the chat adds one uncatalogued mechanic end to end and the facts appear
