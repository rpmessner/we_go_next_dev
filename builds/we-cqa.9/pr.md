## Summary

One command now re-checks every TLA+ model against the code it describes, so a change to a state table that drifts from its model fails instead of passing unnoticed.

```text
mix statecharts            (from we_go_next/, MIX_ENV=test)
  for each of the 11 registered models
    run TLC on the model                      # invariants still hold
    if the machine has a StateTable
      model edges  = phase-changing (from, event, to) from TLC's state graph
      table edges  = the same triples from the compiled module's rows/0
      fail on any edge in one and not the other
    else
      record "TLC only" with the reason
  check each table's implementation matrix (effects, guards, order, loops)
  exit nonzero on any mismatch
```

```diff
+we_go_next/lib/mix/tasks/statecharts.ex        # the check
+we_go_next/test/mix/tasks/statecharts_test.exs # the comparison seam
+.agents/skills/check-statecharts/SKILL.md      # when and how an agent runs it
+.claude/skills/check-statecharts               # link, like the two existing skills
+docs/state-machines/coverage.md                # model -> modules -> last confirmed commit
 AGENTS.md                                      # pointer
```

Seven machines are compared edge by edge; four are TLC only because the model abstracts several rows or the machine has no single table (app flow, freshness, question limits, watch).

It does not prove reducer bodies, guard predicates, or same-phase behaviour.

## Try it

```sh
cd we_go_next
MIX_ENV=test mix statecharts
```

Ends with `All 11 models checked; no transition or matrix mismatches.` in about 20 seconds. Needs Java and `tla2tools.jar` from mise.

## Evidence

- **Before:** nothing compared models with code. The comparison test was written first and failed (`compare/2` undefined).
  **After:** clean tree exits 0 (re-run by the coordinator, 19 s). Three planted breaks, each reverted, each exit 1:
  - a table row redirected in one phase 2 machine (PullPipeline) and one we-g18 machine (SyncFlow): reported as `model_only` and `table_only` edges;
  - a transition removed from each model: TLC still passed, the comparison caught it;
  - an invariant broken in a model: `Invariant ResetNeverShown is violated`.
- `mix quality` on the branch: exit 0, 7 features, 636 tests, 0 failures, 7 skipped. Re-run by the publish step.
- **Not verified:** the check is not in CI yet. The proposed line is `MIX_ENV=test mix statecharts`, which needs Java and TLC on the runner.

Existing drift the check surfaced, left unchanged here: `Watch.tla` and the watch table disagree on three transitions, and three defensive rows in the ingest and question tables are not reachable in their models.

## Merge Danger

**Door:** two-way

**Blast Radius:** none

A new mix task, its test, a skill and docs. No application, model or CI change.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
