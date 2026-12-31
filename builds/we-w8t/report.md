# we-w8t — Killing blows after ENCOUNTER_END

**Recommend a 100 ms tail on successful pulls in both clients**, restricted to the encounter's boss damage and death events. Keep the recorded end time and fight duration. No behavior changed here.

- **Retail:** 27/27 kills had a late boss death (+2 to +78 ms); 26/27 had a late lethal hit (+2 to +7 ms). The union was 27/27. The exception for damage was Ula'tek on Oct 31: death at +7 ms, no observed lethal hit. The largest omitted share was Vashnik on Nov 1: 265,892, or 0.08415% of the current pull total (0.08408% after adding it back). No late boss damage or deaths on 52/52 measured wipes. No additional boss hits beyond 100 ms in the five-second retail scan.
- **Forever:** 1/1 kill had both. Earth Shock at +2 ms added 213 to 2,063 (+10.32477%, or 9.35852% of the corrected total); Taragaman died at +10 ms. The fixture ends there. The later window is unknown, not zero. One short kill shows the impact, not a population rate.

## Measurement

Streamed the fixed files listed in [measure.py](evidence/measure.py). Retail includes six boss names across live and archive logs. Selected single-name encounters, excluding Entombed Sentinels, The Twin Fangs, The Coiled Altar and The Lost Explorers. Matched an in-pull damage target by exact encounter name (Vashnik the Malignant → Vashnik), then by full Creature/Vehicle GUID. Required one identified boss and positive pull damage; nine zero-damage wipes excluded. Not a random sample. See [raw rows and summary](evidence/raw.txt).

Success flag 1 denotes a kill. Count only lines after END, stopping before another START. Gaps use log milliseconds. A lethal flag means raw overkill ≥ 0, not a guess from the last hit. This need not be unique: Nov 14 Nymrissa also has a flagged swing before END. Every observed late boss hit was flagged and player-attributable. A dash means no matching observation. Windows are [0,100] and (100,1000] ms, limited by EOF. Shares use the pre-tail total, all NPC targets, gross amount including overkill. This is a log reconstruction, not a database query: like `silver/projector.ex:205–257`, count spell, periodic spell, swing and ranged damage by players and pets linked by summons or source-side advanced ownership; exclude duplicate landed/support rows.

`we_go_next/lib/we_go_next/importer.ex:201–205,399–404` uses the scanner's byte bounds. `we_go_next/priv/native/combat_log_parser.zig:80–94,193` ends the range at the END line and reads only that range. Even a later line stamped in the same millisecond would fall outside it.

## Proposed follow-up ticket

**Include boss damage and UNIT_DIED through END +100 ms on kills without extending encounter duration.** Add bounded lookahead to live and archive parsing, stop before the next START, and match only verified boss GUIDs. Keep the bronze resume cursor separate from the extra read range. Handle incomplete live tails with idempotent reconciliation on append; don't stall at EOF. Replay old slices and rebuild affected projections/documents. Verify Taragaman reaches 2,276 gross damage, retail +78 ms death included, wipes unchanged, next-pull events excluded, repeated imports stable and live/archive results identical. Cover split writes, EOF, same-timestamp lines, multi-unit bosses and the exact cutoff. A blanket extension could pull in trash, unrelated deaths or the next pull, distort duration-based rates or duplicate events. A fixed cutoff could miss slower logs; the sample doesn't establish a universal maximum.

## Reproduce

From `wgn-latehits` at `7d92164783842e9e811efd740df2fcd788c436b3`:

```bash
E=../we_go_next_dev/builds/we-w8t/evidence
python3 "$E/measure.py" > "$E/raw.txt"
tail -4 "$E/raw.txt"
rg '0.08415%|\| 78 \||forever' "$E/table.md"
rg 'ENCOUNTER_END|Earth Shock.*|UNIT_DIED' we_go_next/test/fixtures/forever_ragefire_chasm.txt | tail -3 | cut -d, -f1,7,11,32-34
(cd ~/Games/battlenet/drive_c/'Program Files (x86)/World of Warcraft/_retail_/Logs'; rg --no-filename ' (11:39:17\.7|12:42:34\.9|12:42:34\.8).*  (ENCOUNTER_END|UNIT_DIED|SPELL_DAMAGE|SWING_DAMAGE),' WoWCombatLog-{110126_105949,111426_104931}.txt | grep -E 'ENCOUNTER_END|,"(Vashnik|Ula.tek)"' | cut -d, -f1,7,29-34 | tail -12)
git diff --stat 7d92164783842e9e811efd740df2fcd788c436b3...HEAD
git status --short
(cd ../we_go_next_dev && docket check)
```

