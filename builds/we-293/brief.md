# Brief: we-293

## Standing rules
- You are a build session. Your coordinator is the Claude Code session in Herdr terminal t17q. Read `hc --skill` before driving terminals.
- Work only in /home/rpmessner/dev/games/wow-addons/wgn-startuptest on fix/we-293-startup-test-ids. One writer per worktree. Start no child agents unless this brief explicitly authorizes them.
- Never push, open a PR or merge. Commit policy: granular commits authorized here. The coordinator owns publication.
- Use only the ticket repo's offline ticket and document commands: `docket`, run in the main checkout /home/rpmessner/dev/games/wow-addons/we_go_next_dev (see the `tickets` skill's Ticket tool rule). Never run a tracker's service verbs or start its units. Never run `docket question`, `docket hold`, `docket release` or `docket go` on the real repo from a build. Use a scratch repo for probes.
- Never run `hc` with `XDG_RUNTIME_DIR` changed.
- Never stop or restart herdr-core or quit Herdr. Never interrupt or kill a terminal you did not start. Terminal removal belongs to the coordinator: stop your own test sessions with `hc kill`, one plain command per line, and list their addresses in the report. Send only to your coordinator or your own authorized children.
- If a guard refuses a command, read the refusal. If it states the accepted form, use that form; otherwise do not route around it in any form, and report the exact command and refusal. Run `git commit` as its own command with `git -C <literal path>`, never chained after `cd` or other commands.
- A question for Ryan goes to the coordinator: `hc send t17q "[we-293 question] <question, options and recommendation>"`. Then wait for the answer in your own terminal; do not guess on anything that changes what gets built. If delivery fails, retain the question and report the blocker; silence is not an answer.
- Write your report to /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-293/report.md, not inside this worktree. Then run `hc send t17q "[we-293 report] /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-293/report.md"`. A failed send does not erase the report: retain its path for recovery.
- If the coordinator re-announces its address, use that address for subsequent questions and reports.

## Goal
The Analysis startup test "unimported logs are not selectable" passes or fails for a real reason on every run, and an unimported log can never be picked by a numeric id that happens to appear in another log's filename.

## Read first
- `AGENTS.md` in the worktree (testing layers, no Process.sleep, sandbox blind spots).
- `docket show we-293` (main checkout).
- `we_go_next/test/we_go_next_web/analysis_startup_test.exs` (the test at about line 85 and its setup) and `we_go_next/lib/we_go_next/analysis/startup.ex` (how a `log` parameter is resolved: by id, then by filename substring).

## Tickets
we-293. Start with `docket update <id> --status in_progress` for each unclaimed ticket in /home/rpmessner/dev/games/wow-addons/we_go_next_dev.
The coordinator creates new tickets in the main checkout and closes them after verification. Report discovered work rather than creating tickets here.

## Skills
- `diagnosing-bugs`: reproduce first. The suspected cause: the pending row's id (for example 26) is passed as the `log` parameter, does not match an imported id, then falls back to a substring match and hits `Archive-090626.txt`. Prove or disprove that with a test that forces the collision (insert rows until the pending id is a substring of an imported filename, or name the imported file after the id), not by rerunning.
- `tdd` at the seam `Analysis.Startup` resolving a `log` parameter.
- `verify-before-claiming` before writing the report.
- `code-review` on your diff against 7d92164783842e9e811efd740df2fcd788c436b3: Standards then Spec (the tickets above), plus Risk for persistence, wire formats, public APIs, shared config or concurrency. Run axes in this session, without subagents. Fix Critical and Important findings, then re-run the gate.

## Decisions already made
- If the substring fallback is the real fault, fix the resolver: a value that parses as an integer id is an id and must not fall through to filename matching against a different log. Keep filename selection working for non-numeric values; the existing tests define that.
- If the fault is only in the test, fix only the test and say so.
- No change to which logs count as imported.

## Scope and boundaries
- Allowed: `analysis/startup.ex`, its test file, and nothing else.
- Sibling builds: `wgn-logpaths` (we-roy) works on log file resolution in bronze and the log listing; it should not touch `analysis/startup.ex`. If you find it must, stop and tell the coordinator.
- Tests: set `MIX_TEST_PARTITION=_wgn_startuptest` and `TEST_PORT=4076` for every mix command.

## Browser checks
None: no screen changes. Ignore the devserve paragraph below.
For a registered app, use `devserve`. For user-facing work, start from this worktree with `DEVSERVE_OWNER=try-it-we-293 devserve up`; otherwise use the launch owner wgn-startuptest. Confirm `devserve ls --json` shows this worktree and owner; report unit, URL, database and browser evidence. Report startup or ownership failure rather than improvising a server. For user-facing work, use `walkthrough` to write `builds/we-293/walkthrough.json`, seed this preview and run `walkthrough record` against it. Leave the preview running for coordinator close-out; screenshots remain required.
For an unregistered app, use separate ports and a database unique to this worktree. Registration needs operator approval.

## Build loop
Send material blockers to the coordinator with `hc send`. Work until every done criterion holds. Hand off early only near the context limit (above about 85%), at a clean, green point, with a precise list of what remains; a table without its executor is not a stopping point. A partial report must say partial.

## Done when
- A test reproduces the collision deterministically and failed before the fix; paste the failing output.
- The report says which was at fault, the resolver or the test.
- The startup test file passes 20 times in a row with different seeds (`mix test <file> --seed N` in a loop); paste the tally.
- Gate, from `we_go_next/` with the two env vars above: `mix quality` passes with zero warnings.

## Report back
At the standing-rules report path: what changed, evidence, review findings per axis (fixed and open), remaining work, commit SHA(s) if any, and final gate output. Include a `## Try it` block for user-facing work: preview unit, owner and URL; walkthrough JSON path; seed commands with preview database settings; recording command, result and video path. Then send the report path as specified above.
