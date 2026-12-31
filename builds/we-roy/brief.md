# Brief: we-roy

## Standing rules
- You are a build session. Your coordinator is the Claude Code session in Herdr terminal t17q. Read `hc --skill` before driving terminals.
- Work only in /home/rpmessner/dev/games/wow-addons/wgn-logpaths on feat/we-roy-resolve-log-paths. One writer per worktree. Start no child agents unless this brief explicitly authorizes them.
- Never push, open a PR or merge. Commit policy: granular commits authorized here. The coordinator owns publication.
- Use only the ticket repo's offline ticket and document commands: `docket`, run in the main checkout /home/rpmessner/dev/games/wow-addons/we_go_next_dev (see the `tickets` skill's Ticket tool rule). Never run a tracker's service verbs or start its units. Never run `docket question`, `docket hold`, `docket release` or `docket go` on the real repo from a build. Use a scratch repo for probes.
- Never run `hc` with `XDG_RUNTIME_DIR` changed.
- Never stop or restart herdr-core or quit Herdr. Never interrupt or kill a terminal you did not start. Terminal removal belongs to the coordinator: stop your own test sessions with `hc kill`, one plain command per line, and list their addresses in the report. Send only to your coordinator or your own authorized children.
- If a guard refuses a command, read the refusal. If it states the accepted form, use that form; otherwise do not route around it in any form, and report the exact command and refusal. Run `git commit` as its own command with `git -C <literal path>`, never chained after `cd` or other commands.
- A question for Ryan goes to the coordinator: `hc send t17q "[we-roy question] <question, options and recommendation>"`. Then wait for the answer in your own terminal; do not guess on anything that changes what gets built. If delivery fails, retain the question and report the blocker; silence is not an answer.
- Write your report to /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-roy/report.md, not inside this worktree. Then run `hc send t17q "[we-roy report] /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-roy/report.md"`. A failed send does not erase the report: retain its path for recovery.
- If the coordinator re-announces its address, use that address for subsequent questions and reports.

## Goal
Every imported log can be read again after the files moved: anything that re-reads bronze (re-import, the `log_events` Analysis Tool, document rebuilds that need the file) finds the file a catalogued `combat_log_files` row refers to, even though all 30 rows in the restored dev database still hold `/mnt/e/...` paths, and the operator can see which rows cannot be found.

## Read first
- `AGENTS.md` in the worktree (bronze provenance, live/archive reconciliation, state-machine rule, sandbox blind spots).
- `docket show we-roy` and `docket show we-dla` (main checkout): the earlier live-to-archive reconciliation fix.
- `we_go_next/lib/we_go_next/bronze/combat_log_reconciler.ex`, `bronze/file_fingerprint.ex`, `bronze/fingerprint_lifecycle.ex`, `combat_log_file.ex`, `importer.ex`, `log_reader.ex`, `encounter_store.ex`, `analysis/tools/log_events.ex`, and every other reader of `file_path` (`rg -n file_path we_go_next/lib`).
- `docs/state-machines/fingerprint/` and `file-ingest/` (these lifecycles have TLA+ models).
- `builds/we-ii3/report.md` in the main checkout: what the restore found (all 30 paths stale, the picker shows old imported and new on-disk entries side by side).

## Tickets
we-roy. Start with `docket update <id> --status in_progress` for each unclaimed ticket in /home/rpmessner/dev/games/wow-addons/we_go_next_dev.
The coordinator creates new tickets in the main checkout and closes them after verification. Report discovered work rather than creating tickets here.

## Skills
- `tdd` at two seams: the resolver (a catalogue row plus a logs folder on disk in, a resolved path or a named reason out) and one real consumer of it (a bronze re-read through `log_events` or re-import for a row whose stored path is gone). Use temp folders with small fixture files.
- `codebase-design` for where the seam goes: one function every bronze reader calls, not a check sprinkled per caller.
- `verify-before-claiming` before writing the report.
- `code-review` on your diff against f1991d753daa15c34b61373fd7cad5cbb67e34a7: Standards then Spec (the tickets above), plus Risk for persistence, wire formats, public APIs, shared config or concurrency. Run axes in this session, without subagents. Fix Critical and Important findings, then re-run the gate.

