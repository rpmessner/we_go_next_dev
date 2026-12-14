## Summary

The docs still pointed at WSL-era log paths. They now name the folders the Proton install writes to, and say what a database restore does not bring back.

```diff
 AGENTS.md
-  Combat logs: /mnt/g/World of Warcraft/_retail_/Logs
+  Retail:  ~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_retail_/Logs
+  Forever: ~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Logs
 docs/OPERATIONS.md
-  logs folder example: /mnt/e/World of Warcraft/_retail_/Logs
+  the same two folders; archives live in warcraftlogsarchive/
+  a database restore does not restore we_go_next/documents/ (DOCUMENTS_ROOT or mix wgn.rebuild_documents)
```

The other half of the ticket was done on the machine, not in this diff: `we_go_next_dev` was restored from the 2026-11-22 dump and the app's logs folder was set through Settings.

## Try it

```sh
cd ~/dev/games/wow-addons/we_go_next_dev/we_go_next
PORT=4000 mix phx.server
```

- http://localhost:4000/ and pick the imported `Archive-WoWCombatLog-090626_103607.txt`: 16 encounters (Nymrissa Wavecaller, Sszorak, The Twin Fangs). Do not press Re-import.
- http://localhost:4000/failures?start_date=2026-09-06&end_date=2026-09-06: 32 mechanics, 18 encounters, 318 failures.
- http://localhost:4000/settings: the retail logs folder, "Folder found".

## Evidence

- **Before:** no `we_go_next_dev` database on this machine; docs named `/mnt/g` and `/mnt/e`.
  **After:** coordinator query on the restored database: 30 `combat_log_files`, 505 `gold.dim_encounter`, 4,504 `gold.fact_failure`; migrations current.
- All 505 encounters have an existing encounter document; 504 read fresh, one stale (Imperator Averzian, June 6).
- Screenshots of the five pages are kept locally in `builds/we-ii3/evidence/` and not embedded: this repository is public and they show real raid data.

**Not verified:** live watching of a log being written, and re-import. All 30 catalogued file paths still say `/mnt/e/...`; that is ticket we-roy. One `/mnt/e` path remains in `docs/OPERATIONS.md`, a DBM addon folder example, not a log path.

## Merge Danger

**Door:** two-way

**Blast Radius:** docs

🤖 Generated with [Claude Code](https://claude.com/claude-code)
