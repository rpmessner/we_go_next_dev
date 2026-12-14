# we-cqa.9 — statechart guard

Branch `feat/we-cqa.9-statechart-guard`, clean. Commits `afdb98dc6b40125abc1720252f9e0eb90398ec82` (task and tests), `ba2c3069935ee1073586cd35a848a3ae61862a5a` (skill, link, coverage, AGENTS pointer). No push, PR, CI edits, app/model changes, child sessions or terminals. Ticket in progress for coordinator close; main checkout `docket check`: valid, no errors.

**Proposed CI line** (from `we_go_next/` with dependencies, Java and TLC 1.7.4 available): `MIX_ENV=test mix statecharts`. Uses installed mise locations or absolute `JAVA` and `TLA2TOOLS` overrides. All Mix runs here used `MIX_TEST_PARTITION=_wgn_tlaguard TEST_PORT=4073`.

The state-machine-skeleton principle led to using compiled `rows/0`, not Elixir source or diagrams. `Mix.Tasks.Statecharts` compares distinct phase-changing `(from,event,to)` triples in both directions with action-labelled TLC graphs. Separate matrix checks protect all eight tables including effects, guards, ordering and loops. This does not prove reducer bodies, guard predicates or same-phase model equivalence. `docs/state-machines/coverage.md` records unchanged model/table input commit `f1991d753daa15c34b61373fd7cad5cbb67e34a7` and projection boundaries. The app-flow/question-lifecycle phase 2 symlinks are counted once.

## Clean run: `MIX_ENV=test mix statecharts` (exit 0)

Paths under docs/state-machines unless noted; W = WeGoNext, Web = WeGoNextWeb.

| Model | Modules | Method | TLC distinct states | Result |
|---|---|---|---:|---|
| ../ai-analysis/statecharts/pull-pipeline/PullPipeline.tla | W.Tonight.PullPipeline | Compared | 46 | Pass |
| analysis-entry/Dock.tla | Web.AnalysisLive.DockState | Compared | 44 | Pass |
| analysis-page/Spec.tla | Web.AnalysisLive.PageState | Compared; full invariants, Chart for phase edges | 145860 / 9 | Pass |
| app-flow/AppFlow.tla | Web.TonightLive, Web.EncounterLive.Show, Web.FailureLive.Index, Web.AnalysisLive.Index | TLC only: navigation spans pages, no single table | 262 | Pass |
| file-ingest/FileIngest.tla | W.FileIngest.Lifecycle | Compared; Finish requires ready | 307 | Pass |
| fingerprint/Spec.tla | W.Bronze.FingerprintLifecycle | Compared | 22 | Pass |
| freshness/Spec.tla | W.Freshness, W.Gold.RebuildEncounter | TLC only: classifier and serialized writes, no table | 7 | Pass |
| question-limits/Spec.tla | W.Analysis.Budget, W.Analysis.QuestionLifecycle | TLC only: active request and spend abstract multiple rows | 2326 | Pass |
| question-runner/QuestionLifecycle.tla | W.Analysis.QuestionLifecycle, W.Analysis.QuestionRunner | Compared, union Claude / Codex | 275 / 1331 | Pass |
| ruleset-flow/RulesetFlow.tla | W.Rules.SyncFlow | Compared | 8 | Pass |
| watch/Watch.tla | W.FileWatchLifecycle, W.FileWatcher | TLC only: adapter Restart and Tick combine several operations; selection restrictions differ. Matrix checked separately | 38 | Pass (not equivalence) |

## Planted failures, then reverted

Comparison seam red first: `mix test test/mix/tasks/statecharts_test.exs` → 2 tests, 2 failures (`compare/2` undefined); green after implementation, then added positive control: 3 tests, 0 failures. An extra `--no-start` probe isn't supported by this repo's Phoenix test helper (endpoint required); normal Mix test passes.

1. Redirected PullPipeline's waiting/encounter_start and SyncFlow's rebuild/succeeded destinations to failed together. `MIX_ENV=test mix statecharts` output excerpts, exit 1 (also reported both matrix changes):

