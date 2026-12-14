## Summary

The statechart check had six recorded differences between a TLA+ model and its transition table. Each is now settled from what the running code can actually do. The watch machine moves from "TLC only" to a full two-way comparison.

| Difference | Who was right | What changed |
| --- | --- | --- |
| Watch: selecting a log while rotating | Code | Model allows Select during rotation |
| Watch: watching a folder again after stop or expiry | Code | Model allows Directory from `idle_off` and resets quiet time |
| Watch: expiry while idle | Model | Table row `idle/expire/expired → idle_off` removed: idle never arms the timer |
| File ingest: `busy/complete → failed` | Code | Model's Finish ends in `failed` when a projection failed inside a successful write |
| Question: `calling_tool/budget_exceeded → limit_hit` | Model | Row kept as a guard, reason recorded |
| Question: `calling_tool/api_error → failed` | Model | Row kept as a guard, reason recorded |

```diff
 mix statecharts
-  watch/Watch.tla            TLC only, 38 states
+  watch/Watch.tla            compared both ways, 42 states
-  file-ingest exclusion      any busy/complete row
+  file-ingest exclusion      none
-  question exclusion         any calling_tool api_error or budget_exceeded row
+  question exclusion         the two exact guard rows, still matrix-checked
```

The only runtime change is the removed idle expiry row, which the watcher could not reach.

## Evidence

Nothing to try by hand: no screen or command changes behaviour.

- **Before:** `Watch.cfg: TLC OK, 38 distinct states`, not compared with its table; three rows excluded by broad filters.
  **After:** `Watch.cfg: TLC OK, 42 distinct states` and `All 11 models checked; no transition or matrix mismatches.` exit 0 (re-run by the publish step).
- Negative control: restricting Directory to idle again gives exit 1 with `{:table_only, {"idle_off", "directory", "directory"}}`; reverted.
- New tests, one per code-side claim:
  - `a new selection during rotation discards the pending reply`
  - `watch_directory imports logs created after watching starts` now asserts it starts from `idle_off`
  - `an idle watcher never arms expiry, even when the deadline is due`; `idle has no expiry deadline before a watch is armed` failed before the row was removed
  - `successful parsing with a failed projection completes in failed`
- `mix quality` on the branch: exit 0, 7 features, 662 tests, 0 failures, 7 skipped (re-run by the publish step).
- Reviewer notes, not blocking: the file-ingest test observes the lifecycle step with an Erlang trace session because `run/4` does not return the final phase; and a successful write whose projection failed ends the ingest in `failed`, which is existing behaviour now written into the model.
- **Not verified:** a live WoW session. No model invariant or config was weakened; the two question rows are argued unreachable from the dispatch code, not proven by a test.

## Merge Danger

**Door:** two-way

**Blast Radius:** watcher

If something did deliver an expiry to an idle watcher, it is now ignored instead of switching the watcher off.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
