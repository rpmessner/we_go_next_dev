---
id: we-d3u
title: "Prove the moved-log resolver on a real re-import and a growing live log"
type: task
status: closed
priority: 3
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: we-roy
labels: []
created: 2026-12-13
closed: 2026-12-13
close_reason: "No code change needed (branch equal to main at 023e669, so no pull request). On the copy database we_go_next_d3u_copy: log 25 (stale /mnt/e path) force re-imported from the resolved archive, 9 pulls, every silver table count equal before and after, recorded path unchanged; a missing file returned {:error, :missing} and changed nothing; a replayed growing log in a different folder synced 2 new pulls with one catalogue row. Coordinator confirmed dev untouched (30 rows, max updated_at 2026-11-01, 505 encounters) and the copy rows. The growing-log check was a replay, not a live WoW session."
---

## Why
we-roy (PR 24) changed the importer to resolve a moved log first, then reset, then read by the resolved path. The build was held to read-only on real data, so two things were not verified: a real re-import of one of the 30 catalogued logs, and a live log growing while WoW writes to it.

## Acceptance
- [ ] On a copy of the dev database (not the dev database itself), re-import one archived log whose recorded path is stale: encounter and silver row counts match before and after, and the recorded path is unchanged
- [ ] Live sync picks up appended bytes on a log whose catalogue row resolves to a different folder (a real session, or a replay that appends to a file), with no duplicate catalogue row
- [ ] A failed resolve deletes nothing; shown on the copy

## Ask first
Anything that writes to the real dev database or the real Logs folder.
