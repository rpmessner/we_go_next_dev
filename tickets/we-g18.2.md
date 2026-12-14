---
id: we-g18.2
title: "Remove the public mirror and upload feature"
type: task
status: closed
priority: 2
parent: we-g18
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-10-31
close_reason: "Merged 5c123c8: outbox, upload worker, R2 publisher, report slugs, /r/:slug viewer, publish flag, run modes, Gigalixir deploy and req_s3 removed; Mirror.Keys kept for gold. Dev backed up (/tmp/we_go_next_dev-before-we-g18.2.dump, 71 MB) and migrated (20261031220000). Full suite 412/0."
---

Operator decision (foreman, 2026-10-31): the mirror app was shut down as too expensive; publishing may return later as a static HTML/JS artifact on a free or cheap host. Replaces the outbox machine (inventory item 2). Follow migrate-callers-then-delete.


## Acceptance
- [ ] Outbox, upload worker, publish_enabled, report slugs, ingest auth and the /r/:slug public viewer are removed, with a migration dropping their tables and columns
- [ ] Mirror.Keys (criterion_key, source_encounter_key) stays and still backs gold
- [ ] AGENTS.md and docs no longer describe the mirror as current; a note says publishing may return as a static artifact
- [ ] Full suite passes; no dangling references
