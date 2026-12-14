---
id: we-yv9
title: "Attribute pet and guardian damage done to owning players"
type: task
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-29
closed: 2026-10-29
close_reason: "Implemented: NIF owner_guid + projector pet_owner_map; silver tests 27/27, non-feature suite green (8 Wallaby failures are chromedriver 'invalid session id', unrelated)"
---

## Why
silver.damage_done dropped all pet/guardian damage (source GUID is the pet, not a Player-), undercounting pet specs (Demonology, BM, WW Xuen, etc.).

## Acceptance criteria
- Parser NIF emits owner_guid from the advanced block only when infoGUID == source GUID and owner is a Player- GUID (pet melee lines).
- Projector builds a full-pass pet->owner map from SPELL_SUMMON and swing ownerGUID, and attributes pet/guardian damage to the owner.
- Real-log fixture test (Twin Fangs pull, felguard + Imp Lord) covers both evidence paths.
