# Analysis page projection

`WeGoNextWeb.AnalysisLive.PageState` projects the selected question into five page states:
choose a log, empty scope, running, answered, and stopped. It does not drive the question
lifecycle, make model requests, or resume work on reload. `QuestionRunner` owns that work.

The LiveView reads questions from `analysis.questions`, joined to sessions for the selected
log. URL parameters preserve log, scope and question selection. Saved encounter headings
remain navigable even if there are no current pulls. The default log is the Encounters
page's displayed log, or the newest imported log by filename date. Ordering uses datetime
tuples, not `NaiveDateTime` struct term order (which is not chronological). Selecting a
scope opens a new-question composer there; selecting a question shows only that question's answer.
The composer requires an explicit configured model choice before making a model request.

## Checked rules

For we-cqa.5, the full TLC check reached 145,860 states (no symmetry or VIEW). All eleven
invariants and deadlock checking passed. Earlier checks reached 1,788 states (we-cqa.8)
and 328 states (we-cqa.4):

- No answer text without a log.
- Text belongs to only the selected question.
- Late deltas for another question or a stopped question cannot change the answer.
- An evidence inspector always belongs to a selected answer with a log.
- The active review tab is one of Answer, Evidence, What it checked, or Verdict.
- The picker cannot open without a log.
- A choice is free text, a deterministic Tool binding, or a guided Playbook binding.
- Every selected question has an explicit night, encounter, pull, or mechanic scope.
- A follow-up composer retains the selected parent.
- An open picker remembers the selected question and scope.
- Cancel restores exactly the position and review/composer state from which it opened.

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

## Follow-ups and navigation (we-cqa.5)

Questions have an immutable nullable parent foreign key. A follow-up inherits the parent's
exact scope; cross-scope/cross-session-log attempts and unscoped questions fail before a
runner starts. Creation atomically stores the child and its ancestor text/answer context.
Prior answers are explicitly unverified context, never new Tool evidence. The existing
`Analysis.ask` default (a new session per ask and an explicit model choice) is unchanged;
parent identity is independent of session identity. No runner/lifecycle/provider code changed.

The tree indents children and grandchildren under their parent, while the breadcrumb links
night → encounter → pull/recorded mechanic → ancestor questions → current question. Navigation
and reload show one selected answer. Saved mechanic scopes remain named even without a new
mechanic entry point. Current selection is URL-backed; depth indentation is capped on small
screens, but full ancestry remains in the breadcrumb.

Picker return state is data in the pure table, not a LiveView conditional. Same-selection
background snapshots preserve an open picker or choice; navigation to a different scope,
question or log resets them. A failing regression test caught the previous behavior where
a background question snapshot silently closed the picker. Shared historical sessions also
match Tool-message occurrences (not merely distinct signatures), so identical calls on
another question cannot multiply this answer's page counts.

The original app-flow model was also rerun: 73 states / 166 steps, all four rules and
deadlock checking passed. Its Death Recap / Back rule is exercised against the actual external
route, stable death anchor and return question URL in both LiveView and browser tests. The
Analysis projection deliberately does not duplicate Phoenix router state or question execution.

## External entries and dock (we-cqa.7)

The page table adds `enter_picker`, stores an allowlisted `origin`, and emits
`return_to_origin` on external Cancel. Same-selection snapshots preserve that origin;
changing log/scope/question resets it. Internal pickers still restore their local review state.
The [app-flow model](../app-flow/README.md) checks external origin/scope/identity transitions;
the [dock model](../analysis-entry/README.md) checks its separate read-only projection.
The original full Analysis projection TLC check was rerun unchanged: 145,860 states,
all eleven invariants and deadlock checking pass. The entry mode reuses the merged picker,
but hides the history tree and empty-scope introduction so it is visible immediately at 390px.

## Answer Markdown (we-cqa.14)

`AnswerMarkdown` is a stateless projection of the page's accumulated text and recorded
Tool evidence. `earmark_parser` supplies the AST; recursive HEEx components own all markup.
Headings, emphasis, paragraphs, nested lists and code render without passing model HTML or
attributes to the browser. Raw HTML wrappers and unsupported nodes are inert; their text
children remain visible. Markdown links do not create external navigation, and images do
not load. Only known evidence citations create buttons, using the existing Tool-level
`AnswerReview` lookup rather than inventing an exact row match.

Both saved and streaming answers use this projection. Unfinished emphasis stays literal;
an empty final list marker stays visible until its content arrives. Code blocks retain
literal markers. No lifecycle state, event, effect, or buffering policy changed, so this
addition needs no new state machine or TLA+ model. Renderer tests exercise every prefix of
a mixed Markdown/HTML example; the existing page-state properties still cover selection,
late deltas and stopped questions.

The fixture `test/fixtures/analysis/sszorak_pull_5.md` is the final assistant text from
question `d0519f30-80bd-4312-bb76-e25f053b665d`, selected read-only from `analysis.messages`.
LiveView tests use the saved shape and exercise citations inside lists and emphasis.
`test/features/analysis_markdown_test.exs` captures answered and streaming states at desktop
and 390px, plus nested lists, the answer's end and the evidence inspector. Screenshots go
to `/tmp/briefs/wgn-markdown-shots/`; run with `MIX_TEST_PARTITION=_md TEST_PORT=4044` and
the chromium shim on `PATH` after `MIX_ENV=test mix assets.build`.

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
MIX_ENV=test MIX_TEST_PARTITION=_answer mix run --no-start -e '
  alias WeGoNextWeb.AnalysisLive.PageState, as: M
  File.write!("../docs/state-machines/analysis-page/implementation-matrix.md", M.matrix())
  File.write!("../docs/state-machines/analysis-page/implementation.mmd", M.diagram())'
```

Browser evidence requires `mix assets.build` first. Run tests with the chromium shim on
`PATH`, `MIX_TEST_PARTITION=_answer`, and `TEST_PORT=4043`. Screenshots are written to
`/tmp/briefs/wgn-analysis-shots/` by `test/features/analysis_test.exs`.
