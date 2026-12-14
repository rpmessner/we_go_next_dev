---
id: we-cqa.15
title: "Question stuck in Starting when its process fails to start"
type: bug
status: closed
priority: 2
parent: we-cqa
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-01
closed: 2026-11-01
close_reason: "Merged 928a0cf. Suite 633/0; TLC Claude 275 / Codex 1,331 states with DraftIsUnpaid and NoStrandedDraft. Dev: after restart, orphan question c05690a0 moved draft -> failed ('Analysis interrupted by a process restart; Retry to resume')."
---

Found on dev (2026-11-01): the runner crashed in init (savepoint bug, fixed in 6268882), Analysis.ask returned "Could not start question process", and question c05690a0-aedc-46c8-9e83-285672e90653 stayed in state draft with an empty lifecycle. The page shows it as "Starting" forever; recover_orphans only looks at thinking/calling_tool/writing, and QuestionLifecycle has no transition out of draft except ask_builtin/ask_agent.

Acceptance:
- [ ] QuestionLifecycle defines draft -> failed on a start failure (and the TLA+ model and table artifacts include it), with the failure reason recorded; Retry from that state starts a fresh run or is explicitly unavailable, decided in the table.
- [ ] Analysis.ask marks the question failed when the runner cannot start (test: a runner that crashes in init).
- [ ] Recovery at boot also moves orphaned draft questions with no live runner to failed (test), so the existing dev orphan clears on the next restart.
- [ ] Page shows the failed state with its reason, not "Starting" (screenshot).
