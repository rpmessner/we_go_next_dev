---
id: we-i6
title: "6. Public Analysis Mirror"
type: epic
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: ["linear-project"]
created: 2026-06-29
closed: 2026-07-12
close_reason: null
---

Same frontend hosted on Gigalixir, fed by opted-in encounter documents in a private R2 bucket; DB-mirror ingest path pruned. Reworked 2026-07-06 - see docs/ENCOUNTER_DOCUMENTS_DESIGN.md.

Same frontend hosted publicly on Gigalixir (MODE=public), fed by opted-in encounter documents in a private Cloudflare R2 bucket — no mirrored Postgres. Upload via the mirror_uploads outbox plus a real drain worker; per-file publish_enabled checkbox + per-encounter Upload/Re-upload button; the DB-mirror ingest path (HTTP ingest -> public gold tables -> thin PublicLive views) is pruned; the public DB shrinks to public_reports slugs. Depends on project 5. Reworked 2026-07-06 — design: docs/ENCOUNTER_DOCUMENTS_DESIGN.md; initiative doc: docs/initiatives/06-public-analysis-mirror.md.

## Notes
Migrated from Linear project "6. Public Analysis Mirror" (team WE) on 2026-10-18 (hard cutover; Linear is now a frozen archive).
Linear project status: Completed. Linear priority: No priority.
