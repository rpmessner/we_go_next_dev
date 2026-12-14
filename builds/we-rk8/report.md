# we-rk8 — statechart drift

Branch `fix/we-rk8-statechart-drift`, clean. `94da59a74988ad7c7b602345a1cdcd297bc77ccc` contains the tested inputs; after checking that commit, `2e2722219b08980323a82d8d7289813ce204eec2` records coverage. No push, PR or ticket closure. No changes to `file_watcher.ex` or tool lookup. No Herdr test terminals or preview.

## Six decisions

Paths below are under `we_go_next/lib/we_go_next/` unless noted.

| Finding | Right side and evidence | Resolution |
|---|---|---|
| rotating/watch → tracking | Code. `file_watcher.ex:93–94,168–173,257–258` accepts an eligible selection in any phase and forgets the monitor. `a new selection during rotation discards the pending reply` holds the rotation at the task boundary, calls watch and delivers a late reply. | Allow Select during rotation, including a newer candidate than the pending file. |
| idle_off/directory → directory | Code. `file_watcher.ex:137–140,276–283`; `watch_directory imports logs created after watching starts` now asserts idle_off before the command, then directory and an actual rotation. | Directory can rearm after stop/expiry and resets quiet time. |
| idle/expire → idle_off | Model. `file_watcher.ex:56–90,148–155,359–366`: boot idle has no directory, restore either stays idle or selects, and idle timeout is infinity. `an idle watcher never arms expiry, even when the deadline is due` probes the adapter. | Removed only the unreachable expired branch, retained the total ignore row and regenerated both table artifacts. `idle has no expiry deadline before a watch is armed` failed with idle_off and disable before the change, now passes. |
| busy/complete → failed | Code. `file_ingest.ex:36–42,112–127,132–135` interprets outer success as complete, even after marking a failed projection. `successful parsing with a failed projection completes in failed` traces the actual run/4 caller: syncing, complete, pending true → failed, writers 0, [:fail]. | Finish distinguishes failed from done, preserving replay on failure. Removed the ingest exclusion. |
| calling_tool/budget_exceeded → limit_hit | Model. `analysis/question_lifecycle.ex:16,186–187` requires request regime; `analysis/question_runner.ex:392–399,492–514,561–564,647–661` gates streams on pending model, checks spend before tools, and checks admission after returning to thinking. | Keep both regime guards to stop model and timer, plus close a question lease, if dispatch ever delivers an unexpected crossing. |
| calling_tool/api_error/question → failed | Model. Same tool guard; `analysis/question_runner.ex:406–413,456–478,509–530` records Codex tools externally and converts local worker failure into a tool result, not API error. | Keep defensive cleanup for inconsistent question snapshots. Both question exceptions now match only the specific guards and destinations and remain matrix-checked. |

Watch now compares phase-changing edges in both directions. `PartialFailure` models the file claim before backoff (`file_watcher.ex:227–240,318–343`), separate from outright failure. Restart is process recreation, not a lifecycle event. The coverage document explains the projection and all exclusions. No invariant or config weakened.

## Standards

Reviewed against `023e6694fd3611d84de502c13c3b7bf4a8dcdfd5` in this session. No Critical/Important findings. Kept the state-machine skeleton: the idle decision belongs to the table, not an adapter conditional. Generated matrix and diagram lose exactly one row/edge. Test trace is scoped to one caller and destroyed in after. No declined items.

## Spec

Ready. All six decisions above, eight tables compared, three TLC-only machines (app-flow, freshness, question-limits). Narrowed the previous broad question filter and labelled old TLC chart snapshots in the READMEs. No outstanding findings. Historical visualization regeneration outside the requested model/matrix scope was not assessed.

## Risk

Ready. Only runtime delta is the unarmed idle expiry row. Level 4 evidence: actual init and poll callback with a zero deadline returns `{{:timeout, :idle}, :infinity, :expire}`; enabled expiry, stale replies, rotation and boot restore tests pass. No persistence, wire or task scheduling changes. No open findings. No live WoW or dev database checks, per scope.

## Gates

From `we_go_next/`, `MIX_TEST_PARTITION=_wgn_watchdrift TEST_PORT=4081 MIX_ENV=test`; created and migrated `we_go_next_test_wgn_watchdrift`. Main checkout `docket check`: valid, no errors. `git diff --check` clean.

Negative control: temporarily restricted Directory to idle, then reverted before committing. `mix statecharts` output:

```text
Watch.cfg: TLC OK, 38 distinct states
** (Mix) state-machines/watch/Watch WeGoNext.FileWatchLifecycle: {:table_only, {"idle_off", "directory", "directory"}}
exit=1
```

Final HEAD `MIX_ENV=test mix statecharts` (counts, in order):

```text
PullPipeline.cfg: TLC OK, 46 distinct states
Dock.cfg: TLC OK, 44 distinct states
Spec.cfg: TLC OK, 145860 distinct states
Chart.cfg: TLC OK, 9 distinct states
AppFlow.cfg: TLC OK, 262 distinct states
FileIngest.cfg: TLC OK, 307 distinct states
Spec.cfg: TLC OK, 22 distinct states
Spec.cfg: TLC OK, 7 distinct states
Spec.cfg: TLC OK, 2326 distinct states
QuestionLifecycle.cfg: TLC OK, 275 distinct states
Codex.cfg: TLC OK, 1331 distinct states
RulesetFlow.cfg: TLC OK, 8 distinct states
Watch.cfg: TLC OK, 42 distinct states
All 11 models checked; no transition or matrix mismatches.
statecharts exit=0
```

Final `mix quality`:

```text
3697 mods/funs, found no issues.
Finished in 72.5 seconds (2.1s async, 70.3s sync)
7 features, 662 tests, 0 failures, 7 skipped
exit=0
```

Zero compiler/Credo warnings. Expected runtime logs from failure-path tests: `:ingest_busy`, `:killed`, `:eisdir`. No remaining implementation work; coordinator owns publication and ticket closure.
