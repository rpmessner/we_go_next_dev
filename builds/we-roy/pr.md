## Summary

After the move to this machine every catalogued log still points at its old `/mnt/e/...` path, so anything that re-reads a log file failed. Readers now ask one resolver where the file is today. The stored path is provenance and is not rewritten.

```text
LogPath.resolve(row)
  candidates = stored path, <logs folder>/<name>, <logs folder>/warcraftlogsarchive/Archive-<name>
  keep candidates that prove identity
    fingerprint on the row  -> same head digest
    no usable digest        -> same recorded size
    and never shorter than the bytes already imported
  one match   -> {:ok, path}
  none on disk -> {:error, :missing}
  none match  -> {:error, :identity_mismatch}
  several     -> {:error, :ambiguous}
```

```diff
+bronze/log_path.ex            # the resolver; never writes
+mix wgn.log_paths             # lists rows that cannot be found, without SQL
 importer.ex                   # re-import resolves before it resets anything; reads use the resolved path
 analysis/tools/log_events.ex, discovery.ex, encounter_store.ex,
 tonight/open_pull.ex, file_watcher.ex   # read through the resolver
 encounter_live/index.ex       # picker shows a moved log once, or "File missing"
 bronze/combat_log_reconciler.ex
+  the existing live-to-archive path rewrite now applies only inside one logs folder
```

The one existing writer of `file_path` (a live log moving into the archive in the same folder) is kept as it was.

## Try it

Against your real data, read-only, from `we_go_next/`:

```sh
mix wgn.log_paths
```

Prints `Resolved 30/30 combat logs; 0 unresolved.`

A preview with made-up rows is at http://127.0.0.1:4122/ : the September 6 archive appears once and re-imports to one Test Boss pull; pick September 5 to see "File missing".

## Evidence

- **Before:** the resolver test returned `:missing` for a moved archive, `log_events` failed with `no such file or directory`, and discovering a log in a new folder rewrote the old row's path.
  **After:** those tests pass: the moved file resolves, the Tool returns the event, catalogue and dimension paths are unchanged, an ambiguous match registers no duplicate, a failed replay deletes nothing.
- Run by the coordinator against the restored dev database and the real logs folder: `Resolved 30/30 combat logs; 0 unresolved.`
- `mix quality` on the branch: exit 0 (build's run: 7 features, 641 tests, 0 failures, 7 skipped); re-run by the publish step after merging main.
- **Not verified:** a real re-import of one of the 30 logs (the build was held to read-only on real data), and a live log growing while WoW writes to it.

Preview captures, made-up data:

| Resolved | Unresolved |
| --- | --- |
| ![resolved](https://github.com/rpmessner/we_go_next_dev/blob/1c86d78f5dcc91cbf947afb1c3348274c04c5d95/we-roy/resolved.png?raw=true) | ![unresolved](https://github.com/rpmessner/we_go_next_dev/blob/1c86d78f5dcc91cbf947afb1c3348274c04c5d95/we-roy/unresolved.png?raw=true) |
| The moved archive is listed once and its pull loads. Before this change it did not exist as a state: the file read failed. | A row with no file on disk says "File missing". New. |

## Merge Danger

**Door:** two-way

No schema or data change; reverting restores the old reads.

**Blast Radius:** import

The importer's file handling changed shape (resolve first, then reset, then read by resolved path). A fault there would show as re-import or live sync failing, not as wrong data: nothing is reset before the file is found.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
