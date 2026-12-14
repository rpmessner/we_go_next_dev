# we-g3h — Forever imports without a parser change

`Importer.import_log/2` imported one Taragaman the Hungerer kill from the 1,316-line CRLF snapshot of `WoWCombatLog-121326_220536.txt` (SHA-256 `4525329facfe1aa1850ebe2445ddd356a9793416324d0c59abdd6b1bbf48e681`). Only `we_go_next_test_wgn_forever` was used. The same assertions passed on the checked-in LF extract, `we_go_next/test/fixtures/forever_ragefire_chasm.txt` (lines 1–2 and 1180–1262). No dev import, Settings change, client write, preview or terminal creation.

Gold: 2733, 2026-12-13 22:12:49.724–22:13:03.423 (-5), success. The log reports 13,692 ms, not the timestamp difference of 13,699 ms. As for retail, the importer labels wall time UTC rather than converting the offset. Silver: one player, Aughra, ten talents, 2,063 damage done, 412 taken, zero player deaths. All 26 UNIT_DIED targets in the file were creatures. PARTY_KILL is inside the pull; the killing Earth Shock (213, 34 overkill) and boss UNIT_DIED occur 2 and 10 ms after END. The total counts only events inside the boundary.

## Differences

Retail references: coordinator's current header, `beloren_dives_141.txt`, `raid_catalog_435.txt`, and the verified advanced-block semantics in AGENTS.md. These samples do not establish universal field values.

| Field | Retail | Forever | Status |
|---|---|---|---|
| Header | v22, advanced 1, build 12.1.5, project 1 | v22, advanced 1, build 1.60.1, project 18; no release channel | Works; fixed here: pending catalog metadata, not parser code |
| START / END | e.g. 3182, difficulty 15, size 17, instance 2913; result and ms on END | Same layout: 2733, 1, 5, 389; END 1,13692. Size isn't observed roster. | Works |
| Zone | ZONE_CHANGE is lightweight; instance on START | 389 Ragefire Chasm on both. `Instances`/`Dungeons` lack RFC metadata; no challenge map ID proved. | Works; proposed ticket for name lookup if needed |
| Combatant class/spec | No separate class read; known spec e.g. 64 at index 25 (event = 0) maps to class | 1489 in same slot survives into silver. `WowClass` returns nil for both class and role. The log alone doesn't establish its meaning. | Proposed ticket: verify against known Forever character/spec data before mapping |
| Talents / gear | Triples then PvP tuple then nested gear (18 entries in sampled retail combatant) | 10 triples, `(0,0,0,0)`, 19 gear entries including empty slots. Both paths read talents, not gear. | Works for supported fields |
| GUIDs | Player-realm-hex, Creature-…-NPC-spawn, zero sentinel | `Player-6936-00683A3E`, `Creature-0-7054-389-95503-11520-00001F5C8B`, same zero sentinel | Works |
| Advanced block | 19 fields; swing source, spell target | Source 210/210 SWING_DAMAGE; target 155/155 SPELL_DAMAGE and 20/20 SPELL_PERIODIC_DAMAGE. LANDED target 210/210, not a second hit. | Works |
| Skips and event coverage | Header skipped; START/END scanned separately. ZONE_CHANGE, SWING_DAMAGE_LANDED and other event-specific tails need not be fully decoded. | 1,313/1,316 events after those three exclusions, 77 in pull. Compared ordered types, applicable source/target GUIDs, spell IDs and damage/heal amounts against raw columns; no mismatch. No dropped combat type. | Works |
| Pull edge | Completed byte ranges only | Final hit outside END; don't interpret pull damage as boss HP depleted. | Proposed ticket: assess late lethal events across flavors before changing semantics |

## Changes and review

- `ddbafdda2c1313be35c5da8a8328dd7881f76a44` parser and importer coverage. This checkout uses `CombatLogParser` directly; no `log_reader.ex` exists.
- `14a8a7def82e00b8cf9ccc9e6d4b0e59c5b5af7f` `Forever.info/0`, catalog test and `docs/OPERATIONS.md`. No mechanics added.
- Standards against `f1991d753daa15c34b61373fd7cad5cbb67e34a7`: native seam plus sandboxed importer, fixture checked against original lines, diff check clean. Fixed test-only Decimal comparison by summing scoped persisted rows.
- Spec: existing parser and importer already worked. Metadata assertion failed on nil/empty values before implementation. No positive death assertion would be faithful. No Critical or Important findings open.
- Risk: additive log project key distinct from kit client constant. No wire, database, projection, concurrency or retail code changes. Not evaluated: multi-player Forever pulls, player death, pet ownership or flavor-wide mapping beyond this sample.

## Verification

Focused: 19 tests, 0 failures. Pre-change production baseline (new parser test present, before the importer test): 7 features, 634 tests, 1 failure, 7 skipped. `AnalysisStartupTest:85` passed on focused rerun. Suspect numeric pending ID 26 matching `Archive-090626.txt` through `Analysis.Startup.resolve_log` filename fallback (selected imported id 25); reported separately to coordinator. Propose deterministic regression coverage outside this build. Initial cold Zig fmt exited 26; isolated compiler scratch via worktree `_build` for warm-up.

Final gate from `we_go_next/`: `MIX_TEST_PARTITION=_wgn_forever TEST_PORT=4074 MIX_ENV=test MISE_ZIG_VERSION=0.15.2 mix quality` exited 0. Zero compiler warnings and Credo issues. Existing failure-path tests logged runtime warnings `:eisdir`, `:ingest_busy`, `:killed`; these are not compiler warnings. `docket check` valid; branch clean. Ready for coordinator review.

```text
3618 mods/funs, found no issues.
Finished in 63.3 seconds (2.4s async, 60.8s sync)
7 features, 635 tests, 0 failures, 7 skipped
```
