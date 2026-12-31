---
name: check-statecharts
description: Use when changing WeGoNext.StateTable, a transition table, a TLA+ model or TLC config, or investigating model_only, table_only or matrix_changed failures.
---

# Check statecharts

CI runs this check in the Quality job on pull requests and pushes to `main`. To reproduce it from `we_go_next/`, set the worktree's test partition and port, then run:

```sh
MIX_ENV=test mix statecharts
```

Use installed mise Java and `http:tla2tools@1.7.4`, or set `JAVA` and `TLA2TOOLS` to absolute executable and jar paths. No app server or database is needed.

- **TLC failure:** trace the first violated invariant or deadlock back to its model action. Record the config and shortest trace shown.
- **`model_only` / `table_only`:** match the reported `(from, event, to)` against the TLA+ action and compiled `rows/0`. Report unintended drift with the model line and table row. Don't weaken the model to clear the gate.
- **`matrix_changed`:** review guards, effects, row order and same-phase events too. Regenerate the matrix only for an intentional change using that machine's README.
- **New model:** register it in `Mix.Tasks.Statecharts` and [coverage](../../../docs/state-machines/coverage.md). If no faithful transition mapping exists, give the TLC-only reason.

Require exit 0 and a state count for every listed configuration. For changed models or tables, record the tested commit in coverage after checking its committed inputs. Report TLC-only cases separately from compared transitions.
