# Brief: we-zo6

## Standing rules
- You are a build session. Your coordinator is the Claude Code session in Herdr terminal t1bn. Read `hc --skill` before driving terminals.
- Work only in /home/rpmessner/dev/games/wow-addons/wgn-tlaci on chore/we-zo6-statecharts-ci. One writer per worktree. Start no child agents unless this brief explicitly authorizes them.
- Never push, open a PR or merge. Commit policy: granular commits authorized here. The coordinator owns publication.
- Use only the ticket repo's offline ticket and document commands: `docket`, run in the main checkout /home/rpmessner/dev/games/wow-addons/we_go_next_dev (see the `tickets` skill's Ticket tool rule). Never run a tracker's service verbs or start its units. Never run `docket question`, `docket hold`, `docket release` or `docket go` on the real repo from a build. Use a scratch repo for probes.
- Never run `hc` with `XDG_RUNTIME_DIR` changed.
- Never stop or restart herdr-core or quit Herdr. Never interrupt or kill a terminal you did not start. Terminal removal belongs to the coordinator: stop your own test sessions with `hc kill`, one plain command per line, and list their addresses in the report. Send only to your coordinator or your own authorized children.
- If a guard refuses a command, read the refusal. If it states the accepted form, use that form; otherwise do not route around it in any form, and report the exact command and refusal. Run `git commit` as its own command with `git -C <literal path>`, never chained after `cd` or other commands.
- A question for Ryan goes to the coordinator: `hc send t1bn "[we-zo6 question] <question, options and recommendation>"`. Then wait for the answer in your own terminal; do not guess on anything that changes what gets built. If delivery fails, retain the question and report the blocker; silence is not an answer.
- Write your report to /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-zo6/report.md, not inside this worktree. Then run `hc send t1bn "[we-zo6 report] /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-zo6/report.md"`. A failed send does not erase the report: retain its path for recovery.
- If the coordinator re-announces its address, use that address for subsequent questions and reports.

## Goal
Every pull request and push to main runs the statechart check in CI, so a transition table that drifts from its TLA+ model fails the build without anyone running the check by hand.


## Read first
- `AGENTS.md` in the worktree and `.agents/skills/check-statecharts/SKILL.md`.
- `docket show we-zo6` (main checkout) for the acceptance list.
- `.github/workflows/ci.yml` (actions are pinned by commit SHA; keep that convention).
- `we_go_next/lib/mix/tasks/statecharts.ex` and its tests: how it finds Java and the jar (`JAVA`, `TLA2TOOLS`, mise), and where it writes scratch files.
- `docs/state-machines/coverage.md`.


## Tickets
we-zo6. Start with `docket update <id> --status in_progress` for each unclaimed ticket in /home/rpmessner/dev/games/wow-addons/we_go_next_dev.
The coordinator creates new tickets in the main checkout and closes them after verification. Report discovered work rather than creating tickets here.

## Skills
- No `tdd` seam: this is workflow configuration. If the task's tool lookup needs a change to work without mise, test that lookup at the task's existing test seam first.
- `check-statecharts` (project skill).

- `verify-before-claiming` before writing the report.
- `code-review` on your diff against 023e6694fd3611d84de502c13c3b7bf4a8dcdfd5: Standards then Spec (the tickets above), plus Risk for persistence, wire formats, public APIs, shared config or concurrency. Run axes in this session, without subagents. Fix Critical and Important findings, then re-run the gate.

## Decisions already made
- The gate line is `MIX_ENV=test mix statecharts`, run from `we_go_next/`. The check needs no database and no app server.
- Use TLA+ tools 1.7.4, the version the skill names. Download the jar from the official tlaplus GitHub release, verify it against a SHA-256 written in the workflow, and cache it. Install Java with a setup action pinned by commit SHA, like the other actions in the file. Pass the paths through `JAVA` and `TLA2TOOLS`.
- Decide between a step in the existing Quality job and a separate job, and say why in the report (the check took about 19 s locally; weigh a second dependency compile against a clearer failure name).
- You cannot push or open a pull request, so you cannot watch CI run. Prove everything locally that can be proven, and write the exact steps the coordinator should take on the pull request to show the job failing on a broken row.
- The check exits 0 on main today: the known model and table differences are recorded as TLC-only or excluded rows, so this ticket is not blocked on we-rk8.


## Scope and boundaries
- Allowed: `.github/workflows/ci.yml`; the skill text and `docs/state-machines/coverage.md` or `docs/OPERATIONS.md` lines that say where the check runs; the task's tool lookup and its tests only if CI cannot work without a change.
- Off limits: models, transition tables and lifecycle modules (sibling build); application code.
- Sibling builds running now: `wgn-watchdrift` (we-rk8) edits models, lifecycle tables, `statecharts.ex` comparisons and `coverage.md`; `wgn-reimport` (we-d3u) works in the importer and resolver. Keep any edit to `statecharts.ex` or `coverage.md` to the lines you need.
- Tests: set `MIX_TEST_PARTITION=_wgn_tlaci` and `TEST_PORT=4082` for every mix command. Create and migrate that test database first.


## Browser checks
None: no user-facing change. Ignore the devserve paragraph below.

For a registered app, use `devserve`. It finds the app folder from anywhere in the worktree. If it lists several apps, choose the one under test. For user-facing work, start from this worktree with `DEVSERVE_OWNER=try-it-we-zo6 devserve up`; otherwise use the launch owner wgn-tlaci. Confirm `devserve ls --json` shows this worktree and owner; report unit, URL, database and browser evidence. Report startup or ownership failure rather than improvising a server. For user-facing work, use `walkthrough` to write `builds/we-zo6/walkthrough.json`, seed this preview and run `walkthrough record` against it. Leave the preview running for coordinator close-out; screenshots remain required.
For an unregistered app, use separate ports and a database unique to this worktree. Registration needs operator approval.

## Build loop
Send material blockers to the coordinator with `hc send`. Work until every done criterion holds. Hand off early only near the context limit (above about 85%), at a clean, green point, with a precise list of what remains; a table without its executor is not a stopping point. A partial report must say partial.

## Done when
- `ci.yml` runs the check on pull requests and pushes to main with pinned, checksum-verified, cached tools. The workflow file parses (run `actionlint` if installed; otherwise load it as YAML and say so).
- Shown with command output, locally, using only `JAVA` and `TLA2TOOLS` set to absolute paths (no mise lookup, as on a runner) and the same jar version and checksum the workflow uses: the check exits 0 on the clean tree, and exits 1 with a deliberately broken table row (reverted before commit).
- The report gives the coordinator the exact steps to show the failing job on the pull request, and lists anything about the runner you could not verify locally.
- Gate, from `we_go_next/` with the two env vars above: `MIX_ENV=test mix statecharts` exits 0 and `mix quality` passes with zero warnings.

## Report back
At the standing-rules report path: what changed, evidence, review findings per axis (fixed and open), remaining work, commit SHA(s) if any, and final gate output. Include a `## Try it` block for user-facing work: preview unit, owner and URL; walkthrough JSON path; seed commands with preview database settings; recording command, result and video path. Then send the report path as specified above.
