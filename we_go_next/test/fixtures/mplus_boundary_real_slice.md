# M+ boundary regression fixture

Source: `warcraftlogsarchive/Archive-WoWCombatLog-041526_222621.txt`
in the Retail Logs directory. Exact newline-terminated source lines concatenated
in source order; intervening combat events omitted. No synthetic timestamps or IDs.

The first pair is a short raid pull; the orphan challenge end is followed by
challenge starts, a dungeon boss pair, and a challenge end. To test an orphan
encounter end, tests begin this same slice at its second line.

| Source line (1-based) | Source byte offset (0-based) | Bytes |
|---|---|---|
| 290748 | 90701146 | 83 |
| 290786 | 90762249 | 81 |
| 524932 | 162309833 | 75 |
| 524942 | 162311946 | 87 |
| 525453 | 162450653 | 87 |
| 551140 | 170916211 | 77 |
| 573933 | 178347595 | 79 |
| 688119 | 214568171 | 86 |
