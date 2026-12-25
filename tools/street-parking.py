#!/usr/bin/env python3
"""Turns OpenStreetMap data into ParkAndRide/Resources/Streets/street-parking.json.

The raw file comes from the `street-data` branch, whose workflow asks Overpass for
every street in Israel with parking tags and keeps the answer on `street-data-out`:

    git show origin/street-data-out:raw.json.gz | gunzip > raw.json
    python3 tools/street-parking.py raw.json
"""
import json
import pathlib
import sys

ALLOWED = {"yes", "lane", "street_side", "on_kerb", "half_on_kerb", "both", "separate", "parallel"}
CLOSED = {"private", "customers", "bus", "official", "no"}
SIDES = ("both", "left", "right")


def is_allowed(tags, side):
    if f"parking:{side}" in tags:
        return tags[f"parking:{side}"] in ALLOWED
    # Much of central Tel Aviv only names the residents' zone, which exists where people may park.
    return (tags.get(f"parking:lane:{side}") not in (None, "no")
            or tags.get(f"parking:{side}:zone") is not None)


def allowed_sides(tags):
    return [side for side in SIDES
            if is_allowed(tags, side)
            and tags.get(f"parking:{side}:access") not in CLOSED
            and tags.get(f"parking:{side}:restriction") is None]


def is_paid(tags, sides):
    if tags.get("parking:type") in ("paid", "free"):
        return tags["parking:type"] == "paid"
    fees = {tags.get(f"parking:{side}:fee") for side in sides} - {None}
    if tags.get("amenity") == "parking" and "fee" in tags:
        fees = {tags["fee"]}
    return None if not fees else fees != {"no"}


def zone(tags, sides):
    zones = {tags.get(f"parking:{side}:zone") for side in sides} | {tags.get("parking_zone")}
    zones = {z for z in zones if z and z.isdigit()}
    return zones.pop() if len(zones) == 1 else None


def main(source):
    streets = []
    for way in json.loads(pathlib.Path(source).read_text())["elements"]:
        tags = way["tags"]
        is_bay = tags.get("amenity") == "parking"
        sides = [] if is_bay else allowed_sides(tags)
        name = tags.get("name:he") or tags.get("name")
        # Bays beside the road seldom have a name; the street they belong to has its own tags.
        if not name or is_bay or not sides or tags.get("access") in CLOSED:
            continue
        if name.isdigit():
            name = f"רחוב {name}"
        street = {"name": name, "path": [round(v * 1e5) for p in way["geometry"]
                                         for v in (p["lat"], p["lon"])]}
        if tags.get("name:en"):
            street["english"] = tags["name:en"]
        if (paid := is_paid(tags, sides)) is not None:
            street["paid"] = paid
        if (number := zone(tags, sides)) is not None:
            street["zone"] = number
        streets.append(street)
    streets.sort(key=lambda s: (s["name"], s["path"]))
    target = pathlib.Path(__file__).parent.parent / "ParkAndRide/Resources/Streets/street-parking.json"
    target.write_text(json.dumps(streets, ensure_ascii=False, separators=(",", ":")))
    print(f"{len(streets)} stretches of {len({s['name'] for s in streets})} streets,",
          f"{target.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main(sys.argv[1])
