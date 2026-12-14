---
id: we-kbn
title: "Import crashes on an M+ end with no matching start in the file"
type: bug
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-01
closed: 2026-11-01
close_reason: "Merged ed2d7d1. Dev force-reimport of log 16 (Archive-WoWCombatLog-041526) now completes: 19 pulls, 19 built ok, current stamps (was KeyError :start_timestamp). Suite 546/0."
---

Force-reimporting Archive-WoWCombatLog-041526_222621.txt (combat_log_files 16) on dev (2026-11-01) fails: KeyError :start_timestamp in Importer.insert_or_fetch_encounter_from_boundary (importer.ex:444) for a boundary %{boundary_type: :challenge_mode_end, end_timestamp: "4/15/2026 22:57:47.973-4", end_byte: 162309908, keystone_level: 0, total_time_ms: 0} with no start. The whole file's ingest aborts, so its other pulls cannot be reimported.

Acceptance:
- [ ] Failing test from a real slice of that log reproducing the crash.
- [ ] An end boundary without a start (challenge mode, and encounter if the same path exists) is skipped and logged, not fatal; other pulls in the file import.
- [ ] Coordinator force-reimports log 16 on dev; it completes and its pulls carry current derivation stamps.
