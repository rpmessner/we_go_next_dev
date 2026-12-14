# we-roy — ready for coordinator verification

`feat/we-roy-resolve-log-paths` in `wgn-logpaths`, clean. Commits `8cb5d46` (bronze readers and replay), `fcfe7b8` (picker, operator check and docs), `859200a` (watch rotation and task formatting). No push, PR, child agents or hc terminals. No ticket closure.

`WeGoNext.Bronze.LogPath.resolve/2` checks the original and the Settings live/archive paths for the same filename stem. A replacement must match the stored fingerprint (including exact short prefix), or exact recorded size when no usable digest exists. It must cover the imported offset. Missing, mismatched and ambiguous results are explicit. The picker keeps the original option value for joins but shows the current filename once or a reason. `mix wgn.log_paths` uses only the repo, not app startup or watcher reconciliation.

Re-import resolves under the ingest lock before resetting public boundaries. The scan, progress stat and event parsing use the resolved path; gold provenance keeps the original. Also wired log_events, Discovery, legacy encounter reads, current path, open pull, status checks and watcher activity. No separate `log_reader.ex` exists on this base. Document rebuilds use warehouse reads; no direct file open there. No lifecycle table/model, silver, gold, shared config or schema changes.

**Existing writer retained per t17q:** `Bronze.CombatLogReconciler.update_live_file/2` still updates `file_path` for the we-dla missing live → archive transition within its own root. Discovery, archive import and missing-file reconciliation cannot use it across roots. The new resolver never writes. No dev import, backfill or log writes.

## Evidence

Read-only dev check, from `we_go_next/` with `MIX_TEST_PARTITION=_wgn_logpaths TEST_PORT=4075`:

```text
$ mix wgn.log_paths
Resolved 30/30 combat logs; 0 unresolved.
```

Separate `SET TRANSACTION READ ONLY` count after verification: `{rows, original paths}: {30, 30}` (all `/mnt/e/`). Preview with `PREVIEW=1 DATABASE_URL=ecto://localhost/we_go_next_preview_we_go_next_0ffc455bc585`:

```text
$ mix wgn.log_paths
#2 missing: /old/warcraftlogsarchive/Archive-WoWCombatLog-090526_103607.txt
Resolved 1/2 combat logs; 1 unresolved.
```

Red → green: the resolver initially returned `:missing` for the grown archive; log_events failed with `no such file or directory`, now returns the fixture heal without changing provenance. Cross-root discovery initially rewrote `/old/…`; the regression now asserts unchanged catalog and dimension paths, successful replay, same row by current path, no duplicate insert on ambiguity and no deletion on failed replay. Picker test checks a single imported option and missing label. Watcher test gets the new live file's `:log_rotated` broadcast after resolving the previous row to an archive.

## Review against f1991d753daa15c34b61373fd7cad5cbb67e34a7

- Standards: one resolver, existing fingerprint states and writer lock. Fixed task formatting. No open findings.
- Spec: fixed cross-root writes in `combat_log_reconciler.ex` and duplicate registration on ambiguous reverse lookup in `log_path.ex`. Existing we-dla tests unchanged and passing. No open findings.
- Risk: moved resolution before `reset_for_reimport` in `importer.ex`; rejected replacements shorter than the high-water mark. Fixed `file_watcher.ex` rotation looking inside the archive instead of Logs. Regression tests and preview replay prove the original row remains usable. No open Critical/Important findings.
- Not evaluated: live WoW appends or real-data replay (read-only constraint), arbitrary filename changes outside the live/Archive- convention. No remaining implementation work.

## Final gate

From `we_go_next/`: `MIX_TEST_PARTITION=_wgn_logpaths TEST_PORT=4075 MISE_ZIG_VERSION=0.15.2 ZIG_EXECUTABLE_PATH=$HOME/.local/share/mise/installs/zig/0.15.2/zig mix quality` exited 0. Used installed Zig after concurrent cache extraction caused `FileBusy`. Zero compile warnings. Runtime logs from negative tests include `:eisdir`, `:ingest_busy`, `:killed`.

```text
3641 mods/funs, found no issues.
Finished in 59.9 seconds (2.9s async, 57.0s sync)
7 features, 641 tests, 0 failures, 7 skipped
```

Base-to-HEAD `git diff --check` clean. Main `docket check`: `{"valid":true,"errors":[],"legacy_skipped":71}`. Commit hooks noted unrelated claimed tickets with nothing running.

## Try it

`devserve ls --json` verified running `devserve-we_go_next-we_go_next-0ffc455bc585.service`, owner `try-it-we-roy`, worktree `/home/rpmessner/dev/games/wow-addons/wgn-logpaths/we_go_next`, DB `we_go_next_preview_we_go_next_0ffc455bc585`. Left running for coordinator close-out.

Open http://127.0.0.1:4122/ and re-import the September 6 archive. Expect one entry for that file and one Test Boss pull. Select September 5: **File missing**. Screenshots `evidence/resolved.png`, `evidence/unresolved.png` next to this report. Four-step check and recording passed; final video `evidence/page@8b1438b1c2e76843fa3669e0e1ebfc8b.webm`. The first recording (`396f…`) had a panel covering the button; fixed by moving it for that click. `ba700…` was the first passing run, visually inspected.

From the worktree root (already seeded; JSON seed explicitly sets preview DB, checks `current_database()` before writes and uses `/tmp/we-roy-preview-0ffc455bc585`):

```sh
dir=/home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-roy
jq -r '.seed[0]' "$dir/walkthrough.json" | bash
export PLAYWRIGHT_BROWSERS_PATH=/tmp/roy-browsers WALKTHROUGH_PLAYWRIGHT=/usr/lib/node_modules/@playwright/cli/node_modules/playwright
walkthrough() { node ~/.agents/skills/walkthrough/scripts/walkthrough.cjs "$@"; }
walkthrough check "$dir/walkthrough.json"
walkthrough record "$dir/walkthrough.json" --url http://127.0.0.1:4122 --out "$dir/evidence"
```

`/tmp/roy-browsers` links the installed Chromium and ffmpeg binaries; no packages installed. Walkthrough JSON: `/home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-roy/walkthrough.json`.
