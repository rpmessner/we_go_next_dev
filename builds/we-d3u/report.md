# we-d3u — all three checks passed as built

No source changes or commits. Copy `we_go_next_d3u_copy` remains available. Scratch scripts and output: `/tmp/d3u.PLUqe7/{env,archive.exs,live.exs,reread,live,gate}`. No game session or UI changes.

## Commands

From `wgn-reimport/we_go_next`, with local PostgreSQL authentication. These are the original setup commands, not instructions to overwrite the retained copy. `env` sets the partition, port, installed Zig 0.15.2, temporary `DOCUMENTS_ROOT=/tmp/d3u.PLUqe7/docs`, and unsets DATABASE_URL. Only `real` sets the copy URL. Both scripts assert `current_database()` before imports.

```sh
source /tmp/d3u.PLUqe7/env
export MIX_TEST_PARTITION=_wgn_reimport TEST_PORT=4083
(export MIX_ENV=test; mix deps.get && mix ecto.create && mix ecto.migrate)
createdb we_go_next_d3u_copy
pg_dump we_go_next_dev | psql -X -v ON_ERROR_STOP=1 -d we_go_next_d3u_copy
real(){ PREVIEW=1 DATABASE_URL=ecto://localhost/we_go_next_d3u_copy MIX_ENV=dev mix "$@"; }
real ecto.migrate && real run $D/archive.exs
real run $D/live.exs
mix quality
```

The restored schema ended at 20261101190000. Applied 20261214000000 on the copy only (two nullable interrupt columns) before measuring. The current parser is `CombatLogParser`, not a separate `log_reader.ex`.

## Archive — passed as built

`Importer.import_log(row.file_path, row.user_id, force_reimport: true)` for #25. The recorded path did not exist. Public IDs changed as expected for a replay. All nine pulls completed. Counted every silver table by `encounter_dim_id` through gold dimensions with the original source path.

```text
we_go_next_d3u_copy resolved=/home/rpmessner/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_retail_/Logs/warcraftlogsarchive/Archive-WoWCombatLog-061626_215956.txt
we_go_next_d3u_copy before: %{
  id: 25,
  file_size: 174398873,
  file_path: "/mnt/e/World of Warcraft/_retail_/Logs/warcraftlogsarchive/Archive-WoWCombatLog-061626_215956.txt",
  head_bytes: nil,
  head_sha256: "f33ae054a661e5148b5aae175477cd47c846ac37fbac718bea51516256eb9f76",
  last_parsed_byte: 174398873,
  reparse_from_byte: nil
}
we_go_next_d3u_copy before public=9 ids=1672..1680 complete=9 gold=9
we_go_next_d3u_copy before boss_health=8 damage_done=9409 damage_taken=749 damage_taken_event=14501 death=124 debuff_application=603 defensive_buff_window=222 interrupt_opportunity=29 player_info=134 survival_action=200
we_go_next_d3u_copy replay: {9, %{ok: 9}}
we_go_next_d3u_copy after: %{
  id: 25,
  file_size: 174398873,
  file_path: "/mnt/e/World of Warcraft/_retail_/Logs/warcraftlogsarchive/Archive-WoWCombatLog-061626_215956.txt",
  head_bytes: nil,
  head_sha256: "f33ae054a661e5148b5aae175477cd47c846ac37fbac718bea51516256eb9f76",
  last_parsed_byte: 174398873,
  reparse_from_byte: nil
}
we_go_next_d3u_copy after public=9 ids=1798..1806 complete=9 gold=9
we_go_next_d3u_copy after boss_health=8 damage_done=9409 damage_taken=749 damage_taken_event=14501 death=124 debuff_application=603 defensive_buff_window=222 interrupt_opportunity=29 player_info=134 survival_action=200
we_go_next_d3u_copy equal: true
```

## Failed resolve — passed as built

Temporarily pointed the copy's Settings at an empty directory. Same force call. Compared the full catalog record (including cursors) and all public encounter columns before and after, plus silver counts. Restored Settings afterward.

```text
we_go_next_d3u_copy missing-before public=9 ids=1798..1806 complete=9 gold=9
we_go_next_d3u_copy missing-before boss_health=8 damage_done=9409 damage_taken=749 damage_taken_event=14501 death=124 debuff_application=603 defensive_buff_window=222 interrupt_opportunity=29 player_info=134 survival_action=200
we_go_next_d3u_copy force: {:error, :missing}
we_go_next_d3u_copy missing-after public=9 ids=1798..1806 complete=9 gold=9
we_go_next_d3u_copy missing-after boss_health=8 damage_done=9409 damage_taken=749 damage_taken_event=14501 death=124 debuff_application=603 defensive_buff_window=222 interrupt_opportunity=29 player_info=134 survival_action=200
we_go_next_d3u_copy full catalog row and all public records identical
```

## Growing live log — passed as built (replay, not live WoW)

Copied real bytes through the first ENCOUNTER_END, imported from scratch `old`, moved the scratch file to `new`, changed the copy's Settings, then started `FileWatcher.watch/1`. Appended through the third ENCOUNTER_END. The normal watcher poll sent the notification without a manual sync. Same watched ID and recorded path throughout. Stopped watching and restored Settings. The copy now has 31 rows and zero enabled watches.

```text
we_go_next_d3u_copy recorded=/tmp/d3u.PLUqe7/old/WoWCombatLog-112126_105916.txt resolved=/tmp/d3u.PLUqe7/new/WoWCombatLog-112126_105916.txt
we_go_next_d3u_copy before watched=31 catalog=31 matching=1 size=cursor=835313 encounters=complete=1
we_go_next_d3u_copy appended=45595728 notification={:encounters_loaded, 2}
we_go_next_d3u_copy after watched=31 catalog=31 matching=1 size=cursor=46431041 encounters=complete=3
```

## Dev guard

`psql -X -d we_go_next_dev -c 'select current_database(), count(*),max(updated_at) from combat_log_files'`

```text
Before
 current_database | count |         max
------------------+-------+---------------------
 we_go_next_dev   |    30 | 2026-11-01 19:10:30
After
 current_database | count |         max
------------------+-------+---------------------
 we_go_next_dev   |    30 | 2026-11-01 19:10:30
```

## Review and gate

HEAD equals `023e6694fd3611d84de502c13c3b7bf4a8dcdfd5`. Empty three-dot diff, clean worktree, `git diff --check` clean. No patch to review. Evidence review:

- Standards: no tracked changes, including `file_watcher.ex`. No findings.
- Spec: all three checks passed without fixes. No gaps.
- Risk: no dev or real log writes. Copy retained, Settings restored, documents isolated. Replay cannot speak to actual game flush timing. No findings.

`docket check`: valid, errors []. `mix quality` exit 0, zero compiler warnings. Negative tests logged `:ingest_busy`, `:killed`, `:eisdir` at runtime.

```text
3692 mods/funs, found no issues.
Finished in 61.8 seconds (2.6s async, 59.2s sync)
7 features, 658 tests, 0 failures, 7 skipped
```

Terminals finished: t1c0 prep, t1c1 dump, t1c5 stopped during compilation to migrate the copy first, t1c6 migration/archive, t1c7 gate. No remaining build work. Coordinator owns verification and closure.
