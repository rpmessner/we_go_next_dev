# Tonight page

`/tonight?log=<combat_log_files.id>` shows one imported log. With no parameter, it follows the watched log, then the displayed log, then the newest imported log. An explicit selection stays pinned when watching rotates. Entry-point navigation is separate work (`we-cqa.7`).

`WeGoNext.Tonight` reads gold wipe-cause facts, silver deaths and derivation stamps. First deciding deaths retain the gold cutoff; top killing blows include all player deaths. The wipe_cause Tool owns the shared distinct-wipe recurrence summary, grouped by boss encounter ID. Each boss has its own list; a blow on two different bosses once each never qualifies. A blow killing several players on just one wipe is not “repeating tonight”. Spell names come from the log; no retail catalog entry is required.

The LiveView reuses watch/rotation/completion events on `encounters` and display changes on `displayed_log`. New stage messages, rule invalidations and gold rebuild notifications use `pull_pipeline`. **Do not send new message shapes to `encounters`: existing subscribers intentionally have exhaustive handlers.** The full browser suite caught that compatibility failure during development. No Tonight timer polls the database or file.

`Tonight.PullPipeline` implements the existing [pull model](statecharts/pull-pipeline/PullPipeline.tla). Its generated matrix/diagram and four invariant tests live beside the model/tests. Open-pull metadata reads start at the committed ingest offset and ignore incomplete lines; metadata does not advance the writer's offset. WoW buffering still limits what can be observed before the log flushes.

Boss-health data is not projected today. The page says “Boss health unavailable”; boss health versus the night best remains an acceptance gap requiring an approved projection/grain decision.