## Review and handoff

Empty branch diff and clean worktree, so reviewed the external evidence directly. **Standards:** streamed read-only logs; no player names in output. **Spec:** fixed Vashnik's shortened unit name and distinguished the fixture's missing window from zero; reran measurement. **Risk:** no persistence, API, concurrency or shared config changes. No open blocking findings. No Mix/browser gate required. `docket check`: `{"valid":true,"errors":[],"legacy_skipped":71}`. No commits or test terminals. Ticket in progress for coordinator verification and follow-up filing.

## Per-pull evidence

### Retail kills

File | END (local) | Boss | Late lethal ms | Death ms | In pull | 0–100 ms | >100–1000 ms
---|---|---|---:|---:|---:|---:|---:
Archive-WoWCombatLog-092626_103957.txt | 11:11:10.147 | Nek'zali the Soulcoiler | 2 | 2 | 723,735,868 | 322,954 (0.04462%) | 0 (0%)
WoWCombatLog-103126_111455.txt | 12:44:35.607 | Ula'tek | — | 7 | 1,603,268,070 | 0 (0%) | 0 (0%)
WoWCombatLog-103126_111455.txt | 13:05:03.362 | Kith'ix | 5 | 39 | 601,078,762 | 234,653 (0.03904%) | 0 (0%)
WoWCombatLog-103126_111455.txt | 13:24:24.379 | Nymrissa Wavecaller | 4 | 5 | 326,471,268 | 20,563 (0.00630%) | 0 (0%)
WoWCombatLog-110126_105949.txt | 11:14:49.890 | Nek'zali the Soulcoiler | 3 | 4 | 316,387,708 | 162,686 (0.05142%) | 0 (0%)
WoWCombatLog-110126_105949.txt | 11:39:17.740 | Vashnik the Malignant | 4 | 27 | 315,974,961 | 265,892 (0.08415%) | 0 (0%)
WoWCombatLog-110126_105949.txt | 12:02:19.420 | Sszorak | 5 | 7 | 352,687,031 | 9,569 (0.00271%) | 0 (0%)
WoWCombatLog-110126_105949.txt | 13:32:27.341 | Ula'tek | 4 | 6 | 412,038,248 | 20,480 (0.00497%) | 0 (0%)
WoWCombatLog-110126_105949.txt | 13:47:56.274 | Nek'zali the Soulcoiler | 3 | 5 | 266,018,464 | 8,469 (0.00318%) | 0 (0%)
WoWCombatLog-110726_105256.txt | 11:12:45.870 | Nek'zali the Soulcoiler | 4 | 4 | 640,144,830 | 18,845 (0.00294%) | 0 (0%)
WoWCombatLog-110726_105256.txt | 11:35:10.451 | Vashnik the Malignant | 4 | 62 | 668,620,276 | 145,146 (0.02171%) | 0 (0%)
WoWCombatLog-110726_105256.txt | 12:01:23.084 | Sszorak | 3 | 31 | 665,886,465 | 167,263 (0.02512%) | 0 (0%)
WoWCombatLog-110726_105256.txt | 12:46:35.710 | Ula'tek | 5 | 6 | 1,383,013,459 | 580,380 (0.04196%) | 0 (0%)
WoWCombatLog-110726_105256.txt | 13:04:58.369 | Kith'ix | 4 | 41 | 601,058,347 | 127,999 (0.02130%) | 0 (0%)
WoWCombatLog-110726_130948.txt | 13:19:24.174 | Nymrissa Wavecaller | 4 | 4 | 445,927,179 | 18,105 (0.00406%) | 0 (0%)
WoWCombatLog-111426_104931.txt | 11:13:06.805 | Nek'zali the Soulcoiler | 4 | 6 | 570,828,967 | 219,959 (0.03853%) | 0 (0%)
WoWCombatLog-111426_104931.txt | 11:36:14.446 | Vashnik the Malignant | 2 | 41 | 594,456,427 | 428,539 (0.07209%) | 0 (0%)
WoWCombatLog-111426_104931.txt | 12:12:09.764 | Sszorak | 4 | 21 | 588,551,384 | 116,774 (0.01984%) | 0 (0%)
WoWCombatLog-111426_104931.txt | 12:42:34.856 | Ula'tek | 4 | 78 | 1,212,739,829 | 36,791 (0.00303%) | 0 (0%)
WoWCombatLog-111426_104931.txt | 13:10:29.626 | Kith'ix | 4 | 34 | 568,822,404 | 248,850 (0.04375%) | 0 (0%)
WoWCombatLog-111426_104931.txt | 13:25:45.592 | Nymrissa Wavecaller | 3 | 4 | 554,272,822 | 12,136 (0.00219%) | 0 (0%)
WoWCombatLog-112126_105916.txt | 11:21:45.299 | Nek'zali the Soulcoiler | 7 | 42 | 467,778,892 | 19,739 (0.00422%) | 0 (0%)
WoWCombatLog-112126_105916.txt | 11:55:24.038 | Vashnik the Malignant | 4 | 4 | 511,265,557 | 6,257 (0.00122%) | 0 (0%)
WoWCombatLog-112126_105916.txt | 12:24:48.946 | Sszorak | 7 | 7 | 511,100,790 | 6,286 (0.00123%) | 0 (0%)
WoWCombatLog-112126_105916.txt | 13:18:27.552 | Ula'tek | 7 | 28 | 1,143,139,549 | 136,292 (0.01192%) | 0 (0%)
WoWCombatLog-112126_105916.txt | 13:45:52.135 | Kith'ix | 5 | 6 | 504,215,250 | 12,931 (0.00256%) | 0 (0%)
WoWCombatLog-112126_105916.txt | 14:00:01.745 | Nymrissa Wavecaller | 5 | 21 | 336,527,552 | 89,212 (0.02651%) | 0 (0%)

