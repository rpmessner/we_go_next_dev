# Brief: we-d3u

## Standing rules
- You are a build session. Your coordinator is the Claude Code session in Herdr terminal t1bn. Read `hc --skill` before driving terminals.
- Work only in /home/rpmessner/dev/games/wow-addons/wgn-reimport on test/we-d3u-resolver-real-reimport. One writer per worktree. Start no child agents unless this brief explicitly authorizes them.
- Never push, open a PR or merge. Commit policy: granular commits authorized here. The coordinator owns publication.
- Use only the ticket repo's offline ticket and document commands: `docket`, run in the main checkout /home/rpmessner/dev/games/wow-addons/we_go_next_dev (see the `tickets` skill's Ticket tool rule). Never run a tracker's service verbs or start its units. Never run `docket question`, `docket hold`, `docket release` or `docket go` on the real repo from a build. Use a scratch repo for probes.
- Never run `hc` with `XDG_RUNTIME_DIR` changed.
- Never stop or restart herdr-core or quit Herdr. Never interrupt or kill a terminal you did not start. Terminal removal belongs to the coordinator: stop your own test sessions with `hc kill`, one plain command per line, and list their addresses in the report. Send only to your coordinator or your own authorized children.
- If a guard refuses a command, read the refusal. If it states the accepted form, use that form; otherwise do not route around it in any form, and report the exact command and refusal. Run `git commit` as its own command with `git -C <literal path>`, never chained after `cd` or other commands.
- A question for Ryan goes to the coordinator: `hc send t1bn "[we-d3u question] <question, options and recommendation>"`. Then wait for the answer in your own terminal; do not guess on anything that changes what gets built. If delivery fails, retain the question and report the blocker; silence is not an answer.
- Write your report to /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-d3u/report.md, not inside this worktree. Then run `hc send t1bn "[we-d3u report] /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-d3u/report.md"`. A failed send does not erase the report: retain its path for recovery.
- If the coordinator re-announces its address, use that address for subsequent questions and reports.

## Goal
The moved-log resolver from we-roy is proven on real data: a real archived log whose recorded path is stale re-imports correctly on a copy of the dev database, live sync follows a log that grows in a folder other than the one recorded, and a failed resolve deletes nothing. Anything that turns out to be wrong is fixed narrowly, with a test.


## Read first
- `AGENTS.md` in the worktree; `docs/OPERATIONS.md` (log paths, re-import, restore sections).
- `docket show we-d3u` and `docket show we-roy` (main checkout).
- `builds/we-roy/report.md`, `builds/we-roy/pr.md` and `builds/we-ii3/report.md` in the main checkout: what was built, what was not verified, and the state of the restored dev database (30 catalogued logs, every recorded path stale, the real logs folder set in Settings).
- `we_go_next/lib/mix/tasks/wgn.log_paths.ex`, the resolver it calls, `importer.ex`, `log_reader.ex`, `file_watcher.ex`, `file_ingest/lifecycle.ex`, `bronze/combat_log_reconciler.ex`, and their tests.


## Tickets
we-d3u. Start with `docket update <id> --status in_progress` for each unclaimed ticket in /home/rpmessner/dev/games/wow-addons/we_go_next_dev.
The coordinator creates new tickets in the main checkout and closes them after verification. Report discovered work rather than creating tickets here.

## Skills
- `diagnosing-bugs` if a real run disagrees with the tests.
- `tdd` only if you find a fault: reproduce it at the importer or file-watcher seam with temp folders and small fixture files before fixing.
- If you change a lifecycle table that has a TLA+ model, use the project `check-statecharts` skill.

- `verify-before-claiming` before writing the report.
- `code-review` on your diff against 023e6694fd3611d84de502c13c3b7bf4a8dcdfd5: Standards then Spec (the tickets above), plus Risk for persistence, wire formats, public APIs, shared config or concurrency. Run axes in this session, without subagents. Fix Critical and Important findings, then re-run the gate.

