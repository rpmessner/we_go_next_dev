# Brief: we-23

## Standing rules
- You are a build session. Your coordinator is the Claude Code session in Herdr terminal t17q. Read `hc --skill` before driving terminals.
- Work only in /home/rpmessner/dev/games/wow-addons/wgn-interrupts on feat/we-23-interrupt-semantics. One writer per worktree. Start no child agents unless this brief explicitly authorizes them.
- Never push, open a PR or merge. Commit policy: granular commits authorized here. The coordinator owns publication.
- Use only the ticket repo's offline ticket and document commands: `docket`, run in the main checkout /home/rpmessner/dev/games/wow-addons/we_go_next_dev (see the `tickets` skill's Ticket tool rule). Never run a tracker's service verbs or start its units. Never run `docket question`, `docket hold`, `docket release` or `docket go` on the real repo from a build. Use a scratch repo for probes.
- Never run `hc` with `XDG_RUNTIME_DIR` changed.
- Never stop or restart herdr-core or quit Herdr. Never interrupt or kill a terminal you did not start. Terminal removal belongs to the coordinator: stop your own test sessions with `hc kill`, one plain command per line, and list their addresses in the report. Send only to your coordinator or your own authorized children.
- If a guard refuses a command, read the refusal. If it states the accepted form, use that form; otherwise do not route around it in any form, and report the exact command and refusal. Run `git commit` as its own command with `git -C <literal path>`, never chained after `cd` or other commands.
- A question for Ryan goes to the coordinator: `hc send t17q "[we-23 question] <question, options and recommendation>"`. Then wait for the answer in your own terminal; do not guess on anything that changes what gets built. If delivery fails, retain the question and report the blocker; silence is not an answer.
- Write your report to /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-23/report.md, not inside this worktree. Then run `hc send t17q "[we-23 report] /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-23/report.md"`. A failed send does not erase the report: retain its path for recovery.
- If the coordinator re-announces its address, use that address for subsequent questions and reports.

## Goal
Missed-interrupt counts and facts can be trusted: silver records, for each enemy cast a rule cares about, whether it was interrupted, was an actionable kick that completed, or was not actionable; gold facts, the encounter document and the interrupts Analysis Tool count only the defensible subset and label the rest honestly. Today `silver.interrupt_opportunity` has only a `success` flag and every unsuccessful row reads as a missed kick.

## Read first
- `AGENTS.md` in the worktree (layer boundaries, "Medallion Correctness Order", testing layers, sandbox blind spots).
- `docket show we-23` (run in the main checkout): the Agent Brief in its notes holds the acceptance list.
- `we_go_next/lib/we_go_next/silver/interrupt_opportunity.ex`, `silver/projector.ex`, `silver/projection.ex`, `silver.ex`.
- `we_go_next/lib/we_go_next/gold/fact_failure/builders/missed_interrupt.ex`, `gold/observed_mechanics.ex`, `gold/encounter_detail.ex` (interrupt coverage), `documents/encounter_document.ex` (`encode_interrupt_coverage`).
- `we_go_next/lib/we_go_next/analysis/tools/interrupts.ex` and `game_data/interrupts.ex`.
- Fixture `we_go_next/test/fixtures/analysis_interrupts_real_slice.txt` and the tests that use it.

## Tickets
we-23. Start with `docket update <id> --status in_progress` for each unclaimed ticket in /home/rpmessner/dev/games/wow-addons/we_go_next_dev.
The coordinator creates new tickets in the main checkout and closes them after verification. Report discovered work rather than creating tickets here.

## Skills
- `tdd` at three seams: the silver projector (real-log slice in, interrupt rows out), the missed-interrupt fact builder (silver rows plus a catalog rule in, fact rows out), and the encounter document interrupt section. Red first at each.
- `diagnosing-bugs` if a count on the real slice does not match what the raw lines say.
- `principles` (state-machine-skeleton) only if cast outcome tracking needs more than a single pass.
- `verify-before-claiming` before writing the report.
- `code-review` on your diff against 85252767cb0e902e8a73a86a0fc54184bce0e2a9: Standards then Spec (the tickets above), plus Risk for persistence, wire formats, public APIs, shared config or concurrency. Run axes in this session, without subagents. Fix Critical and Important findings, then re-run the gate.

