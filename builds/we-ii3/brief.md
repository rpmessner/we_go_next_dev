# Brief: we-ii3

## Standing rules
- You are a build session. Your coordinator is the Claude Code session in Herdr terminal t17q. Read `hc --skill` before driving terminals.
- Work only in /home/rpmessner/dev/games/wow-addons/wgn-restore on chore/we-ii3-restore-dev-data. One writer per worktree. Start no child agents unless this brief explicitly authorizes them.
- Never push, open a PR or merge. Commit policy: granular commits authorized here. The coordinator owns publication.
- Use only the ticket repo's offline ticket and document commands: `docket`, run in the main checkout /home/rpmessner/dev/games/wow-addons/we_go_next_dev (see the `tickets` skill's Ticket tool rule). Never run a tracker's service verbs or start its units. Never run `docket question`, `docket hold`, `docket release` or `docket go` on the real repo from a build. Use a scratch repo for probes.
- Never run `hc` with `XDG_RUNTIME_DIR` changed.
- Never stop or restart herdr-core or quit Herdr. Never interrupt or kill a terminal you did not start. Terminal removal belongs to the coordinator: stop your own test sessions with `hc kill`, one plain command per line, and list their addresses in the report. Send only to your coordinator or your own authorized children.
- If a guard refuses a command, read the refusal. If it states the accepted form, use that form; otherwise do not route around it in any form, and report the exact command and refusal. Run `git commit` as its own command with `git -C <literal path>`, never chained after `cd` or other commands.
- A question for Ryan goes to the coordinator: `hc send t17q "[we-ii3 question] <question, options and recommendation>"`. Then wait for the answer in your own terminal; do not guess on anything that changes what gets built. If delivery fails, retain the question and report the blocker; silence is not an answer.
- Write your report to /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-ii3/report.md, not inside this worktree. Then run `hc send t17q "[we-ii3 report] /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-ii3/report.md"`. A failed send does not erase the report: retain its path for recovery.
- If the coordinator re-announces its address, use that address for subsequent questions and reports.

## Goal
This machine has real data again: the `we_go_next_dev` database restored from the WSL-era dump, the app's log folder pointed at the real retail logs, and the docs naming the real paths, so the Sept 6 night and its failures show at localhost:4000 without SQL.

## Read first
- `AGENTS.md` in the worktree and `docs/OPERATIONS.md` (import, sync, rebuild, settings).
- `docket show we-ii3` (main checkout): acceptance and the note with the found paths.
- `we_go_next/config/dev.exs` (database name and credentials) and the Settings page code for the logs folder path.
- `~/Archive/wsl/pg-dumps/database-sizes.txt` (what the source database was).

## Tickets
we-ii3. Start with `docket update <id> --status in_progress` for each unclaimed ticket in /home/rpmessner/dev/games/wow-addons/we_go_next_dev.
The coordinator creates new tickets in the main checkout and closes them after verification. Report discovered work rather than creating tickets here.

## Skills
- No `tdd` seam: this is a restore plus doc edits, no behaviour change. If a code fix turns out to be needed (for example a migration failing on restored data), stop and ask.
- `diagnosing-bugs` if the restore or migrations fail.
- `verify-before-claiming` before writing the report.
- `code-review` on your diff against 85252767cb0e902e8a73a86a0fc54184bce0e2a9: Standards then Spec (the tickets above), plus Risk for persistence, wire formats, public APIs, shared config or concurrency. Run axes in this session, without subagents. Fix Critical and Important findings, then re-run the gate.

## Decisions already made
- Restore from `~/Archive/wsl/pg-dumps/we_go_next_dev.dump` (taken 2026-11-22) rather than re-importing 144 logs. Create the database only because none named `we_go_next_dev` exists; if one exists when you start, stop and ask.
- Then run pending migrations, `mix we_go_next.sync_raid_rules --rebuild` if the readiness diagnostics call for it, and nothing else that rewrites data.
- Logs folder: `~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_retail_/Logs` (archive in its `warcraftlogsarchive/`). Set it through the app's Settings, not SQL.
- Do NOT rewrite `combat_log_files.file_path` rows. They will still point at the old `/mnt/e` paths; that is ticket we-roy. Report how many rows are stale and whether the reconciliation on server start already fixes any.
- The dump and the log folders are read-only inputs.

## Scope and boundaries
- Allowed: creating and restoring the local `we_go_next_dev` database; in the worktree, path corrections in `AGENTS.md` (edit `AGENTS.md`, never the symlinks) and `docs/OPERATIONS.md`. Write paths with `~`, never an absolute home path: a commit guard refuses local paths in diffs.
- Off limits: application code, the dump file, the log folders, other databases, the WoW client.
- Sibling builds `wgn-interrupts` (we-23) and `wgn-docrows` (we-i5.1) are running on their own test databases; do not touch `we_go_next_test*` databases or ports 4071, 4072.
- Run the dev server from this worktree on a free port (not 4000 if taken) only for the check, and stop it afterwards unless it is a devserve preview.

## Browser checks
Run the app against the restored `we_go_next_dev` (this is the dev database itself, so not a devserve preview: start `mix phx.server` from the worktree with `PORT` set to a free port and say which). Screenshot the encounter list on the Sept 6 night, one Sept 6 encounter detail page, `/failures` and `/tonight` for that log.
For a registered app, use `devserve`. For user-facing work, start from this worktree with `DEVSERVE_OWNER=try-it-we-ii3 devserve up`; otherwise use the launch owner wgn-restore. Confirm `devserve ls --json` shows this worktree and owner; report unit, URL, database and browser evidence. Report startup or ownership failure rather than improvising a server. For user-facing work, use `walkthrough` to write `builds/we-ii3/walkthrough.json`, seed this preview and run `walkthrough record` against it. Leave the preview running for coordinator close-out; screenshots remain required.
For an unregistered app, use separate ports and a database unique to this worktree. Registration needs operator approval.

## Build loop
Send material blockers to the coordinator with `hc send`. Work until every done criterion holds. Hand off early only near the context limit (above about 85%), at a clean, green point, with a precise list of what remains; a table without its executor is not a stopping point. A partial report must say partial.

## Done when
- `we_go_next_dev` exists with the restored data: report row counts for `combat_log_files`, `gold.dim_encounter`, `gold.fact_failure` and the analysis tables, and that migrations are current.
- The four screenshots above are in `builds/we-ii3/evidence/` and show real Sept 6 data with failures.
- The Settings page shows the new logs folder, and the report says whether the watcher sees the live files.
- `AGENTS.md` and `docs/OPERATIONS.md` name the real log paths for retail and Forever (Forever: same prefix, `_forever_/Logs`); no `/mnt/g` or `/mnt/e` log path remains in them.
- The count of stale `combat_log_files` paths is reported for we-roy.
- Gate: `docket check` in the main checkout passes; `git diff --check` is clean.

## Report back
At the standing-rules report path: what changed, evidence, review findings per axis (fixed and open), remaining work, commit SHA(s) if any, and final gate output. Include a `## Try it` block for user-facing work: preview unit, owner and URL; walkthrough JSON path; seed commands with preview database settings; recording command, result and video path. Then send the report path as specified above.
