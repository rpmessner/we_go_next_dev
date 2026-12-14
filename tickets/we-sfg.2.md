---
id: we-sfg.2
title: "Discovery Tool: rank uncatalogued spells with hit-pattern evidence"
type: feature
status: closed
priority: 1
parent: we-sfg
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-10-31
close_reason: "Merged a4b552d. Live on dev over MCP: night scope 2.64 s, Twin Fangs 2.33 s (was timing out at 5 s); Toxic Fumes ranks first (1.74B damage, 8 pulls, 15 killing blows). Root cause per-hit suffix reads fixed in the filtered parser; output identical to before across all 40 pages; scripts/bench_discovery.exs guards the budget. Suite 495/0."
---

Operator focus (2026-10-31): real-time mechanic discovery for WoW Forever, chat-driven, LLM analysis -> static rules. Today the agent does this by hand with log_events (corpus Q9; the we-sk0 build computed targets-per-cast and ST/AOE manually). This Tool makes it one call. Forever bosses may have no BigWigs data, so the log evidence must stand on its own.


## Acceptance
- [ ] A session-scoped Analysis Tool ranks spells that hurt players and have no active catalog mechanic, over chosen pulls or the night
- [ ] Each candidate carries evidence: total damage and hits, players hit, distinct targets per cast (sparsity), ST vs AOE share, recurrence across pulls, killing-blow count, and the pulls/timestamps to cite
- [ ] Bounded envelope under the 8 KB cap with cursors; read-only
- [ ] Real-log test on Sept 6: Toxic Fumes and Eternal Venom rank as raid-wide (all players, every pull) while Corrosive Spit shows sparse hits, matching the we-sk0 classification evidence

## Notes
- 2026-10-31 Ryan Messner: Coordinator dev check (2026-10-31), merged code on the real dev DB and the real log at /mnt/e: discovery over the session default (18 pulls) and over pulls 445-452 times out at 5,000 ms every time (4 calls); pull [445] alone takes 2,462 ms. Raw read of pull 445's 58.7 MB byte range takes 0.23 s from /mnt/e and 0.05 s from /tmp, so I/O is not the cause. The build's 1.97 s / 2.38 s timings were on the /tmp copy and the test DB. Reopened: profile on dev (read-only) and fix so the night scope fits the 5 s budget; this Tool is for live Forever logs on /mnt/e.
- 2026-10-31 Ryan Messner: Follow-up dev performance verified; changes left uncommitted for coordinator review. Real we_go_next_dev/log 30/original /mnt/e archive, read-only: final executor single 445=684.7ms, 445-452=2584.5ms, all 18 pulls=2432.8ms. Root cause: per-hit suffix pread calls (23.0s/29.5s); suffix now preserved by filtered parser, bronze enrichment bounded after rank/cursor and shared across page candidates, max four readers. Exact old/new equality across all 334 real-dev candidate/pull evidence rows and 40 executor pages; max continuation 3260.2ms, all under 5s/8192 bytes. Added scripts/bench_discovery.exs with read-only connections/no background workers/3s first-page budget, plus suffix/lazy-pagination regressions. Gates: 5 features, 495 tests, 0 failures, 7 skipped; original /mnt/e replay 8 tests/0 failures; credo clean, format and warnings-as-errors pass. Detailed before/after phases and logs appended to /tmp/briefs/wgn-discover.report.md under Follow-up: performance on dev. Ticket remains in progress pending coordinator review.
