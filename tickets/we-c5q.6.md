---
id: we-c5q.6
title: "What starter Tools does the first slice ship?"
type: decision
status: closed
priority: 2
parent: we-c5q
blocked_by: ["we-c5q.1","we-c5q.3"]
related: []
supersedes: []
discovered_from: null
labels: ["wayfinder:grilling"]
created: 2026-10-29
closed: 2026-10-29
close_reason: "Primitives only: list_pulls, pull_summary, deaths, failures, damage_taken, interrupts, log_events (raw bronze, ships before Initiative 7)"
---

## Question

Which Tools ship in the first slice, chosen from the question corpus and the read-path findings?

For each Tool: the question family it serves, the layer it reads (bronze range, silver, gold), parameters, and why the agent could not answer the same questions acceptably without it. Aim for the smallest set that answers most of the corpus.


## Notes
- 2026-10-29 Ryan Messner: Resolution (grilling via foreman requests, 2026-10-29); operator accepted all three recommendations.
  
  1. Primitives only. One Tool per layer read; composites (pull comparison, unruled-spell ranking, per-player coaching) are deliberately left out so sessions show how the agent composes them and retros promote the repeated ones. Accepted cost: early sessions make more Tool calls.
  2. Starter set (corpus refs from docs/ai-analysis/question-corpus.md):
     - list_pulls(boss | night): pulls with outcome, duration, ids. Navigation for Q2, Q3, Q11.
     - pull_summary(pull): encounter document overview, roster, pull signals. Q1, Q4, Q12.
     - deaths(pulls): deaths with killing blow and recap. Q1, Q4, Q5, Q6.
     - failures(pulls, player?, mechanic?): gold.fact_failure across pulls. Q2, Q7, Q10, Q11.
     - damage_taken(pulls, spell?, player?): silver player x spell hits and amounts. Q7, Q9.
     - interrupts(pulls): kickable casts, kicks, misses. Q8.
     - log_events(pull, filters, time window): filtered raw events from a bronze re-parse of one pull. Q5, Q6, Q12 and anything else.
  3. log_events ships in the first slice, before Initiative 7. It needs a filtered parse entry point in the NIF, built alongside we-p7i (ReleaseSafe + dirty scheduler).
