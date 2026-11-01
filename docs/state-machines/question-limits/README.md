# Reported API budget admission

Companion to the [question lifecycle](../question-runner/README.md). The four
original TLC fixes already exist there: reserve the last turn for an answer,
time out every running state, record late Tools in every state, and wait for
an outstanding Tool before Continue.

`Spec.cfg` checks all 2,326 states, six invariants and deadlock freedom without
VIEW or symmetry. `Chart.cfg` is a diagram-only quotient; the chart hides other
questions' spend and self-transitions. The full check, not the chart, is evidence.

| Rule | Runtime verifier |
|---|---|
| AttemptsWithinCap | `QuestionLifecycleTest`: admitted-attempt random traces; `QuestionRunnerTest`: failed HTTP attempts consume the cap |
| AdmissionChecksAllCaps | `BudgetTest`: random spend boundaries; runner integration: other questions' session/night spend |
| FinalRequestIsAnswerOnly | Lifecycle random traces plus runner's last-request `tool_choice: none` assertion |
| ReportedUsageNotDoubleCounted | Runner: $5 stop → Continue → $5.000288 total from cumulative reports plus completion |
| SpendNeverForgotten | Runner: legacy transcripts, partial/cancelled usage and cross-question sums |
| ContinueKeepsNightCap | Budget and runner tests: one Continue, unchanged night cap |

The model counts attempts, including failed requests, separately from the original
lifecycle's completed-turn counter. Retry preserves both spend and attempts.
Continue retains usage, doubles the total allowance ($10/session, 80 requests),
and re-arms ten minutes once. It cannot raise the $50 night cap. A night uses the
Analysis page's imported log identity, not the calendar day on which an archived
log happens to be analysed.

API dollars come from reported tokens at standard Opus 5.5 rates, including cache
TTL breakdowns. Rates and source are in `Analysis.Budget`. Integer microdollars
round up once per cumulative request report. Subscription questions retain null
cost, stay out of the dollar sum, and are counted and explained as exclusions.
Their wall/token limits and per-question lease remain unchanged.

These are **reported-usage limits**, not a provider invoice guarantee: a report
may overshoot a cap, concurrent requests may already be admitted, and cancelling
cannot recover unreported upstream usage. The model abstracts token pricing into
small spend units and leaves concurrency, IO, cancellation and Tool completion to
the existing lifecycle model and integration tests. Historical external MCP chats
without recorded API usage cannot be reconstructed from these tables.

## Reproduce

From the repo root, use a fresh output directory:

```sh
TLA2TOOLS=/tmp/claude-1000/statechart-tools/tla2tools.jar JAVA=/usr/bin/java \
  ~/.claude/skills/statechart/scripts/statechart \
  docs/state-machines/question-limits/Spec.tla \
  --view docs/state-machines/question-limits/view.ts --out /tmp/question-limits-new
```

Add `--config docs/state-machines/question-limits/Chart.cfg` for the diagram only.
Browser tests: `test/features/analysis_limits_test.exs`, `_limits` partition,
`TEST_PORT=4045`, chromium shim on PATH. Chromium treats 4045 as an unsafe port;
`test_helper.exs` adds a test-only `--explicitly-allowed-ports=4045` exception.
Screenshots: `/tmp/briefs/wgn-limits-shots/` (desktop and 390px per state).
