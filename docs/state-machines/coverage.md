# Statechart guard coverage

Run `MIX_ENV=test mix statecharts` from `we_go_next/`. Last confirmed input commit for **every row**: `94da59a74988ad7c7b602345a1cdcd297bc77ccc`. Paths are relative to this directory. The phase 2 app-flow and question-lifecycle links point to the canonical files below.

| Model | Modules | Check and distinct TLC states |
|---|---|---|
| `../ai-analysis/statecharts/pull-pipeline/PullPipeline.tla` | `WeGoNext.Tonight.PullPipeline` | Compared, 46. Old-rule completion covers both check outcomes. |
| `analysis-entry/Dock.tla` | `WeGoNextWeb.AnalysisLive.DockState` | Compared, 44. |
| `analysis-page/Spec.tla` | `WeGoNextWeb.AnalysisLive.PageState` | Compared, 145860 full; `Chart.cfg` (9) for phase edges only. |
| `app-flow/AppFlow.tla` | `WeGoNextWeb.TonightLive`, `WeGoNextWeb.EncounterLive.Show`, `WeGoNextWeb.FailureLive.Index`, `WeGoNextWeb.AnalysisLive.Index` | TLC only, 262. Cross-page navigation has no single transition table. |
| `file-ingest/FileIngest.tla` | `WeGoNext.FileIngest.Lifecycle` | Compared, 307. Start chooses import, sync or reimport; Finish maps to complete, including failed projections inside successful writer results. |
| `fingerprint/Spec.tla` | `WeGoNext.Bronze.FingerprintLifecycle` | Compared, 22. |
| `freshness/Spec.tla` | `WeGoNext.Freshness`, `WeGoNext.Gold.RebuildEncounter` | TLC only, 7. Serialized writes and a classifier, not a StateTable. |
| `question-limits/Spec.tla` | `WeGoNext.Analysis.Budget`, `WeGoNext.Analysis.QuestionLifecycle` | TLC only, 2326. Admission and spend span several rows; the model's active request is not a question phase. |
| `question-runner/QuestionLifecycle.tla` | `WeGoNext.Analysis.QuestionLifecycle`, `WeGoNext.Analysis.QuestionRunner` | Compared, union of Claude (275) and Codex (`Codex.cfg`, 1331). Two defensive `calling_tool` transitions are matrix-only (below). |
| `ruleset-flow/RulesetFlow.tla` | `WeGoNext.Rules.SyncFlow` | Compared, 8. Sync and Rebuild succeed; Fail reports failure. |
| `watch/Watch.tla` | `WeGoNext.FileWatchLifecycle`, `WeGoNext.FileWatcher` | Compared, 42. Includes selection during rotation, directory entry after stop and partial failures. |

## Adapter boundaries

- **Watch:** Select → watch, Return → success, Fail → failure and phase-changing Tick → expire. PartialFailure claims the result before backoff, unlike Fail. Restart is TLC-only: `FileWatcher.init/1` recreates the process in idle and restore may select a file; no table event jumps from the old phase. Idle has `logs_dir: nil`, so `timers/2` never arms expiry there. The table ignores that pair. Directory entry resets the clock even after expiry.
- **Question budget:** `QuestionLifecycle` admits local tools only under `:request` (`:tool_budget`). `QuestionRunner` accepts stream usage only with `pending: :model`, checks response spend before starting tools, and checks admission again in thinking after `tool_returned`. Neither regime can deliver `budget_exceeded` in `calling_tool`. Keep both guards to stop the timer and model (and revoke a question lease) rather than ignore a crossing if dispatch changes.
- **Question API error:** Codex records external tool results without changing phase. Local worker errors, including DOWN, become `tool_returned` with error results, not `api_error`. Keep the `:question` failure row to revoke the lease and stop work if an inconsistent snapshot ever pairs that regime and phase. Only these exact guard/destination combinations are excluded; the matrix still checks their effects.

## What a pass means

TLC checks the same-name production configs, plus Codex. Legacy configs intentionally violate invariants; chart views never replace full checks. Compared rows use TLC 1.7.4 action-labelled DOT edges and compiled `rows/0`, in both directions, as distinct **phase-changing** `(from, event, to)` triples. The Analysis page's snapshot can select any phase independently of the rest of the page, so its smaller chart suffices for those edges.

A separate byte comparison against each existing implementation matrix covers all eight tables, including same-phase events, guards, effects and row order. Neither check proves guard or reducer implementations, IO, or behavior outside the model bounds. Keep the property and adapter tests.
