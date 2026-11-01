# Analysis entry navigation

Canonical model for `we-cqa.7`. The former `docs/ai-analysis/statecharts/app-flow/` model,
config, view, Mermaid and SVG paths are compatibility symlinks here. Both current charts
were rendered with Pele 1.9.0.

- Tonight's Ask why enters the shared picker at the card's exact pull, not the whole night.
- Encounter detail enters at its imported pull. Submit returns to that pull with the new
  question docked; Cancel returns to the original URL, including the selected tab/panel.
- Failures is cross-log. Ask about this mechanic retains the mechanic and boss, then asks for
  an explicit imported log. Selecting that log opens the same picker. Cancel at either step
  restores the date-filtered Failures URL. No default log silently broadens the investigation.
- A docked question opens full Analysis with the same question identity and pull scope.
- Analysis-origin pickers retain their existing in-page Cancel restoration behavior.

Origin is data, not a history state. `PageState` owns picker origin and returns a
`return_to_origin` effect; the LiveView adapter navigates. `AnalysisEntry` allowlists local
Tonight, Failures and encounter-detail URLs, rejecting external redirects. Entry mode focuses
the existing picker instead of burying it below the history tree on small screens.

TLC: 262 states / 907 steps, ten rules plus deadlock checking pass. The chart has 9 states /
21 arrows. It hides menu-to-Tonight and same-screen dock selections, not any entry/Cancel
path. Question identifiers and scope are data not shown in the chart. The check uses no VIEW
or symmetry reduction. See `report.md` and `tlc.out`.

Rules map to seeded table/URL tests in `analysis_entry_state_test.exs`, real route tests in
`analysis_entry_test.exs`, and existing follow-up/recap tests. Browser tests exercise all
three origins, exact return filters/tabs, explicit log choice, dock states and identity-preserving
full-page navigation. All model/provider transport in entry tests is stubbed; navigation
never asks a question by itself.

The model leaves out question execution, warehouse freshness and answer content. The
[question runner](../question-runner/README.md), [Analysis page](../analysis-page/README.md)
and [dock projection](../analysis-entry/README.md) cover those separate state boundaries.

```sh
TLA2TOOLS=/tmp/claude-1000/statechart-tools/tla2tools.jar JAVA=/usr/bin/java \
  ~/.claude/skills/statechart/scripts/statechart \
  docs/state-machines/app-flow/AppFlow.tla \
  --view docs/state-machines/app-flow/view.ts --out /tmp/app-flow-check-new
```
