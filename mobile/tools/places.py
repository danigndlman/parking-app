#!/usr/bin/env python3
"""Makes assets/data/places.json: towns, well known places and every street with its town, for the search.

The search works on the phone, without a server. Sources: `parking-atlas.json` for the streets, and
`towns.json.gz` and `pois.json.gz` on the `street-data-out` branch, all from OpenStreetMap (ODbL).

    python3 tools/places.py towns.json pois.json
"""
import collections
import json
import math
import pathlib
import re
import sys

data = pathlib.Path(__file__).parent.parent / "assets/data"
HEBREW = re.compile("[א-ת]")


def names(tags):
    hebrew = tags.get("name:he") or tags.get("name") or ""
    if not HEBREW.search(hebrew):
        hebrew = tags.get("name", "")
    return " ".join(hebrew.split()), " ".join((tags.get("name:en") or "").split())


def at(element):
    point = element.get("center", element)
    return point["lat"], point["lon"]


def metres(a, b):
    return math.hypot((a[0] - b[0]) * 111_200, (a[1] - b[1]) * 111_200 * math.cos(math.radians(a[0])))


def size(tags):
    """How far a town reaches: a street belongs to a large town that is a little further away."""
    people = int(re.sub(r"\D", "", tags.get("population", "")) or 0)
    return max(350, math.sqrt(people or {"city": 200_000, "town": 30_000, "village": 1_500}.get(tags["place"], 300)) * 9)


towns, quarters = [], []
for element in json.load(open(sys.argv[1]))["elements"]:
    tags = element["tags"]
    hebrew, english = names(tags)
    if not hebrew:
        continue
    row = (hebrew, english, at(element), size(tags))
    (quarters if tags["place"] in ("suburb", "neighbourhood") else towns).append(row)

cells = collections.defaultdict(list)
for index, (_, _, (y, x), _) in enumerate(towns):
    for j in range(-1, 2):
        for i in range(-1, 2):
            cells[round(y * 8) + j, round(x * 8) + i].append(index)


def town_of(point):
    near = cells.get((round(point[0] * 8), round(point[1] * 8)), [])
    return min(near, key=lambda index: metres(point, towns[index][2]) / towns[index][3], default=-1)


rows = [("t", h, e, p, -1) for h, e, p, _ in towns]
rows += [("p", h, e, p, town_of(p)) for h, e, p, _ in quarters]
seen = set()
for element in json.load(open(sys.argv[2]))["elements"]:
    hebrew, english = names(element["tags"])
    if len(hebrew) < 2:
        continue
    point = at(element)
    key = (hebrew, town_of(point))
    if key not in seen:
        seen.add(key)
        rows.append(("p", hebrew, english, point, key[1]))

atlas = json.load(open(data / "parking-atlas.json"))
streets = collections.defaultdict(list)
numbers = atlas["streets"]
for i in range(0, len(numbers), 3):
    point = numbers[i] / 1e5, numbers[i + 1] / 1e5
    streets[numbers[i + 2], town_of(point)].append(point)
for (name, town), points in streets.items():
    if not atlas["names"][name]:
        continue
    # The point nearest to the middle, so that it lies on the street.
    middle = [sum(values) / len(points) for values in zip(*points)]
    rows.append(("s", atlas["names"][name], atlas["english"][name], min(points, key=lambda p: metres(p, middle)), town))

out = {"kinds": "".join(r[0] for r in rows), "names": [r[1] for r in rows], "english": [r[2] for r in rows],
       "towns": [r[4] for r in rows], "at": [round(v * 1e5) for r in rows for v in r[3]]}
text = json.dumps(out, ensure_ascii=False, separators=(",", ":"))
(data / "places.json").write_text(text)
print(collections.Counter(out["kinds"]), len(text.encode()) // 1024, "KB")
