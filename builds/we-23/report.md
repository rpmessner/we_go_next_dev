# we-23 — interrupt semantics

Ready for coordinator review on `feat/we-23-interrupt-semantics`, clean worktree. No push, PR, merge or ticket close. Commits `dc8a849838a45f26da88a679ee5e1acfb13a01d4` and `839079db6c098a0d93f88d8740d73fcca1e75e19`.

Silver retains `cast_started_ms` alongside the terminal event and deduplicates on the existing encounter/NPC/spell/time key. It watches code-defined spell context plus effective catalog rules, not all NPC casts. Actionability is deliberately evaluated against the current scoped criterion, not frozen at import. Only a matched completion with a required interrupt rule is a miss. Actual player kicks count even without a known start. The document and Tool share `kick`, `miss`, `non_actionable`; excluded completions are explained separately. No live rule was added, and no assignment or player availability is inferred.

## Evidence

All six lines in `we_go_next/test/fixtures/interrupt_outcomes_real_slice.txt` are real, copied from `Archive-WoWCombatLog-090626_103607.txt` (line endings normalized). No synthetic combat events. The tests use a test-only rule; the preview uses two isolated test encounters to compare rules, not two historical pulls.

- Lines 1–2 (archive 219508, 219681): Hatchling ending `00001D8341`, Spew Venom 1303375 START 11:14:15.846 → SUCCESS 11:14:18.346. `Gold.FactFailureTest` / `only the required completion emits one raid failure`: one failure, then none with `must_interrupt: false`. `rebuild_for_encounter maps missed interrupts to the raid sentinel` verifies attribution.
- Lines 3–4 (219741, 219849): same NPC/spell START 11:14:18.913 → Saveenó Kick 1766 at 11:14:19.713. Lines 5–6 (220278, 220533): friendly Call Lightning START → SUCCESS, excluded. `projects one completed window and one Kick, excluding friendly Call Lightning and duplicate events` feeds the slice twice and asserts precisely two silver rows including the kick's player, target and spell. Existing `analysis_interrupts_real_slice.txt` tests the standalone kick.
- `document separates kicks, misses and non-actionable completions when coverage changes` and `Analysis.SilverToolsTest` / `interrupts rechecks required versus optional rules for the same completed window`: 1 kick + 1 miss → 1 kick + 0 misses + 1 excluded. `Gold.ObservedMechanicsTest` also checks that catalog context alone isn't a miss. The initial three seam tests failed before implementation; document fixture metadata was corrected to confirm the missing outcomes field before adding it.
- `legacy completion without start evidence stays excluded and old stamps are stale`: silver 1 and failure 3 classify stale; no failure on an unstamped window even with a rule. New silver interrupt stamp 2 (old rows NULL = missing), failure derivation 4, missed-interrupt semantics 2. Migration `20261214000000_track_interrupt_windows.exs` is additive. Force reimport old logs, then sync/rebuild gold and documents; a gold-only rebuild cannot recover cast starts. No dev DB writes.

## Review against 85252767cb0e902e8a73a86a0fc54184bce0e2a9

- Standards: one chronological pass over events with pending windows; no generic cast warehouse. Shared effective selector and classification keep the Tool and document aligned. Fixed repeated classification in observed mechanics. No open important findings.
- Spec: found missing direct Tool coverage for an optional vs required rule. Added the real-slice test in `839079d`. Fixed the player breakdown showing Unknown Spell despite a rule name. No open acceptance gaps.
- Risk: old `success=false` rows must never become misses after migration. Added explicit legacy-row regression in `839079d` and verified stale document handling. Retained old count keys and legacy document fallback. No open Critical/Important findings. Out of scope: rotations, production rule authoring, and the sibling's damage/document changes.

## Try it

`devserve-we_go_next-we_go_next-58827f6d60c6.service`, owner `try-it-we-23`, verified running at http://127.0.0.1:4121 from `/home/rpmessner/dev/games/wow-addons/wgn-interrupts/we_go_next`, database `we_go_next_preview_we_go_next_58827f6d60c6`. Left running. No hc test terminals. Initial failed previews were removed before the warm build. The shared Zig cache was busy during a parallel extraction; `MISE_ZIG_VERSION=0.15.2` with `ZIG_EXECUTABLE_PATH="$(mise which zig)"` compiled successfully.

- http://127.0.0.1:4121/encounters/we23-required?tab=interrupts — 2 opportunities, 1 kick, 1 miss, 1 required failure.
- http://127.0.0.1:4121/encounters/we23-optional?tab=interrupts — 1 opportunity, 1 kick, 0 misses, 1 excluded.
- Screenshots beside this report: `before.png` (baseline interrupt modules loaded only into seed process, rendered by preview; old projection lacks the stamp and shows no coverage), `after.png`, `optional.png`. Inspected all three and a recorded frame.
- Already seeded. From `wgn-interrupts/we_go_next`, `bash tmp/we23_seed.sh` uses `PREVIEW=1 MIX_ENV=dev MIX_TEST_PARTITION=_wgn_interrupts TEST_PORT=4071` and devserve PG settings to construct the preview DATABASE_URL; `tmp/we23_seed.exs` checks `current_database()` against the exact database above before writing. These ignored helpers live only in this worktree. `BASELINE=1 bash tmp/we23_seed.sh` was used on the **empty** preview for the before shot, not for replay.
- `/home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-23/walkthrough.json` validated and all 3 steps recorded. First recording failed on an ambiguous table selector; corrected and reran. Successful video: `/home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-23/evidence/page@6940338ca955361109f0536c7448135c.webm` (6.88 s). No package installation.

```sh
# from wgn-interrupts/we_go_next
b=$(realpath ../../we_go_next_dev/builds/we-23)
export WALKTHROUGH_PLAYWRIGHT=/usr/lib/node_modules/@playwright/cli/node_modules/playwright PLAYWRIGHT_BROWSERS_PATH=$PWD/tmp/browsers
node ~/.agents/skills/walkthrough/scripts/walkthrough.cjs record "$b/walkthrough.json" --url http://127.0.0.1:4121 --out "$b/evidence"
```

## Final gate

`MIX_TEST_PARTITION=_wgn_interrupts TEST_PORT=4071 mix quality` (mise Zig 0.15.2 as above) exited 0. Zero compiler warnings, Credo `3624 mods/funs, found no issues.` Existing negative-path tests logged runtime warnings `:ingest_busy`, `:killed`, `:eisdir`; these are not compile or Credo findings. `git diff --check` clean, `docket check` valid. Final lines:

```
Finished in 69.4 seconds (1.8s async, 67.6s sync)
7 features, 638 tests, 0 failures, 7 skipped
```
