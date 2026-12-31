# Brief: we-g3h

## Standing rules
- You are a build session. Your coordinator is the Claude Code session in Herdr terminal t17q. Read `hc --skill` before driving terminals.
- Work only in /home/rpmessner/dev/games/wow-addons/wgn-forever on feat/we-g3h-forever-log. One writer per worktree. Start no child agents unless this brief explicitly authorizes them.
- Never push, open a PR or merge. Commit policy: granular commits authorized here. The coordinator owns publication.
- Use only the ticket repo's offline ticket and document commands: `docket`, run in the main checkout /home/rpmessner/dev/games/wow-addons/we_go_next_dev (see the `tickets` skill's Ticket tool rule). Never run a tracker's service verbs or start its units. Never run `docket question`, `docket hold`, `docket release` or `docket go` on the real repo from a build. Use a scratch repo for probes.
- Never run `hc` with `XDG_RUNTIME_DIR` changed.
- Never stop or restart herdr-core or quit Herdr. Never interrupt or kill a terminal you did not start. Terminal removal belongs to the coordinator: stop your own test sessions with `hc kill`, one plain command per line, and list their addresses in the report. Send only to your coordinator or your own authorized children.
- If a guard refuses a command, read the refusal. If it states the accepted form, use that form; otherwise do not route around it in any form, and report the exact command and refusal. Run `git commit` as its own command with `git -C <literal path>`, never chained after `cd` or other commands.
- A question for Ryan goes to the coordinator: `hc send t17q "[we-g3h question] <question, options and recommendation>"`. Then wait for the answer in your own terminal; do not guess on anything that changes what gets built. If delivery fails, retain the question and report the blocker; silence is not an answer.
- Write your report to /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-g3h/report.md, not inside this worktree. Then run `hc send t17q "[we-g3h report] /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-g3h/report.md"`. A failed send does not erase the report: retain its path for recovery.
- If the coordinator re-announces its address, use that address for subsequent questions and reports.

## Goal
We know, with evidence, whether the app can import a WoW Forever combat log: the real Forever log from 2026-12-13 goes through the parser and importer in a test database, every difference from retail is written down, anything that breaks import is fixed or filed, and the Forever catalog module records what the log proved.

## Read first
- `AGENTS.md` in the worktree (bronze/silver boundaries, "Advanced-block semantics and pet attribution", testing layers).
- `docket show we-g3h` (main checkout): the notes hold the header and event findings so far.
- The log, read-only: `~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Logs/WoWCombatLog-121326_220536.txt` (about 1,300 lines: Ragefire Chasm trash and one boss, `ENCOUNTER_START,2733,"Taragaman the Hungerer",1,5,389` to `ENCOUNTER_END`, one `COMBATANT_INFO`). The game may still be appending to it: copy what you need into a fixture first and work from the copy.
- `we_go_next/lib/we_go_next/log_reader.ex`, `importer.ex`, `priv/native/combat_log_parser.zig`, `silver/projector.ex`, `analyzers/player_info_analyzer.ex`, `game_data/raids/forever.ex`, `game_data/instances.ex` and `dungeons.ex`.
- An existing real-log test for shape, for example `test/we_go_next/silver/survival_action_real_log_test.exs`.

## Tickets
we-g3h. Start with `docket update <id> --status in_progress` for each unclaimed ticket in /home/rpmessner/dev/games/wow-addons/we_go_next_dev.
The coordinator creates new tickets in the main checkout and closes them after verification. Report discovered work rather than creating tickets here.

## Skills
- `tdd` at two seams: the parser/LogReader (Forever fixture lines in, encounter boundaries and events out) and the importer plus silver projection in the test database (fixture file in, one Taragaman encounter with players, deaths and damage out). Write the test for what should work first, then see what fails.
- `diagnosing-bugs` for each difference that breaks something.
- `verify-before-claiming` before writing the report.
- `code-review` on your diff against f1991d753daa15c34b61373fd7cad5cbb67e34a7: Standards then Spec (the tickets above), plus Risk for persistence, wire formats, public APIs, shared config or concurrency. Run axes in this session, without subagents. Fix Critical and Important findings, then re-run the gate.

