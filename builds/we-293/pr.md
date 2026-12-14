## Summary

Starting an Analysis session with the id of a log that is not imported yet could open a different log, because the id fell through to filename matching and happened to appear in another file's name. The test that guards this only failed when row ids lined up that way.

```diff
 resolve log parameter
   value is a number
     imported log has that id         -> that log
+    another catalogued row has it    -> not selectable; list the choices
-    otherwise                        -> filename fragment match
+    no row has it                    -> filename fragment match (unchanged, e.g. 090626)
   value is not a number              -> filename fragment match
```

The resolver was at fault, not the test. `docs/ai-analysis/tracer-contracts.md` gains one sentence saying an id in the catalogue wins over a filename fragment.

## Evidence

- **Before:** with the imported file renamed to contain the pending row's id, `analysis_startup_test.exs:85` fails every time: the prompt opens "Log id: 1" where it should say "No Analysis session started".
  **After:** passes; a second test pins the documented fragment case (`090626` with no row of that id still selects the archive). Seeds 1 to 20: 20 of 20 runs pass, 12 tests each.
- `mix quality` on a freshly dropped and recreated database: exit 0, 7 features, 642 tests, 0 failures, 7 skipped. Re-run by the publish step.
- Nothing to try in the app: no screen changes.

## Merge Danger

**Door:** two-way

**Blast Radius:** analysis

Only how the Analysis startup prompt picks a log from its `log` argument. One extra indexed lookup when a number matches no imported log.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
