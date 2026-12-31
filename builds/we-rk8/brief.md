# Brief: we-rk8

## Standing rules
- You are a build session. Your coordinator is the Claude Code session in Herdr terminal t1bn. Read `hc --skill` before driving terminals.
- Work only in /home/rpmessner/dev/games/wow-addons/wgn-watchdrift on fix/we-rk8-statechart-drift. One writer per worktree. Start no child agents unless this brief explicitly authorizes them.
- Never push, open a PR or merge. Commit policy: granular commits authorized here. The coordinator owns publication.
- Use only the ticket repo's offline ticket and document commands: `docket`, run in the main checkout /home/rpmessner/dev/games/wow-addons/we_go_next_dev (see the `tickets` skill's Ticket tool rule). Never run a tracker's service verbs or start its units. Never run `docket question`, `docket hold`, `docket release` or `docket go` on the real repo from a build. Use a scratch repo for probes.
- Never run `hc` with `XDG_RUNTIME_DIR` changed.
- Never stop or restart herdr-core or quit Herdr. Never interrupt or kill a terminal you did not start. Terminal removal belongs to the coordinator: stop your own test sessions with `hc kill`, one plain command per line, and list their addresses in the report. Send only to your coordinator or your own authorized children.
- If a guard refuses a command, read the refusal. If it states the accepted form, use that form; otherwise do not route around it in any form, and report the exact command and refusal. Run `git commit` as its own command with `git -C <literal path>`, never chained after `cd` or other commands.
- A question for Ryan goes to the coordinator: `hc send t1bn "[we-rk8 question] <question, options and recommendation>"`. Then wait for the answer in your own terminal; do not guess on anything that changes what gets built. If delivery fails, retain the question and report the blocker; silence is not an answer.
- Write your report to /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-rk8/report.md, not inside this worktree. Then run `hc send t1bn "[we-rk8 report] /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-rk8/report.md"`. A failed send does not erase the report: retain its path for recovery.
- If the coordinator re-announces its address, use that address for subsequent questions and reports.

## Goal
Every difference the statechart check recorded between a TLA+ model and its implemented transition table is settled: for each one, either the model or the code is shown to be right and the other is changed, or the row is kept as a guard with a written reason. Afterwards `MIX_ENV=test mix statecharts` passes with no unexplained exception, and the watch machine is compared mechanically if a faithful mapping now exists.


## Read first
- `AGENTS.md` in the worktree and `.agents/skills/check-statecharts/SKILL.md`.
- `docket show we-rk8` (main checkout) for the acceptance list.
- `builds/we-cqa.9/report.md` in the main checkout, lines 60-66: the exact findings with model lines and table rows. Verify each against the current files before acting; line numbers may have moved.
- `docs/state-machines/coverage.md`, `docs/state-machines/watch/`, `file-ingest/`, `question-runner/` (models, configs, implementation matrices, READMEs).
- `we_go_next/lib/we_go_next/file_watch_lifecycle.ex`, `file_watcher.ex`, `file_ingest/lifecycle.ex`, `analysis/question_lifecycle.ex`, `analysis/question_runner.ex`, `lib/mix/tasks/statecharts.ex`, and their tests.


## Tickets
we-rk8. Start with `docket update <id> --status in_progress` for each unclaimed ticket in /home/rpmessner/dev/games/wow-addons/we_go_next_dev.
The coordinator creates new tickets in the main checkout and closes them after verification. Report discovered work rather than creating tickets here.

## Skills
- `check-statecharts` (project skill) for every model or table change.
- `tdd` at the lifecycle seam for any behaviour change: a `step` call (phase, event, context in; phase and effects out). Where you claim a defensive row is reachable, write the adapter-level test that reaches it first.
- `principles` (state-machine-skeleton) for vocabulary; `diagnosing-bugs` if a disagreement turns out to be a real code fault.

- `verify-before-claiming` before writing the report.
- `code-review` on your diff against 023e6694fd3611d84de502c13c3b7bf4a8dcdfd5: Standards then Spec (the tickets above), plus Risk for persistence, wire formats, public APIs, shared config or concurrency. Run axes in this session, without subagents. Fix Critical and Important findings, then re-run the gate.