## Decisions already made
- Resolution is read-only: the stored `file_path` is provenance and is never rewritten by the resolver. A row resolves when a file under the configured logs folder (live or its `warcraftlogsarchive/`) matches by identity, not by name alone: use the existing fingerprint where the row has one, otherwise filename stem (with or without the `Archive-` prefix) plus size or header.
- Ambiguous or missing matches are reported with a reason; never pick one silently.
- The logs folder comes from the existing Settings value. No multi-folder feature.
- The log picker should stop showing the same log twice (old imported row and the on-disk file) once a row resolves. If that needs more than using the resolver in the existing listing, report it as a proposed ticket instead.
- If you conclude a one-time, operator-run path rewrite is the better design, stop and send that as a question with the trade-off; do not build it unasked.

## Scope and boundaries
- Allowed: under `we_go_next/`, the resolver, its use by bronze readers and the log listing, a mix task or Logs page section that lists unresolved rows, tests, and the matching lines in `docs/OPERATIONS.md`.
- Off limits: rewriting `combat_log_files` rows; the dev database `we_go_next_dev` except read-only queries to check your resolver against the 30 real rows; the WoW log folders (read-only); silver and gold.
- Sibling builds: `wgn-forever` (we-g3h) may make small fixes in `log_reader.ex` and `importer.ex`; `wgn-interrupts` (we-23), `wgn-docrows` (we-i5.1) and `wgn-tlaguard` (we-cqa.9) do not overlap. Keep importer edits narrow.
- If you change a lifecycle table that has a TLA+ model, update the model and say so; `wgn-tlaguard` is building the check for that.
- Tests: set `MIX_TEST_PARTITION=_wgn_logpaths` and `TEST_PORT=4075` for every mix command.

## Browser checks
If the Logs page or log picker changes: run `devserve up` from the worktree's `we_go_next/` folder after a warm `MIX_ENV=dev MISE_ZIG_VERSION=0.15.2 mix compile` (from the git root it fails), seed the preview with a few catalogue rows pointing at missing paths plus matching files in a temp logs folder, and screenshot the resolved and unresolved states.
For a registered app, use `devserve`. For user-facing work, start from this worktree with `DEVSERVE_OWNER=try-it-we-roy devserve up`; otherwise use the launch owner wgn-logpaths. Confirm `devserve ls --json` shows this worktree and owner; report unit, URL, database and browser evidence. Report startup or ownership failure rather than improvising a server. For user-facing work, use `walkthrough` to write `builds/we-roy/walkthrough.json`, seed this preview and run `walkthrough record` against it. Leave the preview running for coordinator close-out; screenshots remain required.
For an unregistered app, use separate ports and a database unique to this worktree. Registration needs operator approval.

## Build loop
Send material blockers to the coordinator with `hc send`. Work until every done criterion holds. Hand off early only near the context limit (above about 85%), at a clean, green point, with a precise list of what remains; a table without its executor is not a stopping point. A partial report must say partial.

## Done when
- Tests show: a row whose stored path is gone resolves to the archive file with the same identity; a row with no matching file is reported unresolved with a reason; two candidate files are reported ambiguous; a bronze re-read through one real consumer succeeds for a resolved row; no test or code path updates `file_path`.
- A read-only run against the real dev database and the real logs folder reports how many of the 30 rows resolve (expect 30) and lists any that do not. Paste the output.
- The operator can see unresolved rows without SQL (mix task or Logs page), with a screenshot or output.
- Gate, from `we_go_next/` with the two env vars above: `mix quality` passes with zero warnings.

## Report back
At the standing-rules report path: what changed, evidence, review findings per axis (fixed and open), remaining work, commit SHA(s) if any, and final gate output. Include a `## Try it` block for user-facing work: preview unit, owner and URL; walkthrough JSON path; seed commands with preview database settings; recording command, result and video path. Then send the report path as specified above.
