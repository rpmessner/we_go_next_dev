#!/usr/bin/env python3
"""Extract Twin Fangs death/recap evidence without modifying the source log.

Usage: python3 scripts/extract_tonight_fixture.py SOURCE_LOG OUTPUT [--all-bosses]
This is a death-analysis slice, not a complete damage/healing fixture.
"""
import collections
import csv
import sys


def extract(source, destination, scope=None):
    active = False
    kept = {}
    buffers = collections.defaultdict(collections.deque)
    damage = {"SPELL_DAMAGE", "SPELL_PERIODIC_DAMAGE", "RANGE_DAMAGE", "SWING_DAMAGE",
              "ENVIRONMENTAL_DAMAGE", "SPELL_INSTAKILL", "UNIT_DIED"}
    with open(source) as handle:
        for number, line in enumerate(handle):
            if "  ENCOUNTER_START," in line:
                active = scope == "--all-bosses" or '"The Twin Fangs"' in line
                buffers.clear()
                if active:
                    kept[number] = line
                continue
            if not active:
                continue
            if "  ENCOUNTER_END," in line:
                kept[number] = line
                active = False
                continue
            timestamp, payload = line.split("  ", 1)
            event = payload.split(",", 1)[0]
            if event == "COMBATANT_INFO":
                kept[number] = line
                continue
            if event not in damage | {"SPELL_AURA_APPLIED", "SPELL_AURA_REMOVED", "SPELL_CAST_SUCCESS"}:
                continue
            fields = next(csv.reader([payload]))
            if event not in damage:
                if len(fields) > 9 and fields[9] == "5384":
                    kept[number] = line
                continue
            if len(fields) <= 5 or not fields[5].startswith("Player-"):
                continue
            clock = timestamp.split(" ")[1].split("-")[0]
            hour, minute, second = clock.split(":")
            now = int(hour) * 3600 + int(minute) * 60 + float(second)
            queue = buffers[fields[5]]
            while queue and now - queue[0][0] > 10:
                queue.popleft()
            queue.append((now, number, line))
            if event == "UNIT_DIED":
                for _, index, raw in queue:
                    kept[index] = raw
    with open(destination, "w") as handle:
        handle.writelines(kept[index] for index in sorted(kept))


if __name__ == "__main__":
    extract(*sys.argv[1:])
