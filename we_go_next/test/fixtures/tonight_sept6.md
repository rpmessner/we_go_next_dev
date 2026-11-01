# Tonight replay: Sept 6 full night

Source: `Archive-WoWCombatLog-090626_103607.txt`, read-only Sept 6, 2026 archive. Eighteen pulls: Nymrissa, Sszorak, and Twin Fangs. Tonight hides two short resets; Twin Fangs has seven wipes and one kill.

The fixture contains original boundaries, COMBATANT_INFO, player death markers and their preceding ten seconds of incoming damage, Feign Death evidence, and each hostile NPC's maximum-HP and last-HP observation lines. Original log order is preserved. Newlines are normalized to LF. This is not a full damage/healing or survival-window fixture.

Regenerate from the repository root (`SOURCE` is the read-only archive path):

```sh
python3 scripts/extract_tonight_fixture.py "$SOURCE" /tmp/tonight-deaths.txt --all-bosses
python3 scripts/boss_health_oracle.py "$SOURCE" we_go_next/test/fixtures/tonight_sept6.txt /tmp/tonight-deaths.txt > /tmp/boss-health-oracle.json
python3 scripts/boss_health_oracle.py "$SOURCE" we_go_next/test/fixtures/boss_health_sept6.txt > we_go_next/test/fixtures/boss_health_sept6_oracle.json
```

Combined Tonight fixture SHA256: `22c0671ac5d6a0d2165a3adbcca3fdb31daf8852571e7c36d4367f2080f039c2`.
The smaller `boss_health_sept6.txt` fixture retains just boundary and max/last health evidence for the pull-grain projection comparison. Its JSON oracle is produced independently of the NIF and Elixir projector. Oracle percentages are observed HP ratios, not kill-normalized values.

`TonightReplayTest` exercises the bronze → silver → gold/document pipeline in a partitioned test database. Eternal Venom is the all-deaths top killing blow on all seven Twin Fangs wipes (5–10 deaths per wipe). Recurrence agrees with the Tool and has separate Sszorak/Twin Fangs groups; Sszorak's Melee recurs on three non-reset wipes, not the whole-night count. `BossHealthReplayTest` checks every projected unit against the full raw-log oracle; Twin Fangs wipe HP is 50.199078%, 15.336346%, 15.113684%, 24.035859%, 6.963726%, 15.076414%, 13.736231%. Sszorak's best non-reset wipe is 17.708430%. Kills display 0% despite trailing samples sometimes being slightly above zero.
