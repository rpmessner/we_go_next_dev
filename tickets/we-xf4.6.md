---
id: we-xf4.6
title: "Playbooks and citation rules"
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
close_reason: "Playbooks, citation rules, prompt-arg fix and start_session committed 8ebfe26, merged to main; coordinator gate 360 tests/0 failures, credo clean; dev DB migrated. Forced: we-xf4.1 open only for operator live check."
---

## What to build
Playbook loading and the full analyst instructions (spec decisions 9, 10, 11, 17). The operator reviews the instruction and Playbook wording in the diff.

## Interfaces
Consumes: the prompt and session recording from the tracer ticket.


## Acceptance
- [ ] Playbooks are Markdown with front matter (title, scope global|boss, encounter_ids, question_families, status) in the analysis priv directory
- [ ] The analysis-session prompt auto-loads the global Playbook and the boss Playbooks matching its optional boss argument; retired ones never load
- [ ] list_playbooks (filter by question family) and get_playbook Tools work
- [ ] Each session records the Playbooks it loaded with their git commit
- [ ] Full analyst instructions ship, requiring a Tool-evidence citation on every factual claim (e.g. [Sszorak pull 4, 2:31, deaths]) or marking it as inference
- [ ] One global Playbook ships; no boss Playbooks

## Notes
- 2026-10-29 Ryan Messner: Scope added 2026-10-29 (operator approved via foreman): (1) fix analysis-session prompt args: blanks treated as absent, boss first then log, log accepts id or filename fragment, unknown/ambiguous log returns a normal prompt text listing recent logs instead of a -32602 protocol error; (2) new start_session(boss?, log?) Tool mirroring the prompt for clients without MCP prompt support. Addendum: /tmp/briefs/wgn-playbooks.addendum.md
