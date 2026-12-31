# Brief: we-cqa.9

## Standing rules
- You are a build session. Your coordinator is the Claude Code session in Herdr terminal t17q. Read `hc --skill` before driving terminals.
- Work only in /home/rpmessner/dev/games/wow-addons/wgn-tlaguard on feat/we-cqa.9-statechart-guard. One writer per worktree. Start no child agents unless this brief explicitly authorizes them.
- Never push, open a PR or merge. Commit policy: granular commits authorized here. The coordinator owns publication.
- Use only the ticket repo's offline ticket and document commands: `docket`, run in the main checkout /home/rpmessner/dev/games/wow-addons/we_go_next_dev (see the `tickets` skill's Ticket tool rule). Never run a tracker's service verbs or start its units. Never run `docket question`, `docket hold`, `docket release` or `docket go` on the real repo from a build. Use a scratch repo for probes.
- Never run `hc` with `XDG_RUNTIME_DIR` changed.
- Never stop or restart herdr-core or quit Herdr. Never interrupt or kill a terminal you did not start. Terminal removal belongs to the coordinator: stop your own test sessions with `hc kill`, one plain command per line, and list their addresses in the report. Send only to your coordinator or your own authorized children.
- If a guard refuses a command, read the refusal. If it states the accepted form, use that form; otherwise do not route around it in any form, and report the exact command and refusal. Run `git commit` as its own command with `git -C <literal path>`, never chained after `cd` or other commands.
- A question for Ryan goes to the coordinator: `hc send t17q "[we-cqa.9 question] <question, options and recommendation>"`. Then wait for the answer in your own terminal; do not guess on anything that changes what gets built. If delivery fails, retain the question and report the blocker; silence is not an answer.
- Write your report to /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-cqa.9/report.md, not inside this worktree. Then run `hc send t17q "[we-cqa.9 report] /home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-cqa.9/report.md"`. A failed send does not erase the report: retain its path for recovery.
- If the coordinator re-announces its address, use that address for subsequent questions and reports.

## Goal
A change to any state table that has a TLA+ model is caught when it drifts from that model: one command re-runs TLC on every model and compares each model's transitions with the implemented `WeGoNext.StateTable` table, and a project skill tells an agent when and how to run it.

## Read first
- `AGENTS.md` in the worktree; `docket show we-cqa.9` (main checkout) for the acceptance list.
- `docs/state-machines/inventory.md` and each machine folder there (`*.tla`, `*.cfg`, `implementation-matrix.md`, `README.md`, existing `tlc.out`); `docs/ai-analysis/statecharts/` (three machines, partly symlinks into `docs/state-machines/`).
- `we_go_next/lib/we_go_next/state_table.ex` and every module built on it (`rg -l StateTable we_go_next/lib`).
- The existing project skills in `.agents/skills/` for shape, and the `writing-for-agents` skill.

## Tickets
we-cqa.9. Start with `docket update <id> --status in_progress` for each unclaimed ticket in /home/rpmessner/dev/games/wow-addons/we_go_next_dev.
The coordinator creates new tickets in the main checkout and closes them after verification. Report discovered work rather than creating tickets here.

## Skills
- `tdd` at one seam: the comparison (a model's transition set and a table's rows in, a list of mismatches out). Red first with a deliberately broken row and a deliberately broken model.
- `writing-for-agents` for the skill text; `principles` (state-machine-skeleton) for vocabulary.
- `verify-before-claiming` before writing the report.
- `code-review` on your diff against f1991d753daa15c34b61373fd7cad5cbb67e34a7: Standards then Spec (the tickets above), plus Risk for persistence, wire formats, public APIs, shared config or concurrency. Run axes in this session, without subagents. Fix Critical and Important findings, then re-run the gate.

## Decisions already made
- Owner decision (question we-q-7d0e635eabea12f2): a build writes the skill and check by hand; do not wait for `/create-formal-verification-skill`.
- Tooling on this machine: `tla2tools.jar` and Java are mise-managed (`~/.local/share/mise/shims/tla2tools.jar`; the bare `java` shim has no default version, run it through `mise x java@<installed version> -- java`). Do not install anything; if a tool is missing, ask.
- The implemented table is the source for the code side: derive its rows from the running module (for example a mix task or test helper that dumps the table), not by parsing source text.
- If a model and its table cannot be compared mechanically (the model abstracts several rows, or a machine has no `StateTable`), record that machine as "TLC only" with the reason; do not force a mapping.
- A real drift found between a model and the code is a finding to report, not something to fix by editing the model to pass.

## Scope and boundaries
- Allowed: a new project skill folder under `.agents/skills/` with its link in `.claude/skills/` (and the matching `.gitignore` un-ignore line, as the two existing skills have), the check script or mix task and its tests, a coverage record (model → modules → last confirmed commit) in `docs/state-machines/`, and a pointer in `AGENTS.md`.
- Off limits: changing any state table's behaviour or any `.tla` model's meaning; application features; CI workflow (propose the gate line in the report instead).
- Sibling builds: `wgn-interrupts` (we-23), `wgn-docrows` (we-i5.1), `wgn-forever` (we-g3h). None touch state tables.
- Tests: set `MIX_TEST_PARTITION=_wgn_tlaguard` and `TEST_PORT=4073` for every mix command.

## Browser checks
None: no user-facing change. Ignore the devserve paragraph below.
For a registered app, use `devserve`. For user-facing work, start from this worktree with `DEVSERVE_OWNER=try-it-we-cqa.9 devserve up`; otherwise use the launch owner wgn-tlaguard. Confirm `devserve ls --json` shows this worktree and owner; report unit, URL, database and browser evidence. Report startup or ownership failure rather than improvising a server. For user-facing work, use `walkthrough` to write `builds/we-cqa.9/walkthrough.json`, seed this preview and run `walkthrough record` against it. Leave the preview running for coordinator close-out; screenshots remain required.
For an unregistered app, use separate ports and a database unique to this worktree. Registration needs operator approval.

## Build loop
Send material blockers to the coordinator with `hc send`. Work until every done criterion holds. Hand off early only near the context limit (above about 85%), at a clean, green point, with a precise list of what remains; a table without its executor is not a stopping point. A partial report must say partial.

## Done when
- The three acceptance lines of we-cqa.9 hold. The report lists every machine with: model file, covered modules, compared mechanically or TLC only (with reason), TLC state count, result.
- Shown in the report with command output: the check passing on the unmodified tree; failing on a deliberately broken table row; failing on a deliberately broken model; for one phase 2 machine and one we-g18 machine. The breaks are reverted before commit.
- Any real drift found is listed as a finding with model line and table row.
- Gate, from `we_go_next/` with the two env vars above: the new check command exits 0, and `mix quality` passes with zero warnings.

## Report back
At the standing-rules report path: what changed, evidence, review findings per axis (fixed and open), remaining work, commit SHA(s) if any, and final gate output. Include a `## Try it` block for user-facing work: preview unit, owner and URL; walkthrough JSON path; seed commands with preview database settings; recording command, result and video path. Then send the report path as specified above.