## Decisions already made
- The six findings to settle (from the we-cqa.9 report):
  1. Watch: the model excludes rotating from Select; the table accepts `rotating/watch/candidate → tracking`.
  2. Watch: the model permits Directory only from idle; the table also allows `idle_off/directory/always → directory`.
  3. Watch: the model precludes an idle Tick; the table defines `idle/expire/expired → idle_off`.
  4. File ingest: defensive `busy/complete/always → failed` has no Finish edge in the model.
  5. Question lifecycle: `calling_tool/budget_exceeded → limit_hit` is not reached in the model.
  6. Question lifecycle: `calling_tool/api_error/question → failed` is not reached in the model.
- For each, decide from evidence in the running code (which adapter call can deliver that event in that phase; a test or trace that shows it, or a proof from the adapter that it cannot). Do not edit a model only to make the check pass, and do not delete a table row only to match a model.
- If the code can really reach the transition, the model is wrong: add it to the model and keep its invariants passing. If the code cannot reach it, either remove the row (with tests still green) or keep it as a guard and record the reason in coverage. If a model invariant breaks once the transition is added, that is a finding about the code: stop and send it as a question with the trace.
- Any change to what the application does at runtime beyond removing an unreachable row is a question for the coordinator first, with the trade-off.
- Tooling: `tla2tools.jar` and Java are mise-managed; do not install anything. If a tool is missing, ask.


## Scope and boundaries
- Allowed: the three models and their configs, implementation matrices and READMEs under `docs/state-machines/`; the three lifecycle modules and their adapters and tests under `we_go_next/`; `lib/mix/tasks/statecharts.ex` and its tests (for example to move watch from TLC only to compared); `docs/state-machines/coverage.md`.
- Off limits: other machines' models and tables; `.github/` (sibling build); application features; the dev database and the WoW log folders.
- Sibling builds running now: `wgn-tlaci` (we-zo6) adds `MIX_ENV=test mix statecharts` to `.github/workflows/ci.yml` and may touch the skill text or the task's tool lookup; `wgn-reimport` (we-d3u) verifies the moved-log resolver and may make narrow fixes in `importer.ex`, the resolver and `file_watcher.ex`. Keep `file_watcher.ex` edits narrow and name them in the report.
- Tests: set `MIX_TEST_PARTITION=_wgn_watchdrift` and `TEST_PORT=4081` for every mix command. Create and migrate that test database first.


## Browser checks
None: no user-facing change. Ignore the devserve paragraph below.

For a registered app, use `devserve`. It finds the app folder from anywhere in the worktree. If it lists several apps, choose the one under test. For user-facing work, start from this worktree with `DEVSERVE_OWNER=try-it-we-rk8 devserve up`; otherwise use the launch owner wgn-watchdrift. Confirm `devserve ls --json` shows this worktree and owner; report unit, URL, database and browser evidence. Report startup or ownership failure rather than improvising a server. For user-facing work, use `walkthrough` to write `builds/we-rk8/walkthrough.json`, seed this preview and run `walkthrough record` against it. Leave the preview running for coordinator close-out; screenshots remain required.
For an unregistered app, use separate ports and a database unique to this worktree. Registration needs operator approval.

## Build loop
Send material blockers to the coordinator with `hc send`. Work until every done criterion holds. Hand off early only near the context limit (above about 85%), at a clean, green point, with a precise list of what remains; a table without its executor is not a stopping point. A partial report must say partial.

## Done when
- The report has one row per finding (six): which side was right, the evidence (test name, trace or adapter reasoning with file and line), and what changed.
- The three acceptance lines of we-rk8 hold. `docs/state-machines/coverage.md` reflects the result, with the tested commit recorded as the skill requires; the watch row says compared, or says TLC only with a reason that is still true.
- Shown with command output: `MIX_ENV=test mix statecharts` exits 0 on the final tree with a state count for every configuration; and for one changed machine, a deliberately reintroduced disagreement makes it exit 1 (reverted before commit).
- Gate, from `we_go_next/` with the two env vars above: `MIX_ENV=test mix statecharts` exits 0 and `mix quality` passes with zero warnings.

## Report back
At the standing-rules report path: what changed, evidence, review findings per axis (fixed and open), remaining work, commit SHA(s) if any, and final gate output. Include a `## Try it` block for user-facing work: preview unit, owner and URL; walkthrough JSON path; seed commands with preview database settings; recording command, result and video path. Then send the report path as specified above.
