# Brief: we-w8t

## Standing rules
- You are a build session. Your coordinator is the Claude Code session in Herdr terminal t17q. Read `hc --skill` before driving terminals.
- Work only in /home/rpmessner/dev/games/wow-addons/wgn-latehits on chore/we-w8t-late-lethal-hits. One writer per worktree. Start no child agents unless this brief explicitly authorizes them.
- Never push, open a PR or merge. Commit policy: granular commits authorized here. The coordinator owns publication.
- Use only the ticket repo's offline ticket and document commands: `docket`, run in the main checkout /home/rpmessner/dev/games/wow-addons/we_go_next_dev (see the `tickets` skill's Ticket tool rule). Never run a tracker's service verbs or start its units. Never run `docket question`, `docket hold`, `docket release` or `docket go` on the real repo from a build. Use a scratch repo for probes.
- Never run `hc` with `XDG_RUNTIME_DIR` changed.
- Never stop or restart herdr-core or quit Herdr. Never interrupt or kill a terminal you did not start. Terminal removal belongs to the coordinator: stop your own test sessions with `hc kill`, one plain command per line, and list their addresses in the report. Send only to your coordinator or your own authorized children.
- If a guard refuses a command, read the refusal. If it states the accepted form, use that form; otherwise do not route around it in any form, and report the exact command and refusal. Run `git commit` as its own command with `git -C <literal path>`, never chained after `cd` or other commands.
- A question for Ryan goes to the coordinator: `hc send t17q "[we-w8t question] <question, options and recommendation>"`. Then wait for the answer in your own terminal; do not guess on anything that changes what gets built. If delivery fails, retain the question and report the blocker; silence is not an answer.
- Write your report to /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-w8t/report.md, not inside this worktree. Then run `hc send t17q "[we-w8t report] /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-w8t/report.md"`. A failed send does not erase the report: retain its path for recovery.
- If the coordinator re-announces its address, use that address for subsequent questions and reports.

## Goal
We know, from real logs, how often a boss's killing blow or death is logged after `ENCOUNTER_END` and by how much, on retail and on Forever, with a recommendation on whether the pull boundary should grow a small tail. This is a measurement: no behaviour changes.

## Read first
- `AGENTS.md` in the worktree (combat log sources, bronze byte ranges).
- `docket show we-w8t` and the closed `we-g3h` (main checkout): in the Forever Taragaman kill the killing Earth Shock and the boss `UNIT_DIED` are 2 ms and 10 ms after `ENCOUNTER_END`.
- Logs, read-only: retail under `~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_retail_/Logs/` (live files and `warcraftlogsarchive/Archive-WoWCombatLog-*.txt`, some are hundreds of MB: stream them, do not load whole files); the Forever fixture `we_go_next/test/fixtures/forever_ragefire_chasm.txt`.
- `we_go_next/lib/we_go_next/importer.ex` and the parser entry it calls, for how a pull's byte range is cut.

## Tickets
we-w8t. Start with `docket update <id> --status in_progress` for each unclaimed ticket in /home/rpmessner/dev/games/wow-addons/we_go_next_dev.
The coordinator creates new tickets in the main checkout and closes them after verification. Report discovered work rather than creating tickets here.

## Skills
- No TDD: nothing is implemented. Use `research` discipline: every number in the report comes from a command you ran, with the command shown.
- A throwaway script (rg/awk or a `mix run` script kept in the build's evidence folder, not committed to lib) is the right tool.
- `verify-before-claiming` before writing the report.
- `code-review` on your diff against 7d92164783842e9e811efd740df2fcd788c436b3: Standards then Spec (the tickets above), plus Risk for persistence, wire formats, public APIs, shared config or concurrency. Run axes in this session, without subagents. Fix Critical and Important findings, then re-run the gate.

## Decisions already made
- No change to pull boundaries, the importer, or any silver/gold semantics in this build. The output is a report and a recommendation.
- Sample at least five retail kills (`ENCOUNTER_END` with success 1) across at least three different bosses and two different log files, plus as many wipes as kills for contrast, plus the Forever fixture. More is better if cheap: a full pass over every kill in the archives is fine.
- For each pull record: boss, log file, the gap from `ENCOUNTER_END` to the boss `UNIT_DIED` (if any), and the damage to boss units logged in the 0-100 ms and 100-1000 ms windows after `ENCOUNTER_END`, as an amount and as a share of the pull's damage done.
- Player names do not belong in the report; boss names and file names do.

## Scope and boundaries
- Allowed: files under the build's document folder only (`docket doc path report we-w8t` and its evidence folder), plus a short dated note in `docs/OPERATIONS.md` only if the finding changes how an operator should read pull totals.
- Off limits: `we_go_next/lib`, tests, fixtures, the dev database, the WoW client folders (read-only).
- Sibling builds: `wgn-logpaths` (we-roy), `wgn-startuptest` (we-293). No overlap.
- If you run mix at all: `MIX_TEST_PARTITION=_wgn_latehits` and `TEST_PORT=4077`.

## Browser checks
None. Ignore the devserve paragraph below.
For a registered app, use `devserve`. For user-facing work, start from this worktree with `DEVSERVE_OWNER=try-it-we-w8t devserve up`; otherwise use the launch owner wgn-latehits. Confirm `devserve ls --json` shows this worktree and owner; report unit, URL, database and browser evidence. Report startup or ownership failure rather than improvising a server. For user-facing work, use `walkthrough` to write `builds/we-w8t/walkthrough.json`, seed this preview and run `walkthrough record` against it. Leave the preview running for coordinator close-out; screenshots remain required.
For an unregistered app, use separate ports and a database unique to this worktree. Registration needs operator approval.

## Build loop
Send material blockers to the coordinator with `hc send`. Work until every done criterion holds. Hand off early only near the context limit (above about 85%), at a clean, green point, with a precise list of what remains; a table without its executor is not a stopping point. A partial report must say partial.

## Done when
- The report has the per-pull table, a summary (how many kills have a post-END lethal hit or boss death, the largest gap, the largest damage share left out), and the commands that produced them.
- A recommendation: leave the boundary as is, or extend it by a named fixed tail, with what would have to change and what it would risk (for example the next pull's first events). If the answer differs between retail and Forever, say so.
- Proposed follow-up ticket text if a change is recommended; the coordinator files it.
- No gate: nothing under `we_go_next/` changes. If you did touch `docs/OPERATIONS.md`, run `docket check` in the main checkout.

## Report back
At the standing-rules report path: what changed, evidence, review findings per axis (fixed and open), remaining work, commit SHA(s) if any, and final gate output. Include a `## Try it` block for user-facing work: preview unit, owner and URL; walkthrough JSON path; seed commands with preview database settings; recording command, result and video path. Then send the report path as specified above.
