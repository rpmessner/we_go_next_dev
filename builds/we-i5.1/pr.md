## Summary

The encounter page's Mechanics tab now says who each boss spell hit, which expected spells never showed up in the pull, and can mute damage nobody could have avoided. All three come from the stored encounter document (schema 3), not from live queries.

```diff
 encounter document (schema 2 -> 3)
   observed_mechanics
     mechanics[]
+      observed.top_players[]     # up to 3, ranked by damage, hits, applications, name
+    missing_evidence[]           # catalog spells for this boss with no observation in the pull
   pull_review
     damage_taken_spells[]
+      classification             # same public taxonomy fields the mechanic rows carry

 Mechanics tab
   Damage taken
+    rows classed "suppressed" render muted; totals unchanged
   Encounter spells
+    "Top affected players" under each spell
+  Missing evidence               # new section; states that absence is not a failure
```

- The catalog lookup now respects a mechanic's `valid_from`/`valid_until` at pull start; before, it matched on boss alone.
- A stored schema 1 or 2 document still opens, shows the stale banner with "Rebuild the encounter document", and keeps its old row labels.
- No silver or gold fact changes and no derivation stamp bump. Every stored document reads stale until `mix wgn.rebuild_documents` runs.

## Try it

A preview is running with one real Nymrissa Wavecaller pull slice:

- http://127.0.0.1:4120/encounters/raid-catalog-435?tab=mechanics : under Swirling Whirlpools, three players, the top one with fewer hits but more damage than the second. Scroll down to Missing evidence: four spells, including both Iceblade Flurry ids.
- http://127.0.0.1:4120/encounters/background-demo?tab=mechanics : Abyssal Rain muted and tagged "Unavoidable / background". This page is made-up: no catalog entry uses that class yet.

## Evidence

- **Before:** `mechanic_rows_test.exs` on the real slice: top players nil, 0 missing, classification nil. `encounter_live_show_test.exs`: the muted-row and schema 2 stale tests fail.
  **After:** the same tests pass. Top players are Saveenó 2 hits / 1,099,346, Wispless 3 / 1,049,520, Zuthere 1 / 569,598; 4 missing, 2 observed.
- `mix quality`, re-run by the coordinator on the branch: exit 0, 7 features, 640 tests, 0 failures, 7 skipped; zero compile warnings, Credo clean.
- Screenshots and a walkthrough recording were taken at 1440 and 390 wide and reviewed, but are not embedded: this repository is public and the captures show real player names.

## Merge Danger

**Door:** two-way

Reverting restores schema 2; documents rebuilt in between would then read stale and need one more rebuild.

**Blast Radius:** documents

Every stored encounter document shows the stale banner until rebuilt. Sibling branch `feat/we-23-interrupt-outcomes` touches the same page and document module; whichever merges second needs main merged in first.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
