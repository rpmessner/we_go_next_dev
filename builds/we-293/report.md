# we-293 — Analysis log selection

Branch `fix/we-293-startup-test-ids`, clean, not pushed. Use both commits:
- `32d13079ec4a921eb45b339c938690f7e4f5612d` reproduced the collision and stopped numeric fallback under the initial brief.
- `a1079aaa4318e13fc8810299e68620b87768407d` applied t17q’s revised decision: preserve numeric filename fragments unless a catalog row owns the ID. Updated `docs/ai-analysis/tracer-contracts.md:218`.

**The resolver was at fault.** A pending ID missed the imported list and selected a different log by filename. `analysis/startup.ex` now checks the catalog on an imported-ID miss. A pending ID returns choices without creating a session. If no row owns the ID, filename matching still works. The imported-log query did not change.

## Evidence

From `we_go_next/`, `MIX_TEST_PARTITION=_wgn_startuptest TEST_PORT=4076`. The first launch lacked a DB; created and migrated the isolated DB before reproducing.

The test renames the imported file to `Archive-#{pending.id}.txt`, forcing the collision independently of sequence position. Before the fix, `mix test test/we_go_next_web/analysis_startup_test.exs:85 --seed 293` (original line number, instructions excerpted):

```text
1) test unimported logs are not selectable (WeGoNextWeb.AnalysisStartupTest)
   test/we_go_next_web/analysis_startup_test.exs:85
   Assertion with =~ failed
   code:  assert prompt(%{"log" => to_string(pending.id)}) =~ "No Analysis session started"
   left:  "You are the operator's private raid analyst in an Analysis session.\n…\nLog id: 1\nTarget boss: all\n…"
   right: "No Analysis session started"
1 test, 1 failure (11 excluded)
```

The revised numeric-fragment test also failed against the first fix: `No Analysis session started. Unknown imported log \"090626\".` The final fixture pins the archive at 90625 and asserts no row owns 90626. Seed 293 after both fixes: `12 tests, 0 failures`.

```sh
for n in $(seq 1 20); do mix test test/we_go_next_web/analysis_startup_test.exs --seed "$n" || exit 1; done
```

Final tally: seeds 1–20, **20/20 consecutive passes**, each `12 tests, 0 failures` (240 total, 0 failures).

## Final gate

With `MIX_ENV=test` and the partition and port above, `mix ecto.drop && mix quality` recreated the isolated database. Exit 0, zero compiler warnings and zero Credo findings.

```text
The database for WeGoNext.Repo has been dropped
Checking 362 source files (this might take a while) ...
3634 mods/funs, found no issues.
Running ExUnit with seed: 877563, max_cases: 32
Finished in 56.5 seconds (1.8s async, 54.6s sync)
7 features, 642 tests, 0 failures, 7 skipped
```

Three runtime warning logs from failure scenarios, not compiler warnings: `:ingest_busy`, `:killed`, `:eisdir` (see `file_watcher_test.exs:297`, `tonight_replay_test.exs:20`). `git diff --check` and main-checkout `docket check` passed. Test terminals t1b9, t1bc, t1bd and t1bf exited; none running.

## Standards

Reviewed `7d92164783842e9e811efd740df2fcd788c436b3...HEAD` in session. Ready, no findings. Real MCP/ConnCase regression, no timing or sequence assumptions.

## Spec

Ready, no open findings. The revised contract supersedes the initial integer-only rule. Tests exercise imported ID selection via the Tool, pending ID rejection and unowned numeric fragment selection via the prompt. Only the three authorized files changed.

## Risk

Fixed the numeric-fragment compatibility regression found during review. The extra indexed existence check runs only for in-range numeric IDs absent from imported logs. Confirmed `pg_typeof(id)` is `bigint`; oversized input bypasses the database lookup. The 30-digit case and both MCP paths pass (`12 tests, 0 failures`). No schema or wire changes. Concurrent import between reads could require a retry for a newly imported ID, not fallback to another filename. No open findings or declined judgments.

Remaining: coordinator publication and ticket close. No browser preview requested.
