## Summary

Ticket tracking moves from beads to docket, so questions, holds and the go queue work in this repo.

```diff
 we_go_next_dev/
-├── .beads/                 # beads database export and hooks
+├── docket.toml             # prefix "we", document layout exceptions
+├── tickets/                # 120 ticket files converted from beads
+├── .foreman/hooks/         # pre-commit runs `docket check`
 ├── .gitignore              # + builds/*/evidence/
 └── AGENTS.md               # tracker section names docket, not bd
```

`docket.toml` allows the Markdown that is product data or agent guidance (`.agents/skills`, `.gascity`, `docs/ai-analysis`, `docs/state-machines`, analysis and test fixtures) and marks `docs/sessions`, `docs/historical`, `docs/initiatives` and `docs/research` as legacy: existing files can be edited, new ones go where `docket doc path` says.

## Try it

After merge, in the main checkout:

1. `docket ready` lists the unblocked tickets (11 today, `we-37` first).
2. `docket question ls` prints `[]` instead of an error.
3. Put a Go on a ticket in the docket window. It needs this repo in your `~/.config/docket/config.toml` `repos` list first; that file is yours to edit.

## Evidence

- **Before:** `docket question ls` → `error: questions require docket.toml in the main checkout with the ticket prefix`
  **After:** `docket question ls --json` → `[]`
- `docket check` in the worktree at `ddf3621` → `"valid":true,"errors":[]`. It also ran as the pre-commit hook on that commit.
- `docket check --all` reports only the four legacy folders, the same as other docket repos.

**Not verified:** coordinator wake-ups from the docket window, which need the owner config change above. No Elixir code changed, so the app test suite was not run.

## Merge Danger

**Door:** two-way

Reverting restores `.beads/`; ticket edits made after the merge would need converting back by hand.

**Blast Radius:** tooling

The Gas City bullet in `AGENTS.md` still describes a beads-driven factory and is left as is. New session logs are now refused under `docs/sessions/` by `docket check`.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
