---
id: we-g18.7
title: "Live watch as a timed state machine"
type: feature
status: closed
priority: 1
parent: we-g18
blocked_by: ["we-g18.3"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-10-31
close_reason: "Merged 94fc6fd: FileWatcher on :gen_statem over a checked table; stale sync results discarded (TLA+ legacy counterexample: watch A, sync A, watch B, accept A); boot restore; 30-min no-writes auto-off (configurable); backoff to 5 min; display vs watched log separated. Suite 456/0. Open scope question: directory-only watch restore at boot (asked)."
---

Inventory item 3, with the operator's watch decision (foreman, 2026-10-31).


## Acceptance
- [ ] TLA+ model + chart of watching (idle, tracking, syncing, rotating, idle-off) including the 30-minute no-writes auto-off and boot restore
- [ ] FileWatcher runs on :gen_statem over the table; switching logs mid-sync can no longer revert to the old log
- [ ] Importing or viewing a log turns watching on by default; it turns itself off after 30 minutes (configurable) with no log writes; restored on boot if on
- [ ] watch_enabled and the process state cannot disagree; the displayed log is separate from the watched log
- [ ] Failing syncs back off
