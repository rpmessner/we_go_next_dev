---
id: we-e1m
title: "Two analysis dock tests fail on main: dock expected gone after close"
type: bug
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-14
closed: 2026-12-13
close_reason: "PR 15 merged by the owner (f9d811b): the page objects now wait for LiveView to remove the dock and follow-up context. Both tests pass in CI on main and on every PR since (633 tests, 0 failures). The skills coordinator's build terminal, worktree and preview for it are gone."
---

## Context
Found 2026-12-13 by a skills build (sk-9ro.5) while proving devserve previews; reproduced unchanged at main 506059a, so not caused by that work. Filed from the skills coordinator at the owner's choice (skills question sk-q-07b74d35a702861a); this ticket also carries the skills proof sk-9ro.3: the build checks its fix in a devserve preview.

mix test fails in:
- we_go_next/test/we_go_next_web/live/analysis_entry_test.exs:93 (refute has_element?(view, "#analysis-dock") after clicking #close-analysis-dock)
- we_go_next/test/we_go_next_web/live/analysis_test.exs:51 (#follow-up-context expected gone)

Unknown which is wrong: the page (the dock or follow-up context stays when it should close) or the tests (behaviour changed on purpose). Reproduce in the browser first.

## Acceptance
- [ ] Cause named with evidence: what the page does in a browser when the dock is closed and when a follow-up context is dismissed
- [ ] Fix at the right place (page or tests); both tests pass; full mix test has no new failures; mix precommit if present
- [ ] Browser check on a devserve preview from the build's worktree: before/after screenshots of the dock closing

## Notes
- 2026-12-14 user: Cause (build, 2026-12-13): the page is right; the tests raced LiveView. The dock and follow-up context are removed 4-12 ms after the click and Wallaby's refute_has checks once. Fix f9d811b on fix/we-e1m-analysis-dock-tests: assert_has(css(..., count: 0)) in two page objects. Full suite 633 tests, 7 features, 0 failures; mix quality clean. Awaiting the owner's choice of how to publish (skills question on sk-9ro.3).
