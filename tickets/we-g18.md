---
id: we-g18
title: "State machines for every stateful feature"
type: epic
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-10-31
close_reason: "All 12 children closed. Every stateful feature in the inventory runs on a StateTable table with property tests; TLA+ models for ingest, watch, question runner and the catalog sync flow under docs/state-machines/. Fixed: ruleset demotion (then rulesets collapsed into one live catalog), watch reverting mid-sync and not restoring on boot, failed pulls skipped forever, two writers on parse progress, stuck loading, admin gear crash, four freshness classifiers, runner process leak and orphans, rebuilt_at timezone, reset pulls shown as wipes, Settings log mismatch. Mirror/uploads removed. Main suite 483/0; dev verified after each merge."
---

## Goal
Every stateful feature in the app runs on an explicit transition table (from, event, guard, to, effects) with a pure step on WeGoNext.StateTable, an adapter for the effects, and property tests; and the bugs the tables expose are fixed.

## Why
The operator asked for a pass that puts state machines on all stateful features, front and back, and handles the fallout. The inventory (docs/state-machines/inventory.md) found confirmed and likely bugs in rulesets, ingest, live watching, uploads, page state and the question runner.

## Method
High-risk machines (ruleset, ingest, watcher, question runner) start with a TLA+ model and a statechart chart so undefined transitions and edge cases show up before code; models and charts go under docs/state-machines/. Behaviour changes that are product decisions go to the operator on foreman. Dead state is removed inside the ticket that owns its feature; no separate cleanup.

## Operator decisions
Watching defaults on for an imported or viewed log and turns itself off after 30 minutes (configurable) with no log writes; restored on boot. Uploading and the public mirror are removed.

## Ask-first boundaries
Schema changes beyond those named in a ticket; changing fact semantics; any paid model run.
