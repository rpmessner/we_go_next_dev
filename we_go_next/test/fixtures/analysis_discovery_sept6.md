# Sept 6 discovery fixture

Source: `Archive-WoWCombatLog-090626_103607.txt`, SHA-256
`f4c3032b6dab40bd5c443ea6ee3c42f05f6111d39a89966f316c3f86f51f5938`.
Same source as `docs/ai-analysis/reference-set/README.md`.

`analysis_discovery_sept6.txt` preserves original lines and order from all eight
Twin Fangs pulls, including encounter boundaries and `COMBATANT_INFO`. It keeps:

- The first damage hit per player per pull for Toxic Fumes `1294976` and Eternal
  Venom `1290480`. This preserves the 23-player/every-pull signal without checking
  in 92,237 repetitive lines. Their fixture damage totals are samples, not full
  pull totals.
- All player damage hits for Corrosive Spit `1293295` and Corrosive Eruption
  `1306876`, to preserve sparse-target clusters and a catalog-exclusion control.
- Same-spell `SPELL_CAST_SUCCESS`, if present. None exist for these four ids.

The adjacent JSON oracle was summed independently with Python `csv.reader`:
spell id column 9, player target GUID column 5, damage amount column 31, and
suffix in the last column (zero-based, including event type). The fixture test
runs the NIF → silver projector → test database → registered Tool boundary and
checks these literal totals. Fumes/Venom each hit all 23 players in every pull;
Spit's same-source/timestamp clusters have at most three targets. ST does not
mean a mechanic is sparse across the raid: Eternal Venom is ST but reaches all
players. No avoidability inference is made.

The optional `DiscoveryRealLogTest` replays the full original three-spell damage
observations into the isolated test database. Its independently summed full-log
oracles are Fumes 33,726 hits / 1,744,791,708 damage; Venom 58,511 /
1,080,211,035; Spit 147 / 37,082,626. It checks the actual five-second executor
boundary and bounded continuation pages. Run with `ANALYSIS_REAL_LOG` pointing
to the original log. The fixture does not contain death observations; synthetic
context tests verify killing-blow counts separately.
