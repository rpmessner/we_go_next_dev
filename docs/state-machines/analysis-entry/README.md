# Encounter Analysis dock

`DockState` projects a URL-selected question into closed, empty, running, answered or stopped.
It never starts a runner. `EncounterLive.Show` resolves the imported pull and log, reads only
questions with that exact pull scope, subscribes while open, and runs the table effects.
Wrong-question and terminal deltas cannot change the preview. Closing unsubscribes.

The dock sits beside encounter content on desktop and below its header at narrow widths.
Tabs preserve `analysis=<question id>`; Close removes only the dock selection. An empty dock
lists saved pull questions. Open full analysis preserves both log and question identity.
The bounded plain-text preview deliberately leaves Markdown, citations, controls and verdicts
to the full Analysis page. It is not another answer renderer.

`Dock.tla` checks 44 states / 440 steps: known phases, no text without a selection, text
ownership, ignored late/wrong-question deltas and deadlock freedom. Seeded ExUnit traces test
these rules against the real pure table. The generated `dock-matrix.md` and `dock.mmd` must
match that table. Navigation, reload, scope isolation and model-free built-ins are LiveView
tests; browser tests use page objects and stub model transport.

The model abstracts text to presence and database/PubSub snapshots to atomic reads. It does
not prove provider behavior, network delivery, SQL correctness or answer content.

```sh
TLA2TOOLS=/tmp/claude-1000/statechart-tools/tla2tools.jar JAVA=/usr/bin/java \
  ~/.claude/skills/statechart/scripts/statechart \
  docs/state-machines/analysis-entry/Dock.tla \
  --view docs/state-machines/analysis-entry/view.ts --out /tmp/dock-check-new
```

From `we_go_next/`, regenerate the implementation artifacts without starting the app:

```sh
MIX_ENV=test MIX_TEST_PARTITION=_entry mix run --no-start -e '
  alias WeGoNextWeb.AnalysisLive.DockState, as: M
  File.write!("../docs/state-machines/analysis-entry/dock-matrix.md", M.matrix())
  File.write!("../docs/state-machines/analysis-entry/dock.mmd", M.diagram())'
```

Browser evidence: `test/features/analysis_entry_test.exs` writes desktop and 390px screenshots
to `/tmp/briefs/wgn-entry-shots/`. Build assets first, then run with the chromium shim on
`PATH`, `MIX_TEST_PARTITION=_entry` and `TEST_PORT=4046`.
