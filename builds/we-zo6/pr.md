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
- **Not verified yet:** the hosted runner itself (Java setup, cold download, cache save and restore). The first run on this pull request shows it. The coordinator will then push one temporary commit that breaks a table row, record the failing run, and revert it; both run links will be added here.

## Merge Danger

**Door:** two-way

**Blast Radius:** CI

A download outage for the jar or a corrupt cache entry now fails the Quality job. The fix is to re-run, or delete the `tla2tools-1.7.4` cache entry.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
