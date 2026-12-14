## Summary

A boss cast that finished used to count as a missed kick whether or not anyone was meant to stop it. Now a miss needs two things: the log shows the cast starting and finishing, and a mechanic in the catalog says the cast must be interrupted.

```text
classify(window, rules)
  player kick landed                         -> kick
  completion with no matching cast start     -> non_actionable
  completion, rule says must_interrupt       -> miss
  completion, no rule or optional rule       -> non_actionable
```

```diff
 silver.interrupt_opportunity
+  cast_started_ms            # set only when the cast start was seen
 gold.dim_encounter
+  silver_interrupt_derivation_version   # 2; older rows read as needing reimport
 silver projection
-  watches the fixed interrupt spell list
+  watches that list plus the pull's catalog interrupt spells; de-duplicates repeated events
 gold.fact_failure (missed interrupt)
-  any watched completion
+  matched window + required rule only        # derivation 3 -> 4
 encounter page, Interrupt Coverage tab and the Analysis `interrupts` Tool
+  one shared classifier: kick, miss, non_actionable, with excluded completions counted
```

Actionability is judged against the current catalog at read time, not frozen at import, so changing a rule and rebuilding changes the count.

## Try it

A preview is running with two test encounters built from the same six real log lines, differing only in the rule:

- http://127.0.0.1:4121/encounters/we23-required?tab=interrupts : Spew Venom, 2 opportunities, 1 interrupted, 1 missed kick, "Required interrupt failures: 1".
- http://127.0.0.1:4121/encounters/we23-optional?tab=interrupts : 1 opportunity, 1 interrupted, 0 missed, "Non-actionable completions excluded: 1".

## Evidence

- **Before:** on the six-line real slice (`interrupt_outcomes_real_slice.txt`, from the 2026-09-06 archive), the three new seam tests fail: no start evidence, a friendly Call Lightning completion counted, optional rule still a failure.
  **After:** two silver rows (one completed Spew Venom window, one Kick), Call Lightning excluded, feeding the slice twice still gives two rows; required rule gives one raid failure, `must_interrupt: false` gives none; a legacy row without a start never becomes a miss.
- `mix quality` on the branch: exit 0, 7 features, 638 tests, 0 failures, 7 skipped; zero compile warnings, Credo clean. Re-run by the publish step.
- Screenshots (before, required, optional) and a walkthrough recording were reviewed but are not embedded: this repository is public and the captures show a real player name.

## Merge Danger

**Door:** two-way

The migration only adds two nullable columns.

**Blast Radius:** interrupts

- Every imported pull reads stale for interrupts until its log is force-reimported; a gold-only rebuild cannot recover cast starts. Reimport needs the log files to be findable, which is what we-roy is fixing for the restored database.
- Missed-kick counts drop to zero wherever no catalog mechanic requires the interrupt. No live rule was added here.
- Overlaps PR 20 in the encounter page and document modules; the second to merge needs main merged in first.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
