## Summary

Every pull request and push to main now checks the TLA+ models against the transition tables, before the quality gate.

```diff
 Quality job
   Fetch dependencies
+  Set up Java for TLC          # Temurin 25.0.5, action pinned by commit
+  Cache TLA+ tools             # tla2tools.jar 1.7.4
+  Check statecharts against TLA+ models
+    download the jar if not cached
+    verify its SHA-256
+    MIX_ENV=test mix statecharts
   Run quality gate
```

It is a step in the existing job, not a second job: the check takes about 19 s and reuses the test build. It runs first so a drifted table fails under its own step name.

## Evidence

Nothing to try by hand: the change is CI configuration. The checks on this pull request are the trial.

- **Before:** CI did not run the check; drift was caught only by running it by hand.
  **After, locally, as a runner would** (no mise on PATH, `JAVA` and `TLA2TOOLS` as absolute paths, jar downloaded from the tlaplus 1.7.4 release, checksum matched):
  - clean tree: `All 11 models checked; no transition or matrix mismatches.` exit 0
  - one row of the rules sync table redirected: exit 1 with

    ```
    RulesetFlow WeGoNext.Rules.SyncFlow: {:model_only, {"sync", "succeeded", "done"}}
    RulesetFlow WeGoNext.Rules.SyncFlow: {:table_only, {"sync", "succeeded", "failed"}}
    ```
  - row restored: exit 0
  - an empty cached jar: checksum fails, exit 1 before the check runs
- Re-run by the coordinator on the branch: `MIX_ENV=test mix statecharts` exit 0; `mix quality` exit 0 (7 features, 658 tests, 0 failures, 7 skipped).
- The `actions/setup-java` pin matches tag v5.7.0 (checked against the GitHub API).
- On the hosted runner, on this pull request:
  - [clean run](https://github.com/rpmessner/we_go_next_dev/actions/runs/49212217965): cold download, `tla2tools.jar: OK`, `All 11 models checked; no transition or matrix mismatches.`, quality gate passed, cache saved.
  - [broken-row run](https://github.com/rpmessner/we_go_next_dev/actions/runs/49212953509) (temporary commit `d1f6f7f`, reverted by `6a3e94d`): cache hit, checksum OK, the step failed with exit 1 and the quality gate was skipped:

    ```
    RulesetFlow WeGoNext.Rules.SyncFlow: {:model_only, {"sync", "succeeded", "done"}}
    RulesetFlow WeGoNext.Rules.SyncFlow: {:table_only, {"sync", "succeeded", "failed"}}
    ```
  - The revert leaves no net change to the table. The branch then took main (with the we-rk8 model changes) and the latest run on this pull request is the result.
- The statechart step took about 2.5 minutes on the runner (19 s locally): it compiles the test build that the quality gate then reuses.

## Merge Danger

**Door:** two-way

**Blast Radius:** CI

A download outage for the jar or a corrupt cache entry now fails the Quality job. The fix is to re-run, or delete the `tla2tools-1.7.4` cache entry.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
