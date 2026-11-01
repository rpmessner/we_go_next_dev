# Question runner

`QuestionLifecycle.tla` models the question and its runner (up, down, or lost).
`Regime` selects Claude's per-request limits or Codex's whole-question limits.
The old `docs/ai-analysis/statecharts/question-lifecycle/` model/chart paths are
compatibility symlinks here. The generated table matrix and diagram stay there.

## Regimes

- **Claude:** the existing five properties are unchanged. Budget counts completed
  requests; one Tool may be outstanding. Its result is recorded even after Cancel
  or timeout. The last request is answer-only. Continue waits for that result.
- **Codex:** budget counts reported question tokens. A crossing atomically stops
  the abstract run and closes its Tool lease. Cancellation closes access too.
  Tool reads are scoped to the question's Analysis session. CLI-owned Tool
  completions are recorded independently of model-request counting. Cost is
  unknown, not zero or API-price spend.
- Both retain the ten-minute timer, one Continue, explicit Retry, and durable
  verdicts. Retry/Continue re-arm the timer. `StartFailed` moves draft to failed
  without paid work; the adapter stores the startup failure reason. Boot recovery
  also fails orphaned drafts, including legacy empty snapshots. Drafts now persist
  their initial kind/budget before starting the runner. Agent Retry keeps that
  budget and ensures the original prompt is present; built-in Retry is explicitly
  ignored (run it again from the picker), preserving `BuiltinNeverCallsModel`.
  Recovery never starts paid work; it fails an interrupted question and closes
  its lease. Terminal runners stop when no locally owned Tool is outstanding.
  An old empty Codex draft uses the configured token allowance, or zero if none
  is configured, so recovery cannot invent an allowance or block boot.

## Verification

[TLC, Claude](tlc-report.md) and [TLC, Codex](codex-tlc-report.md) check the original
five invariants, `DraftIsUnpaid`, `NoStrandedDraft`, stopped-runner quiescence, `CancelStopsToolAccess`,
`BudgetExceededStopsRun`, `NoFabricatedCost`, and deadlock freedom. The Codex graph
exceeds the renderer's 500-state chart budget; TLC still checks every invariant.
The [chart](chart.mmd) depicts the Claude graph. The SVG is the earlier Claude
rendering; use Mermaid/table artifacts for the current source.

Seeded ExUnit traces check both regimes after every prefix, including snapshot
round trips. Real official Codex app-server tests use only the probe's local HTTP
stubs with empty test homes. Integration/browser tests exercise the actual leased
MCP endpoint, Tool audit, transcript, token crossing, cancellation, timeout,
owner loss, and unknown-cost display. No live question is part of the tests.

The model abstracts DB writes (including the failure reason) as atomic, token crossings as a saturated count,
and cost as a classification, not an invoice. Reported tokens can overshoot a
real cap before the CLI reports them; the runtime stops at the first report.
The model does not prove upstream admission control, network cancellation/refunds,
HTTP parsing, lease-token entropy, or API response content. Endpoint and adapter
tests cover those local boundaries. A read admitted before revocation may finish
and is still audited; new admission after revocation is denied.

## Regenerate

From the repo root, use fresh output directories:

```sh
TLA2TOOLS=/tmp/claude-1000/statechart-tools/tla2tools.jar JAVA=/usr/bin/java \
  ~/.claude/skills/statechart/scripts/statechart \
  docs/state-machines/question-runner/QuestionLifecycle.tla \
  --view docs/state-machines/question-runner/view.ts --out /tmp/question-claude-new

TLA2TOOLS=/tmp/claude-1000/statechart-tools/tla2tools.jar JAVA=/usr/bin/java \
  ~/.claude/skills/statechart/scripts/statechart \
  docs/state-machines/question-runner/QuestionLifecycle.tla \
  --config docs/state-machines/question-runner/Codex.cfg \
  --view docs/state-machines/question-runner/view.ts --out /tmp/question-codex-new
```

API spend/attempt admission has a companion [budget model](../question-limits/README.md).
It starts at `thinking`, after startup: draft failure/recovery admits no request,
changes no spend and uses the existing Retry admission path, so it is unchanged.
The original four TLC fixes remain in this lifecycle; their runtime tests now also
cover every running timer state and every state's late Tool recording explicitly.

Runtime details and coordinator-only Q1 commands: [agent loop](../../ai-analysis/agent-loop.md).
Use `Registry.whereis_name/1` for runner discovery: `Registry.lookup/2` may retain
a dead pid until its partition handles the exit.
