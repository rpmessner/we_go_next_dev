# Statechart guard coverage

Run `MIX_ENV=test mix statecharts` from `we_go_next/`. Last confirmed input commit for **every row**: `f1991d753daa15c34b61373fd7cad5cbb67e34a7`. Paths are relative to this directory. The phase 2 app-flow and question-lifecycle links point to the canonical files below.

| Model | Modules | Check and distinct TLC states |
|---|---|---|
| `../ai-analysis/statecharts/pull-pipeline/PullPipeline.tla` | `WeGoNext.Tonight.PullPipeline` | Compared, 46. Old-rule completion covers both check outcomes. |
| `analysis-entry/Dock.tla` | `WeGoNextWeb.AnalysisLive.DockState` | Compared, 44. |
| `analysis-page/Spec.tla` | `WeGoNextWeb.AnalysisLive.PageState` | Compared, 145860 full; `Chart.cfg` (9) for phase edges only. |
| `app-flow/AppFlow.tla` | `WeGoNextWeb.TonightLive`, `WeGoNextWeb.EncounterLive.Show`, `WeGoNextWeb.FailureLive.Index`, `WeGoNextWeb.AnalysisLive.Index` | TLC only, 262. Cross-page navigation has no single transition table. |
| `file-ingest/FileIngest.tla` | `WeGoNext.FileIngest.Lifecycle` | Compared, 307. Start chooses import, sync or reimport; Finish requires readiness. The defensive not-ready completion fallback has no Finish edge. |
| `fingerprint/Spec.tla` | `WeGoNext.Bronze.FingerprintLifecycle` | Compared, 22. |
| `freshness/Spec.tla` | `WeGoNext.Freshness`, `WeGoNext.Gold.RebuildEncounter` | TLC only, 7. Serialized writes and a classifier, not a StateTable. |
| `question-limits/Spec.tla` | `WeGoNext.Analysis.Budget`, `WeGoNext.Analysis.QuestionLifecycle` | TLC only, 2326. Admission and spend span several rows; the model's active request is not a question phase. |
| `question-runner/QuestionLifecycle.tla` | `WeGoNext.Analysis.QuestionLifecycle`, `WeGoNext.Analysis.QuestionRunner` | Compared, union of Claude (275) and Codex (`Codex.cfg`, 1331). Excludes `calling_tool` API error and budget crossings: Codex has no local tool phase and Claude models neither event there. |
| `ruleset-flow/RulesetFlow.tla` | `WeGoNext.Rules.SyncFlow` | Compared, 8. Sync and Rebuild succeed; Fail reports failure. |
| `watch/Watch.tla` | `WeGoNext.FileWatchLifecycle`, `WeGoNext.FileWatcher` | TLC only, 38. Restart spans adapter restore and selection, Tick combines time and expiry, and the model restricts selection during rotation and directory entry after stop. Matrix still checked. |

## What a pass means

TLC checks the same-name production configs, plus Codex. Legacy configs intentionally violate invariants; chart views never replace full checks. Compared rows use TLC 1.7.4 action-labelled DOT edges and compiled `rows/0`, in both directions, as distinct **phase-changing** `(from, event, to)` triples. The Analysis page's snapshot can select any phase independently of the rest of the page, so its smaller chart suffices for those edges.

A separate byte comparison against each existing implementation matrix covers all eight tables, including same-phase events, guards, effects and row order. Neither check proves guard or reducer implementations, IO, or behavior outside the model bounds. Keep the property and adapter tests.