## Decisions already made
- Mechanics are authored in the code catalog (`WeGoNext.GameData.Raids.*`); a cast is an actionable kick only when an authored interrupt rule covers its spell. No source-import data (DBM, WowAnalyzer) makes a cast actionable.
- Silver stays a named projection, not a generic cast warehouse: keep only casts needed for interrupt rules and their context.
- If the persisted meaning of a row or fact changes, bump the silver projection and failure derivation stamps so stale rows are detectable; do not migrate old rows by hand.
- No interrupt assignment or rotation coaching.
- If the real slice cannot show which completed casts were interruptible at all, say so in a question to the coordinator rather than guessing a rule.

## Scope and boundaries
- Allowed: the interrupt path only, under `we_go_next/` (silver interrupt projection and schema, a migration if the grain changes, the missed-interrupt builder, interrupt coverage in encounter detail and document, the interrupts Tool, their tests and fixtures) and the matching lines in `AGENTS.md`/`docs/ARCHITECTURE.md` that call the grain overbroad.
- Off limits: other fact types, the Zig NIF unless a needed event is not emitted (ask first), legacy `public.*` surfaces, the dev database (none exists on this machine; use the test database).
- Sibling build: `wgn-docrows` (ticket we-i5.1) is editing `gold/observed_mechanics.ex`, `gold/encounter_detail.ex` (damage-taken rows) and `documents/encounter_document.ex` (observed mechanics). Keep your edits in those files to the interrupt functions; the coordinator merges.
- Tests: set `MIX_TEST_PARTITION=_wgn_interrupts` and `TEST_PORT=4071` for every mix command so this worktree has its own test database and port.

## Browser checks
Only if the encounter detail page's interrupt section changes what it shows: then start a preview as below, seed it from a test fixture import and take before/after screenshots of that section. Otherwise none.
For a registered app, use `devserve`. For user-facing work, start from this worktree with `DEVSERVE_OWNER=try-it-we-23 devserve up`; otherwise use the launch owner wgn-interrupts. Confirm `devserve ls --json` shows this worktree and owner; report unit, URL, database and browser evidence. Report startup or ownership failure rather than improvising a server. For user-facing work, use `walkthrough` to write `builds/we-23/walkthrough.json`, seed this preview and run `walkthrough record` against it. Leave the preview running for coordinator close-out; screenshots remain required.
For an unregistered app, use separate ports and a database unique to this worktree. Registration needs operator approval.

## Build loop
Send material blockers to the coordinator with `hc send`. Work until every done criterion holds. Hand off early only near the context limit (above about 85%), at a clean, green point, with a precise list of what remains; a table without its executor is not a stopping point. A partial report must say partial.

## Done when
- Every acceptance line in the we-23 Agent Brief holds, each with a named test: one successful interrupt represented once; one actionable missed kick represented once and emitting a failure under an authored rule; one non-actionable cast that never counts or emits; no double counting.
- Those tests run on real or faithful fixture lines (name the fixture and the raw lines in the report).
- Stamps are bumped where meaning changed, and a test shows an old-stamp row reported as stale.
- The document and the interrupts Tool use the same outcome labels; the "we-23 caveat" wording is removed where it no longer applies.
- Gate, from `we_go_next/` with the two env vars above: `mix quality` passes with zero warnings. Paste its final lines in the report.

## Report back
At the standing-rules report path: what changed, evidence, review findings per axis (fixed and open), remaining work, commit SHA(s) if any, and final gate output. Include a `## Try it` block for user-facing work: preview unit, owner and URL; walkthrough JSON path; seed commands with preview database settings; recording command, result and video path. Then send the report path as specified above.