## Decisions already made
- Never write to the dev database `we_go_next_dev` or to the real WoW Logs folders. Read them only. If you believe a write there is needed, stop and send a question.
- Work on a copy: create a database named `we_go_next_d3u_copy` from a dump of `we_go_next_dev` (`pg_dump` piped into the new database; a template copy needs no other sessions on the source and may be refused). Point every real-data run at the copy explicitly and show the database name in the output you paste. Leave the copy in place for the coordinator and name it in the report.
- Re-import check: choose one archived log whose recorded path is stale and which has several encounters. Record, before and after the re-import on the copy: its `combat_log_files` row (path, size, offsets, fingerprint), encounter count, and row counts per silver table for its encounters. The recorded path must be unchanged and the counts must match; explain any difference rather than accepting it.
- Growing live log check: WoW is not available to the build. Use a replay: copy the first part of a real log into a temp logs folder under your scratch space, have the copy's catalogue row record a different folder for it, start live sync, then append further real lines (whole encounters) and show the new bytes are imported with no duplicate catalogue row. Say plainly in the report that this is a replay, not a live game session.
- Failed resolve check: on the copy, make one row unresolvable (the file absent from the search folders) and attempt the re-import: nothing for that log may be deleted or reset.
- `DOCUMENTS_ROOT` for any run that rebuilds documents must be a temp folder, never the main checkout's `we_go_next/documents/`.


## Scope and boundaries
- Allowed: narrow fixes under `we_go_next/` in the resolver, importer and live sync with tests; a verification script or mix task if it is worth keeping (otherwise keep scripts in your scratch space and paste the commands); the matching lines in `docs/OPERATIONS.md`.
- Off limits: `we_go_next_dev`, the real Logs folders, silver and gold semantics, rewriting recorded paths.
- Sibling builds running now: `wgn-watchdrift` (we-rk8) edits the watch, file-ingest and question lifecycle tables and models and may touch `file_watcher.ex`; `wgn-tlaci` (we-zo6) edits CI. Keep `file_watcher.ex` edits narrow and name them in the report.
- Tests: set `MIX_TEST_PARTITION=_wgn_reimport` and `TEST_PORT=4083` for every mix command. Create and migrate that test database first.


## Browser checks
None expected: the checks are command-line. If you change what the Logs page shows, follow the devserve paragraph below with owner `try-it-we-d3u`; run `devserve up` from the worktree's `we_go_next/` folder after a warm `MIX_ENV=dev MISE_ZIG_VERSION=0.15.2 mix compile`.

For a registered app, use `devserve`. It finds the app folder from anywhere in the worktree. If it lists several apps, choose the one under test. For user-facing work, start from this worktree with `DEVSERVE_OWNER=try-it-we-d3u devserve up`; otherwise use the launch owner wgn-reimport. Confirm `devserve ls --json` shows this worktree and owner; report unit, URL, database and browser evidence. Report startup or ownership failure rather than improvising a server. For user-facing work, use `walkthrough` to write `builds/we-d3u/walkthrough.json`, seed this preview and run `walkthrough record` against it. Leave the preview running for coordinator close-out; screenshots remain required.
For an unregistered app, use separate ports and a database unique to this worktree. Registration needs operator approval.

## Build loop
Send material blockers to the coordinator with `hc send`. Work until every done criterion holds. Hand off early only near the context limit (above about 85%), at a clean, green point, with a precise list of what remains; a table without its executor is not a stopping point. A partial report must say partial.

## Done when
- The three acceptance lines of we-d3u hold, each with pasted command output that shows the database name and the before and after numbers.
- The report states for each check: passed as built, or the fault found, its test and its fix.
- `psql` shows `we_go_next_dev` untouched: paste the `combat_log_files` row count and the latest `updated_at` before your first run and after your last.
- Gate, from `we_go_next/` with the two env vars above: `mix quality` passes with zero warnings.

## Report back
At the standing-rules report path: what changed, evidence, review findings per axis (fixed and open), remaining work, commit SHA(s) if any, and final gate output. Include a `## Try it` block for user-facing work: preview unit, owner and URL; walkthrough JSON path; seed commands with preview database settings; recording command, result and video path. Then send the report path as specified above.
