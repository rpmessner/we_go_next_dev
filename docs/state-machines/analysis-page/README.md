# Analysis page projection

`WeGoNextWeb.AnalysisLive.PageState` projects the selected question into five page states:
choose a log, empty scope, running, answered, and stopped. It does not drive the question
lifecycle, make model requests, or resume work on reload. `QuestionRunner` owns that work.

The LiveView reads questions from `analysis.questions`, joined to sessions for the selected
log. URL parameters preserve log, scope and question selection. Saved encounter headings
remain navigable even if there are no current pulls. The default log is the Encounters
page's displayed log, or the newest imported log by filename date. Ordering uses datetime
tuples, not `NaiveDateTime` struct term order (which is not chronological). Selecting a
scope starts a new question there; selecting a question shows only that question's answer.
The composer explicitly chooses the approved Opus 5.5 model before making a paid request.

## Checked rules

For we-cqa.4, TLC reached 328 states and 5,704 steps. All five invariants and deadlock checking passed:

- No answer text without a log.
- Text belongs to only the selected question.
- Late deltas for another question or a stopped question cannot change the answer.
- An evidence inspector always belongs to a selected answer with a log.
- The active review tab is one of Answer, Evidence, What it checked, or Verdict.

The review region lives as `tab` and `inspector` in the pure page context. Selection resets
review surfaces when changing questions. The adapter reads stored Tool results only; it never
re-runs evidence queries. Citations open the recorded rows for the named Tool (not an invented
exact row match); individual death rows link to stable GUID/time anchors in Death Recap.
The recap route validates the return question and log before offering Back to the answer.
Verdicts use the existing recording Tool and now retain an explicit nullable question foreign
key, preserving historical verdicts. Raw paging cursors stay behind the raw-call disclosure.

`AnalysisPageStateTest` tests these rules over seeded random selection, snapshot and delta
sequences. It also checks the generated matrix and diagram. LiveView tests cover database
restoration, scope placement, log isolation, validation and the real runner with stubbed HTTP.
The browser test uses the same runner and captures empty, running, streaming, answered,
reloaded, narrow and failed views in the app's dark theme.

The model leaves out answer content (text presence and ownership stand in for it), SQL,
PubSub delivery timing, question execution and paid provider behavior. Snapshot actions
represent navigation, reload or a persisted lifecycle update. The chart hides self-transitions.
The picker and Tonight pull-pipeline remain outside this ticket; external recap navigation
is exercised through LiveView and browser tests, not simulated as question execution.

## Regenerate

From the repository root, use a fresh output directory:

```sh
TLA2TOOLS=/tmp/claude-1000/statechart-tools/tla2tools.jar JAVA=/usr/bin/java \
  ~/.claude/skills/statechart/scripts/statechart \
  docs/state-machines/analysis-page/Spec.tla \
  --view docs/state-machines/analysis-page/view.ts --out /tmp/analysis-page-check
```

From `we_go_next/`, without starting the app:

```sh
MIX_ENV=test MIX_TEST_PARTITION=_analysis mix run --no-start -e '
  alias WeGoNextWeb.AnalysisLive.PageState, as: M
  File.write!("../docs/state-machines/analysis-page/implementation-matrix.md", M.matrix())
  File.write!("../docs/state-machines/analysis-page/implementation.mmd", M.diagram())'
```

Browser evidence requires `mix assets.build` first. Run tests with the chromium shim on
`PATH`, `MIX_TEST_PARTITION=_analysis`, and `TEST_PORT=4035`. Screenshots are written to
`/tmp/briefs/wgn-analysis-shots/` by `test/features/analysis_test.exs`.
