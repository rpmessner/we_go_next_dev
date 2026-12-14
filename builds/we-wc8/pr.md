## Summary

CI has failed on main since the Codex adapter landed: seven tests launch the real `codex` CLI against an offline stub, and the runner has no `codex`. Every pull request inherits the failure.

```diff
 steps:
   Set up BEAM
   Set up Zig
+  Install Codex CLI        # npm install --global @openai/codex@0.174.0
   Cache dependencies
   Run quality gate         # mix quality
```

The version is pinned to the one the tests pass with locally.

## Evidence

- **Before:** main run 49188091373 → `633 tests, 7 failures`, all `Codex exited without a completed answer` (`CodexTest`, `CodexRunnerTest`, one analysis feature test).
  **After:** the Quality check on this pull request.

Nothing to try by hand: the change only affects the GitHub runner.

## Merge Danger

**Door:** two-way

**Blast Radius:** CI

The runner now downloads one npm package per run. The tests use an offline stub, so no account or key is involved.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
