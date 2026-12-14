# we-ii3 — restored and verified

Created `we_go_next_dev` only after the catalog returned zero matches. Restored the Nov 22 WSL custom dump in a single transaction. `mix ecto.migrate` exited 0: Migrations already up (20261101190000). No import, rule sync, fact or document rebuild. `/failures` says current-tier mechanics are synced: 32 mechanics, 18 encounters, 367 observations, 318 failures for Sept 6.

Counts: `combat_log_files` 30, `gold.dim_encounter` 505, `gold.fact_failure` 4,504. `analysis`: sessions 27, messages 186, questions 4, tool_calls 868, verdicts 1.

Settings saved the expanded retail folder through the browser and showed Folder found after reload. The picker sees 6 live files and 138 archives. All 30 restored relative paths exist there. Directory discovery works, but no file is actively watched (Watched Log: None, zero watch_enabled rows); no live write was tested. **we-roy:** all 30 paths still use `/mnt/e/`, zero repaired across startup, folder save and restart. The picker offers both old imported and new on-disk entries. No path rows edited.

The worktree alone showed No Encounter Documents. Used `DOCUMENTS_ROOT` pointing to `~/dev/games/wow-addons/we_go_next_dev/we_go_next/documents` (ignored by we_go_next/.gitignore:17), read-only as agreed. All 505 keys matched. `Documents.fetch_encounter` + `Documents.stale?` against restored DB: 504 fresh including all 18 Sept 6 pulls. One stale: Imperator Averzian, June 6, id 476; report for follow-up, not repaired. Settings still shows WSL example paths in app copy (out of scope).

## Try it

From the main checkout:

```sh
cd ~/dev/games/wow-addons/we_go_next_dev/we_go_next
PORT=4000 mix phx.server
```

- http://localhost:4000/ — select the **imported** Archive-WoWCombatLog-090626_103607.txt (18 encounters; button reads Re-import). Do not re-import. List shows 16: two Sszorak resets under 10s are hidden. `evidence/encounters.png`
- Open Nymrissa Wavecaller (11 failures): http://localhost:4000/encounters/800b06441669be87a46450a22aa7883a2354583a562737caa629ad2bee2eb623 — `evidence/detail.png`
- http://localhost:4000/failures?start_date=2026-09-06&end_date=2026-09-06 — `evidence/failures.png`
- http://localhost:4000/tonight?log=30 — `evidence/tonight.png`
- http://localhost:4000/settings — `evidence/settings.png`

No devserve unit, owner, seed, walkthrough or recording per coordinator. Direct dev server stopped; port 4000 free. Terminals t19n (migration exited 0), t19q and t19r (servers killed). No rebuild needed; only if files are missing, `mix wgn.rebuild_documents` regenerates them.

## Review and gate

Commit `b30fe1d304f8ed0746b898b3ac018ddd0faff961` against `85252767cb0e902e8a73a86a0fc54184bce0e2a9`.

- Standards: canonical AGENTS.md and docs/OPERATIONS.md only, tilde paths and explicit expansion for Settings. No findings.
- Spec: both client paths verified, old log examples removed in both docs. Browser evidence above. No gaps.
- Risk: existing documents preserved, stale paths deferred to we-roy. No shared config or application changes. Did not test ingestion or repair stale data because writes were excluded. No Critical or Important findings. Ready.

`docket check` in main: `{"valid":true,"errors":[],"legacy_skipped":71}`. Commit hook also noted unrelated claimed tickets with nothing running. `git diff --check` and base-to-HEAD check clean, worktree clean. No push or PR.