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

For we-cqa.8, the full TLC check reached 1,788 states (no symmetry or VIEW). All seven
invariants and deadlock checking passed. The earlier we-cqa.4 check reached 328 states:

- No answer text without a log.
- Text belongs to only the selected question.
- Late deltas for another question or a stopped question cannot change the answer.
- An evidence inspector always belongs to a selected answer with a log.
- The active review tab is one of Answer, Evidence, What it checked, or Verdict.
- The picker cannot open without a log.
- A choice is free text, a deterministic Tool binding, or a guided Playbook binding.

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
The Tonight pull-pipeline remains outside this ticket; external recap navigation
is exercised through LiveView and browser tests, not simulated as question execution.

## Built-in picker (we-cqa.8)

The first eight research questions are data in `BuiltInQuestions`: title, allowed scopes,
Tool binding or Playbook binding, and an explicit caveat. Four use recorded deterministic
Tools, including `wipe_cause`; four require the operator's model choice and the existing
`between-pulls` Playbook. Low-performer and padding methods use `damage_done` and its authored
target catalog, not invented DPS/parse rankings. No scope silently expands to another log.
Missing medallion pulls explain why the Tool cannot run; they never fall back to a model.
The deterministic renderer preserves unknown/stale states and prominently labels a bounded
first page incomplete when truncated. It does not invent a full-coverage answer.

Keep Playbook additions small: all active global bodies are returned by `start_session` in
one bounded Tool envelope. A large extra global Playbook exceeded the result cap; the
existing startup tests caught that regression. The concise method extends the existing
Playbook instead.

The full model exceeds the statechart tool's 500-state drawing budget. `chart.mmd` is a
**diagram-only** quotient using `Chart.cfg` / `ChartView` (phase and picker). It hides tab,
inspector and text self-transitions. It is not the correctness check: `Spec.cfg` checks all
invariants over the full state space without VIEW. The generated implementation matrix and
diagram retain every actual table row.

## Regenerate

From the repository root, use a fresh output directory:

```sh
TLA2TOOLS=/tmp/claude-1000/statechart-tools/tla2tools.jar JAVA=/usr/bin/java \
  ~/.claude/skills/statechart/scripts/statechart \
  docs/state-machines/analysis-page/Spec.tla \
  --view docs/state-machines/analysis-page/view.ts --out /tmp/analysis-page-check
```

For the diagram only, rerun the same command with
`--config docs/state-machines/analysis-page/Chart.cfg --out /tmp/analysis-page-chart`.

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