## Decisions already made
- Known so far: header `COMBAT_LOG_VERSION,22,ADVANCED_LOG_ENABLED,1,BUILD_VERSION,1.60.1,PROJECT_ID,18` (retail today: version 22, build 12.1.5, project 1). Damage lines carry the advanced block in the retail shape. `COMBATANT_INFO` talents are `(a,b,c)` tuples; the spec field's meaning on Forever is unknown, verify it rather than assume retail spec IDs.
- Import happens only in your test database through the real importer. Do not import into `we_go_next_dev` and do not change the app's logs folder setting.
- Fix in this build only small, clearly Forever-compatibility parser or importer faults that keep retail behaviour identical (prove with the existing suite). Anything larger (a new flavor concept, class/spec mapping tables, catalog entries) is reported as proposed tickets, not built.
- No mechanics are added to the Forever catalog: catalog additions need the operator's approval. Updating the module's `info` facts the log proves (current build, combat log version, the observed zone id) is in scope.
- Keep real player names in fixtures as the existing fixtures do.

## Scope and boundaries
- Allowed: a Forever fixture under `we_go_next/test/fixtures/`, tests, small compatibility fixes in the parser, LogReader, importer and player-info path, the `info` map in `game_data/raids/forever.ex`, and a short "WoW Forever logs" section in `docs/OPERATIONS.md`.
- Off limits: the WoW client folders (read-only; never write there), the dev database, retail behaviour, catalog mechanics.
- Sibling builds: `wgn-interrupts` (we-23) edits the silver interrupt projection in `silver/projector.ex`; keep any projector change you need minimal and away from the interrupt functions. `wgn-docrows` (we-i5.1) and `wgn-tlaguard` (we-cqa.9) do not overlap.
- Tests: set `MIX_TEST_PARTITION=_wgn_forever` and `TEST_PORT=4074` for every mix command.

## Browser checks
None required. Ignore the devserve paragraph below unless you want to look at the imported encounter in a preview; if you do, run `devserve up` from the worktree's `we_go_next/` folder after a warm `MIX_ENV=dev MISE_ZIG_VERSION=0.15.2 mix compile`.
For a registered app, use `devserve`. For user-facing work, start from this worktree with `DEVSERVE_OWNER=try-it-we-g3h devserve up`; otherwise use the launch owner wgn-forever. Confirm `devserve ls --json` shows this worktree and owner; report unit, URL, database and browser evidence. Report startup or ownership failure rather than improvising a server. For user-facing work, use `walkthrough` to write `builds/we-g3h/walkthrough.json`, seed this preview and run `walkthrough record` against it. Leave the preview running for coordinator close-out; screenshots remain required.
For an unregistered app, use separate ports and a database unique to this worktree. Registration needs operator approval.

## Build loop
Send material blockers to the coordinator with `hc send`. Work until every done criterion holds. Hand off early only near the context limit (above about 85%), at a clean, green point, with a precise list of what remains; a table without its executor is not a stopping point. A partial report must say partial.

## Done when
- A test imports the Forever fixture through the real importer and asserts one Taragaman the Hungerer encounter with its start, end, result and duration, the player roster, and non-empty damage and death rows where the log has them.
- The report has a difference table, retail versus Forever, for: header fields, encounter line fields (difficulty, group size, instance id), `COMBATANT_INFO` layout (class, spec, talents, gear), GUID shapes, the advanced block on swing and spell lines, and any event type the parser skipped or misread, each marked works, fixed here, or proposed ticket.
- The Forever catalog module's `info` holds the proven facts; nothing is guessed.
- The existing retail suite is unchanged in result.
- Gate, from `we_go_next/` with the two env vars above: `mix quality` passes with zero warnings.

## Report back
At the standing-rules report path: what changed, evidence, review findings per axis (fixed and open), remaining work, commit SHA(s) if any, and final gate output. Include a `## Try it` block for user-facing work: preview unit, owner and URL; walkthrough JSON path; seed commands with preview database settings; recording command, result and video path. Then send the report path as specified above.
