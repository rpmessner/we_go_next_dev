---
id: we-cqa.3
title: "Question limits, Cancel, Continue and Retry"
type: feature
status: closed
priority: 2
parent: we-cqa
blocked_by: ["we-cqa.2"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-11-01
close_reason: "Merged 111eb09. Suite 617/0; budget TLA model 2,326 states. Dev: answered Claude question shows $0.36 / $5.00 session, $0.76 / $50 night, 1 subscription question excluded (cost unknown). Legacy question run before accounting shows 0/40 requests (expected; new questions count)."
---

## What to build
Everything that stops or resumes a question, as the checked question-lifecycle model says, with the operator's answer: at a limit, stop and offer continue once.


## Acceptance
- [ ] Spend from API usage, request count and a 10-minute timer enforce $5 per session, 40 requests, and a $50 per night cap
- [ ] The last turn of the budget is reserved for the answer; the timer stops any running state; Tool results are recorded in every state; Continue waits for a running Tool (the four TLC fixes)
- [ ] Cancel, Retry on an API error, and Continue with a new cap (once) work from the page, keeping the partial trail and saying which limit stopped it
- [ ] Property tests show the budget, timer and recording rules hold