### Retail wipes

File | END (local) | Boss | Late lethal ms | Death ms | In pull | 0–100 ms | >100–1000 ms
---|---|---|---:|---:|---:|---:|---:
Archive-WoWCombatLog-092626_103957.txt | 12:12:30.774 | Ula'tek | — | — | 546,065,412 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 12:19:54.720 | Ula'tek | — | — | 607,718,324 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 12:27:50.765 | Ula'tek | — | — | 670,645,607 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 12:33:14.482 | Ula'tek | — | — | 249,359,330 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 12:38:53.664 | Ula'tek | — | — | 690,258,825 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 12:45:03.197 | Ula'tek | — | — | 285,185,698 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 12:51:38.847 | Ula'tek | — | — | 623,607,212 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 12:57:57.025 | Ula'tek | — | — | 643,786,849 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 13:03:10.820 | Ula'tek | — | — | 422,987,880 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 13:19:47.794 | Ula'tek | — | — | 289,452,789 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 13:27:41.250 | Ula'tek | — | — | 1,077,423,342 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 13:39:09.458 | Ula'tek | — | — | 1,115,342,988 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 13:46:28.678 | Ula'tek | — | — | 784,827,734 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 13:56:11.201 | Ula'tek | — | — | 1,178,728,042 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 13:59:57.863 | Ula'tek | — | — | 297,894,635 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-092626_103957.txt | 14:12:15.193 | Ula'tek | — | — | 1,480,854,483 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-100326_105030.txt | 10:53:52.876 | Nek'zali the Soulcoiler | — | — | 55,431 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-100326_105030.txt | 12:52:25.998 | Ula'tek | — | — | 724,236,631 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-100326_105030.txt | 13:03:05.612 | Ula'tek | — | — | 1,607,478,328 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-100326_105030.txt | 13:17:52.378 | Ula'tek | — | — | 819,913,875 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-100326_105030.txt | 13:26:34.165 | Ula'tek | — | — | 1,411,887,636 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-100326_105030.txt | 13:29:50.396 | Ula'tek | — | — | 225,921,007 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-100326_105030.txt | 13:35:21.686 | Ula'tek | — | — | 780,600,705 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-100326_105030.txt | 13:46:56.665 | Ula'tek | — | — | 1,726,469,385 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-100326_105030.txt | 13:53:50.849 | Ula'tek | — | — | 801,455,310 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-100326_105030.txt | 13:57:19.739 | Ula'tek | — | — | 304,163,365 | 0 (0%) | 0 (0%)
Archive-WoWCombatLog-100326_105030.txt | 14:05:29.353 | Ula'tek | — | — | 1,243,092,157 | 0 (0%) | 0 (0%)
WoWCombatLog-103126_111455.txt | 11:37:35.999 | Ula'tek | — | — | 785,743,430 | 0 (0%) | 0 (0%)
WoWCombatLog-103126_111455.txt | 11:45:57.588 | Ula'tek | — | — | 1,201,554,114 | 0 (0%) | 0 (0%)
WoWCombatLog-103126_111455.txt | 11:58:23.625 | Ula'tek | — | — | 1,352,054,921 | 0 (0%) | 0 (0%)
WoWCombatLog-103126_111455.txt | 12:21:55.506 | Ula'tek | — | — | 1,326,606,076 | 0 (0%) | 0 (0%)
WoWCombatLog-103126_111455.txt | 12:32:58.885 | Ula'tek | — | — | 1,503,141,310 | 0 (0%) | 0 (0%)
WoWCombatLog-103126_111455.txt | 12:57:12.992 | Kith'ix | — | — | 55,653 | 0 (0%) | 0 (0%)
WoWCombatLog-110126_105949.txt | 11:03:35.513 | Nek'zali the Soulcoiler | — | — | 43,123 | 0 (0%) | 0 (0%)
WoWCombatLog-110126_105949.txt | 11:55:49.207 | Sszorak | — | — | 125,445,892 | 0 (0%) | 0 (0%)
WoWCombatLog-110126_105949.txt | 12:57:21.109 | Ula'tek | — | — | 127,517 | 0 (0%) | 0 (0%)
WoWCombatLog-110126_105949.txt | 13:00:41.562 | Ula'tek | — | — | 40,814 | 0 (0%) | 0 (0%)
WoWCombatLog-110126_105949.txt | 13:06:51.605 | Ula'tek | — | — | 103,236,736 | 0 (0%) | 0 (0%)
WoWCombatLog-110126_105949.txt | 13:16:00.615 | Ula'tek | — | — | 410,396,141 | 0 (0%) | 0 (0%)
WoWCombatLog-110126_105949.txt | 13:24:13.886 | Ula'tek | — | — | 353,870,178 | 0 (0%) | 0 (0%)
WoWCombatLog-110726_105256.txt | 10:56:15.200 | Nek'zali the Soulcoiler | — | — | 16,973 | 0 (0%) | 0 (0%)
WoWCombatLog-110726_105256.txt | 11:28:57.214 | Vashnik the Malignant | — | — | 286,542 | 0 (0%) | 0 (0%)
WoWCombatLog-110726_105256.txt | 11:29:53.718 | Vashnik the Malignant | — | — | 674,669 | 0 (0%) | 0 (0%)
WoWCombatLog-110726_105256.txt | 11:55:40.893 | Sszorak | — | — | 1,620,437 | 0 (0%) | 0 (0%)
WoWCombatLog-111426_104931.txt | 11:30:32.201 | Vashnik the Malignant | — | — | 22,233 | 0 (0%) | 0 (0%)
WoWCombatLog-111426_104931.txt | 13:04:50.949 | Kith'ix | — | — | 523,011,005 | 0 (0%) | 0 (0%)
WoWCombatLog-111426_104931.txt | 13:20:27.548 | Nymrissa Wavecaller | — | — | 344,820,699 | 0 (0%) | 0 (0%)
WoWCombatLog-112126_105916.txt | 11:00:11.305 | Nek'zali the Soulcoiler | — | — | 35,097 | 0 (0%) | 0 (0%)
WoWCombatLog-112126_105916.txt | 11:50:20.035 | Vashnik the Malignant | — | — | 221,764 | 0 (0%) | 0 (0%)
WoWCombatLog-112126_105916.txt | 13:03:44.288 | Ula'tek | — | — | 1,125,610,803 | 0 (0%) | 0 (0%)
WoWCombatLog-112126_105916.txt | 13:09:00.737 | Ula'tek | — | — | 588,049,242 | 0 (0%) | 0 (0%)
WoWCombatLog-112126_105916.txt | 13:39:47.944 | Kith'ix | — | — | 383,884,064 | 0 (0%) | 0 (0%)

### Forever

File | END (local) | Boss | Late lethal ms | Death ms | In pull | 0–100 ms | >100–1000 ms
---|---|---|---:|---:|---:|---:|---:
forever_ragefire_chasm.txt | 22:13:03.423 | Taragaman the Hungerer | 2 | 10 | 2,063 | 213 (10.32477%) | not observed
