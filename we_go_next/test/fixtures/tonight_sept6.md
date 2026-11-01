# Tonight replay: Sept 6 Twin Fangs

Source: `Archive-WoWCombatLog-090626_103607.txt`, read-only archive of the Sept 6, 2026 raid. Eight pulls: seven wipes and one kill. The fixture contains original boundary lines, COMBATANT_INFO, player death markers and their preceding ten seconds of incoming damage, plus Feign Death cast/aura evidence. Newlines are normalized to LF. It is not a full-fight damage, healing, or survival-window fixture.

Regenerate with `python3 scripts/extract_tonight_fixture.py SOURCE_LOG we_go_next/test/fixtures/tonight_sept6.txt` from the repository root. SHA256: `0ed5d2dc9255110b7b40ea9acb6719a18aaae8667bb0f25cffb106dbe50859fc`.

`TonightReplayTest` imports this through the real bronze → silver → gold/document pipeline in the partitioned test database. Eternal Venom is the all-deaths top killing blow on all seven wipes (5–10 deaths per wipe); it is not necessarily among the first three deciding deaths. The Tonight repeats use the Tool's all-deaths/distinct-wipe summary, not `most_common_deciding_killing_blow`, which counts deciding deaths and may be null.
