# Fingerprint lifecycle

`Bronze.FingerprintLifecycle` selects refresh and archive comparison effects.
`CombatLogFile` persists refreshed samples under the ingest lock;
`Bronze.CombatLogReconciler` compares candidates after checking user, filename
suffix, and minimum recorded file size.

| Saved evidence | Sync/import | Archive comparison |
|---|---|---|
| Missing or SHA-256 of empty input | Read current head | Existing weak filename/size fallback, with warning |
| Known 1–4,095 bytes | Refresh current head | Hash exactly the saved prefix length |
| Known 4,096 bytes | Keep fixed | Hash all 4,096 bytes |
| Legacy nonempty hash, unknown length | Keep fixed | Compare current full-head hash only |

`file_size` is parse progress metadata, not the historical sample length. Do not
backfill `head_bytes` from it. Legacy short hashes with lost sample lengths
remain conservative nonmatches if the archive has grown. Empty digests carry
no identity evidence, so they use the already-supported missing-hash fallback.
The original log 24 archive's first 4,096 bytes hash to
`06f47a27b9c523fc3e17c0fbf26baa62e42ac865cef8e6d7220b78be45b1785c`.

When a hash changes, the same transaction repairs gold provenance scoped to the
old source path and old hash. Existing pull IDs, facts and document keys stay;
derivation stamps are not advanced until actual reimport/rebuild. This avoids
creating new pulls while the originals remain stale.

## Verification

The model abstracts 4,096 bytes to a window of 2 (empty, short, full).
`Refresh` collapses the adapter's synchronous `read_head` request and sampled
byte response into one transition; read errors leave the persisted state alone.
TLC reached 22 states and 88 steps; all six invariants and deadlock checking
passed. `tlc-report.md` records the result. No bug paths remain in this model.
The chart merges archive self-loops and observations that leave the visible
state unchanged (74 model steps). There are no hidden cross-state edges.

The model checks comparison *selection*, not SHA-256 collision resistance,
filesystem races, database transactions, watcher scheduling, or file replacement.
Those need adapter tests. The model does not claim new evidence for legacy
unknown-length hashes. Random-sequence property tests mirror all six rules;
integration tests exercise empty/short registration, growth, mismatched/full
archives, legacy repair, gold identity preservation, and force reimport.

Regenerate TLC artifacts into a fresh output directory:

```bash
TLA2TOOLS=/tmp/claude-1000/statechart-tools/tla2tools.jar JAVA=/usr/bin/java \
  ~/.claude/skills/statechart/scripts/statechart \
  docs/state-machines/fingerprint/Spec.tla \
  --view docs/state-machines/fingerprint/view.ts --out /tmp/fingerprint-model-new
```

Regenerate implementation artifacts from the app directory (no database needed):

```bash
MIX_ENV=test MIX_TEST_PARTITION=_fprint mix run --no-start -e '
  m = WeGoNext.Bronze.FingerprintLifecycle
  File.write!("../docs/state-machines/fingerprint/implementation-matrix.md", m.matrix())
  File.write!("../docs/state-machines/fingerprint/implementation.mmd", m.diagram())
'
```
