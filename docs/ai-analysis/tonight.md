# Tonight page

`/tonight?log=<combat_log_files.id>` shows one imported log. With no parameter, it follows the watched log, then the displayed log, then the newest imported log. An explicit selection stays pinned when watching rotates. Entry-point navigation is separate work (`we-cqa.7`).

`WeGoNext.Tonight` reads gold wipe-cause facts, silver deaths and derivation stamps. First deciding deaths retain the gold cutoff; top killing blows include all player deaths. The wipe_cause Tool owns the shared distinct-wipe recurrence summary, grouped by boss encounter ID. Each boss has its own list; a blow on two different bosses once each never qualifies. A blow killing several players on just one wipe is not “repeating tonight”. Spell names come from the log; no retail catalog entry is required. Recurrence disclosures use LiveView JS sticky visibility/ARIA changes: incoming pull refreshes must not collapse an expanded boss list (native `details` open attributes are overwritten by patches).

The LiveView reuses watch/rotation/completion events on `encounters` and display changes on `displayed_log`. New stage messages, rule invalidations and gold rebuild notifications use `pull_pipeline`. **Do not send new message shapes to `encounters`: existing subscribers intentionally have exhaustive handlers.** The full browser suite caught that compatibility failure during development. No Tonight timer polls the database or file.

`Tonight.PullPipeline` implements the existing [pull model](statecharts/pull-pipeline/PullPipeline.tla). Its generated matrix/diagram and four invariant tests live beside the model/tests. Open-pull metadata reads start at the committed ingest offset and ignore incomplete lines; metadata does not advance the writer's offset. WoW buffering still limits what can be observed before the log flushes.

## Boss health

`silver.boss_health` is pull/unit grain: GUID, name, largest observed max HP, last observed HP and pull-relative observation time. The native parser retains the advanced-block unit identity/HP; the projector verifies it matches the source on `SWING_DAMAGE`, or the target on spell/periodic/ranged damage. Only hostile NPC observations qualify. Boss units are those with max HP at least half the pull's largest observed max HP. Remaining health is `100 * sum(last_hp) / sum(max_hp)` across those units. Confirmed kills display 0% even when the last sample preceded the killing hit.

This is **last observed**, not guaranteed end-of-pull HP. Samples for different bosses can be taken at different times. The relative-size heuristic can include large adds, omit a smaller boss, or miss an entirely unobserved unit. No encounter-specific retail catalog is required. Missing/malformed advanced evidence stays “Boss health unavailable”; Forever logs have not yet been verified. No damage-total estimate substitutes for HP.

The silver boss-health derivation stamp is written transactionally by bronze-to-silver projection, including empty projections. Old pulls are stale until force reimport; rebuilding gold alone cannot repair them. Encounter documents do not consume this grain and retain their existing independent freshness requirements. Tonight uses its existing pull-pipeline state machine; health is aggregate data, not a new lifecycle.

Night best is the lowest available remaining health among current, non-reset **wipes** of the same encounter ID and difficulty in the selected log, including earlier and later pulls. Kills do not erase wipe progress. Every tied best wipe is marked. Unknown/stale observations do not compete.

Replay evidence and fixture regeneration: `we_go_next/test/fixtures/tonight_sept6.md`. `scripts/boss_health_oracle.py` independently reads CSV rather than calling the NIF/projector. `BossHealthReplayTest` compares every stored unit against that oracle, including both Twin Fangs units.
