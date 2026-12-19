#!/usr/bin/env python3
"""Index source evidence without confusing archived entrance routes with verified walks."""
import csv
import json
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
OUT = ROOT / "docs" / "station-evidence-index.csv"
MTA_STATIONS = "https://data.ny.gov/d/39hk-dx4f"
MTA_ENTRIES = "https://data.ny.gov/d/i9wp-a4ja"


def read(name):
    return json.loads((DATA / (name + ".json")).read_text())


def main():
    stations = {}
    for dataset in ("nyc_subway_overview", "nyc_sir_overview", "manhattan_network"):
        for row in read(dataset)["stations"]:
            current = stations.setdefault(row["id"], {})
            routes = sorted(set(current.get("routes", [])) | set(row["routes"]))
            current.update(row)
            current["routes"] = routes
            if dataset == "manhattan_network":
                current["borough"] = "M"
    official = {}
    for dataset in ("manhattan_public_entrances", "nyc_outer_public_entrances"):
        for row in read(dataset)["entries"]:
            official[row["id"]] = row
    entries = defaultdict(set)
    for official_id, entry in official.items():
        entries[str(entry["complex"])].add(official_id)
    archived = read("city_walk_pins")
    manhattan = read("manhattan_station_evidence")["profiles"]
    outer = read("nyc_outer_station_evidence")["stations"]
    scope = Counter()
    headers = ["gtfs_id", "station", "borough", "services", "station_complex",
               "evidence_category", "source_note", "station_references",
               "mta_entries_in_complex", "game_archived_pins_in_complex",
               "archived_pins_shifted_over_1m", "official_entry_catalog"]
    with OUT.open("w", encoding="utf-8", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(headers)
        for id, station in sorted(stations.items(), key=lambda pair: (pair[1]["borough"], pair[0])):
            profile = manhattan.get(id, outer.get(id, {}))
            category = profile.get("confidence", profile.get("layout_confidence", "official_roster_only"))
            sources = profile.get("sources", profile.get("public_layout_sources", []))
            links = [link["url"] for link in sources if isinstance(link, dict) and link.get("url")]
            note = profile.get("detail_ru", profile.get("detail", profile.get("public_level_evidence", "")))
            complex_id = str(station["complex"])
            records = entries[complex_id]
            pins = [archived[key] for key in records if key in archived]
            displaced = sum(abs(float(pin.get("offset_m", 0))) > 1 for pin in pins)
            writer.writerow([id, station["name"], station["borough"], " ".join(station["routes"]),
                             complex_id, category, note, " | ".join(links or [MTA_STATIONS]),
                             len(records), len(pins), displaced, MTA_ENTRIES])
            scope[category] += 1
    print(f"{len(stations)} public station records, {len(entries)} entrance complexes, {sum(scope.values())} evidence rows")
    for category, count in sorted(scope.items()):
        print(category, count)


if __name__ == "__main__":
    main()