```
ai-analysis/statecharts/pull-pipeline/PullPipeline WeGoNext.Tonight.PullPipeline: {:model_only, {"waiting", "encounter_start", "in_progress"}}
ai-analysis/statecharts/pull-pipeline/PullPipeline WeGoNext.Tonight.PullPipeline: {:table_only, {"waiting", "encounter_start", "failed"}}
state-machines/ruleset-flow/RulesetFlow WeGoNext.Rules.SyncFlow: {:model_only, {"rebuild", "succeeded", "done"}}
state-machines/ruleset-flow/RulesetFlow WeGoNext.Rules.SyncFlow: {:table_only, {"rebuild", "succeeded", "failed"}}
```

2. Restored tables, removed ImportedShortReset and Rebuild from the respective `Next` disjunctions. Both models still passed TLC; comparison alone rejected them. Same command, exit 1:

```
PullPipeline.cfg: TLC OK, 42 distinct states
RulesetFlow.cfg: TLC OK, 7 distinct states
** (Mix) ai-analysis/statecharts/pull-pipeline/PullPipeline WeGoNext.Tonight.PullPipeline: {:table_only, {"importing", "imported_short_reset", "skipped"}}
state-machines/ruleset-flow/RulesetFlow WeGoNext.Rules.SyncFlow: {:table_only, {"rebuild", "succeeded", "done"}}
```

3. Restored Next, set skipped card to shown. Same command, exit 1:

```
** (Mix) PullPipeline (PullPipeline.cfg) TLC exit 12
Error: Invariant ResetNeverShown is violated.
```

Restored before commits. `git diff --exit-code` against base for model/config and application inputs passed.

## Review against f1991d7

**Standards:** No open Critical/Important findings. Fixed DOT capture ordering during integration; unsupported edge labels now fail closed. Skill is command reference, verified AGENTS → Claude symlink → SKILL.md → coverage retrieval, no delegated reps. No new runtime state or dependencies.

**Spec:** All 11 canonical models registered, including both question regimes. Planted omissions and redirected rows above show the gate isn't relying on matrix snapshots alone. Open findings for coordinator (existing model boundaries, not changed):

- Watch.tla:8 excludes rotating from Select; file_watch_lifecycle.ex:30 accepts `rotating/watch/candidate → tracking`. Watch.tla:12 permits Directory only from idle; table line 14 also allows `idle_off/directory/always → directory`. Watch.tla:36 precludes idle Tick; line 33 defines `idle/expire/expired → idle_off` even though the adapter need not arm that timer. Consider reconciling the first two with actual watch commands. Not treated as a passing equivalence check.
- FileIngest.tla:25–28 has ready Finish or generic Fail; file_ingest/lifecycle.ex:21 has defensive `busy/complete/always → failed`. QuestionLifecycle.tla:54,107,180 does not reach Codex calling_tool or a Claude API error/budget crossing there; analysis/question_lifecycle.ex:74,78,89 has `calling_tool/budget_exceeded → limit_hit` and `calling_tool/api_error/question → failed`. These rows are matrix-only, not evidence of a runtime bug.

**Risk:** No persistence, wire, runtime or CI edits. Shared ignore rules still ignore unrelated files (`git check-ignore`); skill symlink tracked mode 120000. Level 4: ran committed task with isolated TMPDIR and asserted no `statecharts-*` residue; `scratch-clean`, `model-and-code-inputs-unchanged`, clean git status. DOT format tied to TLC 1.7.4. No remaining build work; coordinator owns follow-up and publication.

## Final gate output

```
MIX_ENV=test mix statecharts
All 11 models checked; no transition or matrix mismatches.
exit=0
mix quality
3644 mods/funs, found no issues.
Finished in 63.4 seconds (4.1s async, 59.3s sync)
7 features, 636 tests, 0 failures, 7 skipped
exit=0
```

Zero compile warnings and zero Credo warnings. Existing failure-path tests log runtime warnings for `:ingest_busy`, `:killed` and `:eisdir` (file_watcher_test.exs:297 and tonight_replay_test.exs:20). No UI change or preview.
