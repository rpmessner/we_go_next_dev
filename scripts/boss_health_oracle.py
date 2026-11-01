#!/usr/bin/env python3
"""Read-only CSV oracle, independent of the NIF/projector. Emit pull summaries.
Optionally retain boundaries and max/last candidate observations as a small replay.
"""
import csv
import json
import sys

source = sys.argv[1]
fixture = sys.argv[2] if len(sys.argv) > 2 else None
pull = None
results = []
retained = []
with open(source) as stream:
    for line in stream:
        if "  " not in line:
            continue
        timestamp, payload = line.rstrip().split("  ", 1)
        kind = payload.split(",", 1)[0]
        if kind == "ENCOUNTER_START":
            fields = next(csv.reader([payload]))
            pull = dict(encounter_id=fields[1], name=fields[2], start=timestamp,
                        difficulty=int(fields[3]), units={}, lines=[line])
        elif kind == "ENCOUNTER_END" and pull:
            fields = next(csv.reader([payload]))
            units = list(pull.pop("units").values())
            largest = max((u["max_hp"] for u in units), default=0)
            bosses = [u for u in units if u["max_hp"] * 2 >= largest]
            pull["success"] = fields[5] == "1"
            pull["bosses"] = [{k: v for k, v in u.items() if k != "lines"} for u in bosses]
            pull["remaining"] = (sum(u["hp"] for u in bosses) / sum(u["max_hp"] for u in bosses)
                                 if bosses else None)
            # Retain all candidates, so the half-largest exclusion is replayed too.
            retained.extend(pull.pop("lines"))
            retained.extend(sorted(set(l for u in units for l in u["lines"])))
            retained.append(line)
            results.append(pull)
            pull = None
        elif pull and kind in {"SPELL_DAMAGE", "SPELL_PERIODIC_DAMAGE", "RANGE_DAMAGE", "SWING_DAMAGE"}:
            fields = next(csv.reader([payload]))
            offset = 9 if kind == "SWING_DAMAGE" else 12
            guid_index = 1 if kind == "SWING_DAMAGE" else 5
            flags_index = guid_index + 2
            if len(fields) < offset + 19 or fields[offset] != fields[guid_index]:
                continue
            guid = fields[guid_index]
            flags = int(fields[flags_index], 16)
            if not guid.startswith(("Creature-", "Vehicle-")) or not flags & 0x40 or flags & 0x117:
                continue
            hp, max_hp = int(fields[offset + 2]), int(fields[offset + 3])
            if max_hp <= 0 or not 0 <= hp <= max_hp:
                continue
            units = pull["units"]
            old = units.get(guid)
            max_line = line if not old or max_hp >= old["max_hp"] else old["lines"][0]
            units[guid] = dict(guid=guid, name=fields[guid_index + 1], hp=hp,
                               max_hp=max(max_hp, old["max_hp"] if old else 0),
                               observed_at=timestamp, lines=[max_line, line])
if fixture:
    if len(sys.argv) > 3:
        # Combine a death/recap slice with health evidence in original log order.
        with open(sys.argv[3]) as deaths:
            selected = set(retained) | set(deaths)
        with open(source) as original, open(fixture, "w") as out:
            out.writelines(line for line in original if line in selected)
    else:
        with open(fixture, "w") as out:
            out.writelines(retained)
print(json.dumps(results, indent=2))
