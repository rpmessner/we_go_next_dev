---
id: we-g18.3
title: "Per-file ingest machine: one owner of parse progress"
type: feature
status: closed
priority: 1
parent: we-g18
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-10-31
close_reason: "Merged 97fc852: FileIngest lifecycle table + per-file lock (local + advisory); monotonic progress; failed/pending medallion pulls retried; durable deadline-bound import receipts; replay cursor; archive clears watch; dead is_complete/:saving removed. TLA+ 307 states, 8 rules hold. Dev (backup taken): Sept 6 sync kept progress, rebuilt 18 pending pulls to complete, facts unchanged 318/1634. Suite 454/0. Open: force-reimport deletion policy (asked on foreman)."
---

Inventory items 4 and 5.


## Acceptance
- [ ] TLA+ model + chart of per-file ingest (idle, importing, syncing, reimporting, failed) with the rule that parse progress never goes backwards and only one writer runs per file
- [ ] Importer, ImportWorker and live sync go through one per-file machine; concurrent writers to last_parsed_byte are impossible
- [ ] A failed silver/gold step leaves the pull marked for retry instead of being skipped forever
- [ ] Import status survives a worker restart, and the UI never stays loading forever (timeout state)
- [ ] Dead is_complete and :saving state removed
