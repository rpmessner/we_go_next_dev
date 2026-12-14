# we-i5.1 — encounter document rows

Branch `feat/we-i5.1-document-rows`, commits `83f01f6` (read models, schema 3, freshness and contract), `7809316` (Mechanics UI), `16d1970` (legacy labels and player-name fallback). Clean worktree, no push or PR. Ticket in progress for coordinator close-out. `docket check` valid. No test terminals started.

Schema 3 names up to three players per observed spell, ranked by damage, hits, applications, then name and GUID. Only damage/debuff targets contribute; an interrupt alone supplies no affected player. `missing_evidence` lists expected catalog IDs absent from observations, separately from observed counts and failures. Damage rows carry public taxonomy fields. Suppressed rows keep all totals. Existing stored documents now read stale until regenerated; this does not change any fact stamps.

## Evidence

`we_go_next/test/we_go_next/documents/mechanic_rows_test.exs` exercises the read models and JSON round trip over the real selected-event slice `raid_catalog_435.txt` (not a whole pull):

- `Nymrissa ranks three Whirlpools players by damage, not hits`: Saveenó 2 hits / 1,099,346, Wispless 3 / 1,049,520, Zuthere 1 / 569,598. Red: nil top players.
- `Nymrissa reports absent Iceblade Flurry separately from observed spells`: 4 missing, including 1282945, 2 observed. Red: 0 missing. The seeded mixed-channel test also checks Void Fall.
- `Nymrissa damage carries catalog classification without synced criteria`: Swirling Whirlpools actionable/avoidable, Abyssal Rain unknown. Red: nil classification.
- `encounter_live_show_test.exs`: `Mechanics keeps background damage visible but muted and separates missing evidence` and `schema 2 with current derivations remains readable but stale on Mechanics` both failed before implementation. The latter verifies the banner, `Documents.stale?` and the old row label.

## Try it

Devserve running from `/home/rpmessner/dev/games/wow-addons/wgn-docrows/we_go_next` (start **inside the Mix folder**, not the git root). Unit `devserve-we_go_next-we_go_next-62744cce41ea.service`, owner `try-it-we-i5.1`, database `we_go_next_preview_we_go_next_62744cce41ea`.

- http://127.0.0.1:4120/encounters/raid-catalog-435?tab=mechanics#top-players-1258677 — compare the top three, then scroll to Missing evidence.
- http://127.0.0.1:4120/encounters/background-demo?tab=mechanics — **made-up background classification**, isolated document copy. No change to authored catalog or original document.

Already seeded. Reproduction from `wgn-docrows/we_go_next` with devserve's PG environment loaded:

```bash
D=/home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-i5.1
export MIX_TEST_PARTITION=_wgn_docrows TEST_PORT=4072 MISE_ZIG_VERSION=0.15.2 PREVIEW=1
export DATABASE_URL="postgresql://${PGUSER}:${PGPASSWORD}@${PGHOST:-localhost}:${PGPORT:-5432}/we_go_next_preview_we_go_next_62744cce41ea"
mix run "$D/seed.exs"
```

The seed checks the preview database name and imports the real slice with CombatLogParser → Silver.project_and_persist → Rules sync → RebuildEncounter, then writes the labeled demo copy. No dev DB writes.

Walkthrough: `/home/rpmessner/dev/games/wow-addons/we_go_next_dev/builds/we-i5.1/walkthrough.json`. Used installed Playwright and system Chromium/ffmpeg via temporary symlinks, no installs:

```bash
export WALKTHROUGH_PLAYWRIGHT=/usr/lib/node_modules/@playwright/cli/node_modules/playwright PLAYWRIGHT_BROWSERS_PATH=/tmp/docrows-pw
W=$HOME/.agents/skills/walkthrough/scripts/walkthrough.cjs
node "$W" check "$D/walkthrough.json"
node "$W" record "$D/walkthrough.json" --url http://127.0.0.1:4120 --out "$D/evidence"
```

Three steps passed. Inspected video frames: `$D/evidence/page@fde672adef803c4c1338d0ff2e031c0b.webm`. Screenshots in `$D/evidence/` at 1440×900 and 390×900: `{1440,390}-top-players-1258677.png`, `{1440,390}-missing-evidence.png`, `{1440,390}-damage-spell-1260843.png` (**made-up data: Abyssal Rain's background label only**). UX review: entry point and emphasis pass; spell names lead, player detail stays secondary. Minor narrow-width chip wrapping left a slash on its own line; fixed with nowrap and recaptured. Tables retain local horizontal scrolling, no page overflow.

## Review against 85252767cb0e902e8a73a86a0fc54184bce0e2a9

### Standards
Gold queries only at build time, same document-backed page, existing freshness state table, no fact/silver changes. Fixed roster sentinel masking a real name (`gold/observed_mechanics.ex:137`), covered by mixed damage/debuff test. No open Important/Critical findings.

### Spec
All acceptance lines covered. Missing is absence from observed IDs, not proof the ability never fired. Scope test covers boss, difficulty and inclusive start/exclusive end. Current catalog struct has no difficulty field, so current entries apply to all difficulties; test supplies a scoped entry. Declined to judge authored classification changes and interrupt semantics (outside brief).

### Risk
Schema is independently checked by the existing document stamp (`freshness.ex:46`). Important: older damage rows initially lost their labels; reproduced on schema 2, fixed via document-only fallback (`show.ex:1528`). Level 4 proof: LiveView + real document + freshness + gold focused tests: `31 tests, 0 failures`. Existing schema 1/2 files need regeneration for new fields. No new DB schema or write path. Cheapest repeat: `mix test test/we_go_next_web/live/encounter_live_show_test.exs:490 test/we_go_next/documents/mechanic_rows_test.exs` with test env below.

## Remaining work

No catalog entry uses `unavoidable_background` yet, so de-emphasis never appears on real pulls. Nymrissa's Abyssal Rain (1260843) is a candidate for operator review: the existing catalog describes raid-wide pressure, not avoidable damage. Do not infer approval from the preview. No other known ticket gaps.

## Final gate

From `we_go_next/` with only test settings (no preview DATABASE_URL): `MIX_TEST_PARTITION=_wgn_docrows TEST_PORT=4072 mix quality` exited 0. Zero compile warnings; Credo `3632 mods/funs, found no issues.` Existing negative tests logged runtime warnings for watcher `:ingest_busy`, `:killed` and import `:eisdir`; not compiler warnings. `git diff --check` clean.

```text
Finished in 62.1 seconds (1.9s async, 60.1s sync)
7 features, 640 tests, 0 failures, 7 skipped
```
