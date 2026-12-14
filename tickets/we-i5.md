---
id: we-i5
title: "5. Encounter Document Read Models"
type: epic
status: in_progress
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: ["linear-project"]
created: 2026-06-29
closed: null
close_reason: null
---

Per-encounter JSON documents as the medallion's read-model product; frontend renders from documents. Reworked 2026-07-06 (JSON-first) - see docs/ENCOUNTER_DOCUMENTS_DESIGN.md.

Per-encounter JSON documents as the medallion's read-model product: versioned document contract, build-time generator (serializes existing EncounterDetail/ObservedMechanics read models), FileSystem+R2 document store seam, and the local frontend rendering from documents. Reworked 2026-07-06 from 'Gold Encounter Detail Read Models' (per-section gold read models are no longer needed — the document boundary provides 'no silver at render time'). Design: docs/ENCOUNTER_DOCUMENTS_DESIGN.md; initiative doc: docs/initiatives/05-encounter-documents.md.

## Notes
Migrated from Linear project "5. Encounter Document Read Models" (team WE) on 2026-10-18 (hard cutover; Linear is now a frozen archive).
Linear project status: In Progress. Linear priority: No priority.
