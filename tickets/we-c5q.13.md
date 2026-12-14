---
id: we-c5q.13
title: "Which questions do raiders answer with WCL and similar tools, and which should be built-in Analysis questions?"
type: decision
status: closed
priority: 2
parent: we-c5q
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: ["wayfinder:research"]
created: 2026-10-30
closed: 2026-10-30
close_reason: "Catalog of 34 built-in candidates on research/built-in-questions @ 903ba73; selection is a follow-up operator decision"
---

## Question

What do raid leaders and players actually use Warcraft Logs, WoWAnalyzer, WipeFest and similar tools to find out, and which of those should become built-in, selectable Analysis questions?

Operator brief (foreman, 2026-10-30): "common questions as built-in options you can select, things that people commonly use wcl to be able to determine, wiping yes but also low performers/all stars/maybe detecting people who are padding meters but not being effective". Includes how meter padding vs effective damage (priority/add damage, boss damage, damage during key windows) is judged in practice.

Output: a catalog of candidate built-in questions grouped by family (wipes, deaths, mechanics, performance, coaching, own play), each with: what a good answer contains, the combat-log events or medallion data it needs, and whether today's Tools can answer it. Cross-check against docs/ai-analysis/question-corpus.md (the 12 questions already in use).


## Notes
- 2026-10-30 Ryan Messner: Resolved by research: branch research/built-in-questions @ 903ba73 (local, not pushed), docs/research/built-in-analysis-questions.md. 34 candidate questions in 6 families (wipes 7, deaths 6, mechanics 7, performance 8, coaching 3, own play 3); 13 overlap the existing 12, all 12 covered. Today's Tools answer 4 fully, 19 partly, 11 not (mostly performance). Padding in practice: WCL ranks Damage to Bosses separately from Damage Done, excluding encounter-irrelevant adds; raiders filter to priority targets while alive. Gaps: no damage-done/healing Tool (silver.damage_done already has player x target x spell); no per-encounter boss/priority-add list; no time grain on damage done; no boss HP%/phase per pull; deaths Tool drops the read model's survival field (verified: tools/deaths.ex omits it). Sources: WCL founder posts read in full; WCL/Wipefest help pages only via search excerpts (marked); WoWAnalyzer from source.
