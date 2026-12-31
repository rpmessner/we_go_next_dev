# we-zo6 — local verification complete; hosted PR proof pending

Commit `c14e43a9ef4e3ec132f8083fd8869ff92fd5297b` on `chore/we-zo6-statecharts-ci`. Clean worktree. No push, PR or terminal launches. Ticket in progress; `docket check` valid, 0 errors.

`.github/workflows/ci.yml` adds a named step before `mix quality` in Quality on PRs and main pushes. The ~19 s check shares the test build rather than compiling dependencies a second time. Running first makes a broken row fail at the statechart step instead of an application test. `.agents/skills/check-statecharts/SKILL.md` now identifies the job. No model, application, matrix or task changes remain.

## Evidence

- `actionlint` absent. PyYAML loaded the workflow and assertions checked both triggers and main filtering. GitHub API confirmed setup-java v5.7.0 SHA and Temurin release. The action uses its JDK tool cache and enables signature verification on download.
- `gh release download v1.7.4 -R tlaplus/tlaplus -p tla2tools.jar -O /tmp/zo6-tla2tools.jar` and installed jar both hashed to `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`.
- From `we_go_next/`, all Mix commands used `MIX_TEST_PARTITION=_wgn_tlaci TEST_PORT=4082`; created and migrated `we_go_next_test_wgn_tlaci`. Ran the YAML step body under `bash -e` with no `mise` on PATH, direct BEAM binaries, existing Hex MIX_HOME, `JAVA=/home/rpmessner/.local/share/mise/installs/java/temurin-25/bin/java` (Temurin 25.0.5.1+2), `TLA2TOOLS=/tmp/zo6-tla2tools.jar`. Clean → broken → restored exits 0 → 1 → 0. Broken output (matrix path shortened):

```
/tmp/zo6-tla2tools.jar: OK
** (Mix) state-machines/ruleset-flow/RulesetFlow WeGoNext.Rules.SyncFlow: {:matrix_changed, ".../ruleset-flow/implementation-matrix.md"}
state-machines/ruleset-flow/RulesetFlow WeGoNext.Rules.SyncFlow: {:model_only, {"sync", "succeeded", "done"}}
state-machines/ruleset-flow/RulesetFlow WeGoNext.Rules.SyncFlow: {:table_only, {"sync", "succeeded", "failed"}}
exit=1
```

Final gate `MIX_ENV=test mix statecharts` (exit 0): compared PullPipeline 46, Dock 44, analysis-page 145860 / Chart 9, FileIngest 307, fingerprint 22, QuestionLifecycle 275 / Codex 1331, RulesetFlow 8. TLC only: AppFlow 262, freshness 7, question-limits 2326, Watch 38.

```
All 11 models checked; no transition or matrix mismatches.
```

`mix quality` exit 0, zero compiler/Credo warnings. Runtime test logs included the expected failure cases `:eisdir`, `:ingest_busy`, `:killed` (tonight_replay_test.exs:20, file_watcher_test.exs:324). Output:

```
3692 mods/funs, found no issues.
Finished in 59.7 seconds (2.5s async, 57.2s sync)
7 features, 658 tests, 0 failures, 7 skipped
```

## Review against 023e6694fd3611d84de502c13c3b7bf4a8dcdfd5

- Standards: ready. SHA pins, existing working directory and test environment, no extra dependencies in application code. `git diff --check` clean.
- Spec: ready for PR proof. No missing implementation or scope drift. The hosted failure and revert are still required before ticket closure.
- Risk: ready for PR proof. Level 4: ran the parsed step with an empty cached file; `FAILED`, `sha256sum: WARNING: 1 computed checksum did NOT match`, exit 1 before Mix. A tool download outage or bad cache will also block Quality. Check setup and cache logs; delete a corrupt cache before retry. No Critical/Important findings or fixes. Hosted runner setup, JDK resolution/signature, cold curl download, cache save/restore and Actions status were not verified locally.

## Coordinator: prove failure on the PR

1. Publish the feature branch and open its PR. Let the clean Quality run pass so the cache is populated. Record the run URL.
2. On that same branch in a clean checkout, change only `we_go_next/lib/we_go_next/rules/sync_flow.ex:11` from `{:sync, :succeeded, :always, :done, [:synced]}` to `{:sync, :succeeded, :always, :failed, [:synced]}`. Leave the matrix and model untouched. Stage only that file and commit as a temporary CI proof. Record its SHA.
3. Push `git push origin chore/we-zo6-statecharts-ci:chore/we-zo6-statecharts-ci`. Wait for that SHA's PR check (`gh pr checks --watch`). In CI → Quality → Check statecharts against TLA+ models, confirm checksum OK, the three diagnostics above and exit 1. Save the failing job URL and output before reverting; a setup failure is not proof.
4. `git revert --no-edit <temporary-proof-sha>` on the branch, repeat the named push, then `gh pr checks --watch`. Confirm the statechart step and Quality pass, the table has no net diff, and attach both run links to the ticket. Do not merge the probe.
