---
id: we-cqa.2
title: "Analysis page: ask and read an answer in the tree"
type: feature
status: closed
priority: 2
parent: we-cqa
blocked_by: ["we-cqa.1"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-30
closed: 2026-11-01
close_reason: "Merged 2dd3695. /analysis renders on dev against the real Sept 6 log (night > encounter > pull tree, saved Sszorak pull 5 question under its pull; dev screenshot). Build evidence: LiveView tests for empty/running/answered/reload with stubbed model, page-state table + TLC (52 states), merged suite 522/0. Model picker defaults to 'Choose a model' by design."
---

## What to build
The first screen: the operator asks a typed question about the log and reads the answer in the hierarchical tree, as in the design brief.

## Interfaces
Consumes: the question process API from the agent loop ticket.


## Acceptance
- [ ] A top-level Analysis nav entry opens a page scoped to the active log, showing the night > encounter > pull tree with questions under their scope
- [ ] Typing a question and pressing Ask starts the question process; progress and the answer stream in; one answer is shown at a time, no scrolling transcript
- [ ] Reloading the page restores the tree and answers from the database
- [ ] LiveView tests for the empty, running and answered states
