# Brief: we-i5.1

## Standing rules
- You are a build session. Your coordinator is the Claude Code session in Herdr terminal t17q. Read `hc --skill` before driving terminals.
- Work only in /home/rpmessner/dev/games/wow-addons/wgn-docrows on feat/we-i5.1-document-rows. One writer per worktree. Start no child agents unless this brief explicitly authorizes them.
- Never push, open a PR or merge. Commit policy: granular commits authorized here. The coordinator owns publication.
- Use only the ticket repo's offline ticket and document commands: `docket`, run in the main checkout /home/rpmessner/dev/games/wow-addons/we_go_next_dev (see the `tickets` skill's Ticket tool rule). Never run a tracker's service verbs or start its units. Never run `docket question`, `docket hold`, `docket release` or `docket go` on the real repo from a build. Use a scratch repo for probes.
- Never run `hc` with `XDG_RUNTIME_DIR` changed.
- Never stop or restart herdr-core or quit Herdr. Never interrupt or kill a terminal you did not start. Terminal removal belongs to the coordinator: stop your own test sessions with `hc kill`, one plain command per line, and list their addresses in the report. Send only to your coordinator or your own authorized children.
- If a guard refuses a command, read the refusal. If it states the accepted form, use that form; otherwise do not route around it in any form, and report the exact command and refusal. Run `git commit` as its own command with `git -C <literal path>`, never chained after `cd` or other commands.
- A question for Ryan goes to the coordinator: `hc send t17q "[we-i5.1 question] <question, options and recommendation>"`. Then wait for the answer in your own terminal; do not guess on anything that changes what gets built. If delivery fails, retain the question and report the blocker; silence is not an answer.
- Write your report to /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-i5.1/report.md, not inside this worktree. Then run `hc send t17q "[we-i5.1 report] /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-i5.1/report.md"`. A failed send does not erase the report: retain its path for recovery.
- If the coordinator re-announces its address, use that address for subsequent questions and reports.

## Goal
The encounter document's mechanic rows answer "who, and does it matter" without SQL: each observed mechanic names its top affected players, a catalog mechanic expected for the boss but absent from the pull is reported as missing evidence, and damage-taken spell rows carry the catalog classification so background damage can be shown de-emphasized on the detail page.

## Read first
- `AGENTS.md` in the worktree (layer boundaries, testing layers, feature tests use page objects).
- `docket show we-i5.1` (run in the main checkout) for the acceptance list; `docket show we-27` and `we-28` for the original intent (Dark Upheaval, Void Fall cases).
- `docs/ENCOUNTER_DOCUMENTS_DESIGN.md` and `docs/ENCOUNTER_DOCUMENT_CONTRACT_INVENTORY.md` (document contract and versioning).
- `we_go_next/lib/we_go_next/gold/observed_mechanics.ex`, `gold/encounter_detail.ex` (`damage_taken_spells`), `documents/encounter_document.ex`, `mechanics/taxonomy.ex`, `game_data/raids/mechanic.ex` and `current_tier.ex`.
- `we_go_next/lib/we_go_next_web/components/encounter_components.ex` and `live/encounter_live/show.ex` for where these rows render.
- Tests: `test/we_go_next/gold/observed_mechanics_test.exs`, `encounter_detail_test.exs`, `raid_catalog_real_log_test.exs`, `test/we_go_next/documents/encounter_document_test.exs`.

## Tickets
we-i5.1. Start with `docket update <id> --status in_progress` for each unclaimed ticket in /home/rpmessner/dev/games/wow-addons/we_go_next_dev.
The coordinator creates new tickets in the main checkout and closes them after verification. Report discovered work rather than creating tickets here.

## Skills
- `tdd` at two seams: the gold read models (`ObservedMechanics`, `EncounterDetail` over seeded or real-fixture silver rows) and the encoded encounter document. Red first for each of the three behaviours.
- `ui-patterns` for the missing-evidence and de-emphasized row wording and states; `ux-critique` on your screenshots before reporting.
- `verify-before-claiming` before writing the report.
- `code-review` on your diff against 85252767cb0e902e8a73a86a0fc54184bce0e2a9: Standards then Spec (the tickets above), plus Risk for persistence, wire formats, public APIs, shared config or concurrency. Run axes in this session, without subagents. Fix Critical and Important findings, then re-run the gate.

## Decisions already made
- Classification comes only from the code catalog and `Mechanics.Taxonomy`; there is no in-app classification or suppression UI (tickets we-20 to we-22 were closed as superseded).
- "Expected" means: the code catalog lists the mechanic for this pull's boss and difficulty scope, valid at the pull's start time. Nothing else makes a mechanic expected.
- The generator may read silver at build time; the page renders from the document only.
- A changed document shape bumps the document schema version; older documents must show as stale, not crash.
- The owner prefers restrained, incremental UI changes: reuse the existing row and chip styles, no new fonts or layout.

## Scope and boundaries
- Allowed: under `we_go_next/`, the observed-mechanics and damage-taken read models, the document encoder for those sections, the detail page components that render them, their tests, and the document contract docs.
- Off limits: fact builders, silver projections and migrations, the Analysis pages, legacy `public.*` surfaces, the dev database (none exists on this machine; use the test database and the preview database).
- Sibling build: `wgn-interrupts` (ticket we-23) is editing the interrupt functions in `gold/observed_mechanics.ex`, `gold/encounter_detail.ex` and `documents/encounter_document.ex`. Leave interrupt code alone; the coordinator merges.
- Tests: set `MIX_TEST_PARTITION=_wgn_docrows` and `TEST_PORT=4072` for every mix command so this worktree has its own test database and port.

## Browser checks
User-facing: the encounter detail page changes. The app is registered with devserve (a preview ran from a sibling worktree today). The preview database starts empty and this machine has no combat-log archive, so seed it by importing a real-log fixture from `we_go_next/test/fixtures/` (say which, and the commands). Screenshot the detail page at desktop and narrow widths showing: top affected players on a mechanic row, a missing-evidence row, and a de-emphasized background damage row.
For a registered app, use `devserve`. For user-facing work, start from this worktree with `DEVSERVE_OWNER=try-it-we-i5.1 devserve up`; otherwise use the launch owner wgn-docrows. Confirm `devserve ls --json` shows this worktree and owner; report unit, URL, database and browser evidence. Report startup or ownership failure rather than improvising a server. For user-facing work, use `walkthrough` to write `builds/we-i5.1/walkthrough.json`, seed this preview and run `walkthrough record` against it. Leave the preview running for coordinator close-out; screenshots remain required.
For an unregistered app, use separate ports and a database unique to this worktree. Registration needs operator approval.

## Build loop
Send material blockers to the coordinator with `hc send`. Work until every done criterion holds. Hand off early only near the context limit (above about 85%), at a clean, green point, with a precise list of what remains; a table without its executor is not a stopping point. A partial report must say partial.

## Done when
- Each of the four acceptance lines in we-i5.1 holds, each with a named test on a real-encounter fixture.
- An older-version document is shown as stale by the existing freshness path (test).
- The detail page shows the three states in the preview, with screenshots in `builds/we-i5.1/evidence/` and a walkthrough recording.
- Gate, from `we_go_next/` with the two env vars above: `mix quality` passes with zero warnings. Paste its final lines in the report.

## Report back
At the standing-rules report path: what changed, evidence, review findings per axis (fixed and open), remaining work, commit SHA(s) if any, and final gate output. Include a `## Try it` block for user-facing work: preview unit, owner and URL; walkthrough JSON path; seed commands with preview database settings; recording command, result and video path. Then send the report path as specified above.
