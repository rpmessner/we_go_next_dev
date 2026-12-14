## Summary

A WoW Forever combat log imports through the existing parser and importer with no code change to either. This PR adds the proof and records what the log established.

```diff
 we_go_next/test/fixtures/
+  forever_ragefire_chasm.txt        # 85 real lines: header, one Taragaman the Hungerer kill
 we_go_next/test/we_go_next/
+  forever_log_test.exs              # parser: boundaries, events, advanced block
   importer_test.exs
+    imports the Forever fixture: one encounter, roster, damage rows
 lib/we_go_next/game_data/raids/forever.ex   (info only, no mechanics)
-  current_build: nil, combat_log_version: nil, zone_ids: []
+  current_build: "1.60.1", combat_log_version: 22, combat_log_project_id: 18, zone_ids: [389]
 docs/OPERATIONS.md
+  "WoW Forever logs": same import steps as retail, and what the sample showed
```

| Compared with retail | Result |
|---|---|
| Header | Same log version 22; build 1.60.1, project 18 |
| Encounter start/end lines | Same layout |
| GUIDs, advanced block (swing = source, spell = target) | Same |
| Combatant info | Same slots; spec slot holds 1489, which maps to no retail class or role |
| Event coverage | No combat event type dropped or misread in the sample |

## Evidence

- **Before:** the catalog assertion failed on nil build, nil log version and empty zone list. Parser and importer tests passed as soon as written: nothing needed fixing.
  **After:** importing the fixture gives one Taragaman the Hungerer kill (encounter 2733, 13.692 s, success), one player with ten talents, 2,063 damage done, 412 taken, no player deaths.
- `mix quality` on the branch: exit 0, 7 features, 635 tests, 0 failures, 7 skipped; zero compile warnings, Credo clean. Re-run by the publish step.
- Nothing to try in the app: no screen changes and nothing was imported into the dev database.
- **Not verified:** a pull with several players, a player death, pet ownership, and what 1489 in the spec slot means. One solo 14-second kill is the whole sample.

## Merge Danger

**Door:** two-way

**Blast Radius:** none

Tests, a fixture, catalog metadata and docs only. Retail code paths are untouched.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
