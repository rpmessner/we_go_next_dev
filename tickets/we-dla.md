---
id: we-dla
title: "Live log fingerprinted while empty never reconciles to its archive"
type: bug
status: closed
priority: 1
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-01
closed: 2026-11-01
close_reason: "Merged d2cced4, migration 20261101000000 applied to dev (backup /tmp/we_go_next_dev-before-we-dla.dump). On server start, reconciliation repaired log 24 by itself: path now the warcraftlogsarchive copy, head 06f47a27..., head_bytes 4096, gold provenance hash updated with pull ids kept. Force reimport: all 26 original pulls current (death v3, wipe v2), no new pulls. All 505 dev pulls now carry current death stamps. Note: the build's repair script assumed reconciliation had not run yet; harmless stop before writes."
---

combat_log_files 24 (WoWCombatLog-071926_110643.txt, source live) has head_sha256 e3b0c442... = SHA-256 of an empty head: it was fingerprinted when WoW had just created the file. The live file was later moved to warcraftlogsarchive/Archive-WoWCombatLog-071926_110643.txt; CombatLogReconciler.reconcile_missing_file returns {:ok, nil} because the fingerprint never matches the archive's real head (06f47a27...). Its 26 pulls stay on stale derivation stamps and cannot be force-reimported. Forever risk: Thursday's new live log will be registered the same way when the watcher sees it at creation.

Acceptance:
- [ ] Failing test: a live row registered while its file is empty/short, then archived, reconciles to the archive.
- [ ] A fingerprint taken over fewer bytes than the head window is treated as provisional and refreshed when the file grows (or reconciliation matches by stored prefix length); decide the rule with evidence, no weaker match than today for full heads.
- [ ] Existing rows with the empty-head fingerprint are repaired (one-off or on next reconcile), with a test.
- [ ] Coordinator: log 24 reconciles to its archive on dev and force-reimports; 26 stale pulls become current.
