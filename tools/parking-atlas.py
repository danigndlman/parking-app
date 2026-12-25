#!/usr/bin/env python3
"""Makes ParkAndRide/Resources/Streets/parking-atlas.json: every known car park and street in Israel.

Sources, all open for reuse:
- OpenStreetMap: `carparks.json.gz` and `places.json.gz` on the `street-data-out` branch,
  made by the workflow on the `street-data` branch. ODbL, so keep the credit in Settings.
- Survey of Israel, "מגרשי חניה", and Ministry of Transport, "חניוני חנה וסע", on data.gov.il.

    pip install pyproj
    python3 tools/parking-atlas.py carparks.json places.json

None of these say how full a car park is, and the app must not pretend that they do.
"""
import collections
import json
import math
import pathlib
import re
import sys
import urllib.request

from pyproj import Transformer

SURVEY = "34729a10-299b-448d-a223-5d7533e8f147"
PARK_AND_RIDE = "e1666064-8b58-41ec-b770-c909a5075134"
NOT_PUBLIC = {"private", "customers", "no", "permit", "military", "official", "restricted", "disabled"}
BESIDE_ROAD = {"street_side", "lane", "on_kerb", "half_on_kerb", "layby"}
SURVEY_NOT_PUBLIC = re.compile("פרטי|לעובדי|לדיירים|עובדים|משטרה|צה\"ל")
SURVEY_NO_NAME = re.compile(r"^(מגרש|מיגרש)?\s*(חניה|חנייה|חניון)?(\s*-\s*(מקורה|תת קרקעי))?$")
UNKNOWN, FREE, PAID = 0, 1, 2
PLAIN, UNDERGROUND, MULTI_STOREY, PARK_RIDE = 0, 1, 2, 3
SAME_PLACE = 45  # metres
SAME_STREET = 150


def fetch(resource):
    rows, total = [], 1
    while len(rows) < total:
        url = f"https://data.gov.il/api/3/action/datastore_search?resource_id={resource}&limit=5000&offset={len(rows)}"
        answer = json.load(urllib.request.urlopen(url, timeout=90))["result"]
        rows, total = rows + answer["records"], answer["total"]
        if not answer["records"]:
            break
    return rows


def metres(a, b):
    return math.hypot((a[0] - b[0]) * 111_200, (a[1] - b[1]) * 111_200 * math.cos(math.radians(a[0])))


class Grid:
    """Finds near points quickly."""
    SIZE = 0.004

    def __init__(self):
        self.cells = collections.defaultdict(list)

    def add(self, point, value):
        self.cells[round(point[0] / self.SIZE), round(point[1] / self.SIZE)].append((point, value))

    def near(self, point, within):
        y, x = round(point[0] / self.SIZE), round(point[1] / self.SIZE)
        found = [(metres(point, p), v) for j in (y - 1, y, y + 1) for i in (x - 1, x, x + 1)
                 for p, v in self.cells.get((j, i), ())]
        return sorted((f for f in found if f[0] <= within), key=lambda f: f[0])


def place(element):
    at = element.get("center", element)
    return at["lat"], at["lon"]


def hebrew(tags):
    return (tags.get("name:he") or tags.get("name") or "").strip()


def count(text):
    return int(text) if str(text or "").isdigit() and 0 < int(text) < 20_000 else 0


def disabled(tags):
    """Spaces for disabled drivers: how many, -1 when only known to exist, 0 when no source says."""
    text = tags.get("capacity:disabled")
    return -1 if text == "yes" else count(text)


def main(car_parks, places):
    to_degrees = Transformer.from_crs(2039, 4326)
    lots = []  # place, name, spaces, fee, type, spaces for disabled drivers
    for element in json.load(open(car_parks))["elements"]:
        tags = element["tags"]
        if tags.get("access") in NOT_PUBLIC or tags.get("parking") in BESIDE_ROAD:
            continue
        fee = {"no": FREE, None: UNKNOWN}.get(tags.get("fee"), PAID)
        kind = PARK_RIDE if tags.get("park_ride") not in (None, "no") else \
            {"underground": UNDERGROUND, "multi-storey": MULTI_STOREY}.get(tags.get("parking"), PLAIN)
        lots.append((place(element), hebrew(tags), count(tags.get("capacity")), fee, kind, disabled(tags)))
    for row in fetch(PARK_AND_RIDE):
        fee = {"לא": FREE, "כן": PAID}.get(row["PAY"], UNKNOWN)
        name = f"חנה וסע {row['NAME'].strip()}"
        lots.insert(0, (to_degrees.transform(row["X"], row["Y"]), name, count(int(row["PARK_N"] or 0)), fee, PARK_RIDE, 0))
    for row in fetch(SURVEY):
        name = (row["NAME"] or "").strip()
        if SURVEY_NOT_PUBLIC.search(name):
            continue
        free = "ללא תשלום" in name
        kind = UNDERGROUND if "תת קרקעי" in name else PLAIN
        name = "" if free or SURVEY_NO_NAME.match(name) else re.sub(r"^מגרש חניה\s*-\s*", "חניון ", name)
        lots.append((to_degrees.transform(float(row["X"]), float(row["Y"])), name, 0, FREE if free else UNKNOWN, kind, 0))

    names, english = {}, []

    def number(name, translated=""):
        if name not in names:
            names[name] = len(english)
            english.append("")
        english[names[name]] = english[names[name]] or translated
        return names[name]

    number("")
    roads, kept_roads = Grid(), Grid()
    streets = []
    for element in json.load(open(places))["elements"]:
        tags, name = element["tags"], hebrew(element["tags"])
        if "highway" not in tags or not name or name.isdigit():
            continue
        at, key = place(element), number(name, tags.get("name:en", ""))
        roads.add(at, key)
        if any(other == key for _, other in kept_roads.near(at, SAME_STREET)):
            continue
        kept_roads.add(at, key)
        if tags["highway"] != "trunk":
            streets.append((key, at))

    known, table = Grid(), []
    for at, name, spaces, fee, kind, for_disabled in lots:
        if known.near(at, SAME_PLACE):
            continue
        known.add(at, True)
        street = next((key for _, key in roads.near(at, 250)), 0)
        table.append((at, number(name) if name else 0, street, spaces, fee, kind, for_disabled))

    def steps(at):
        return [round(at[0] * 1e5), round(at[1] * 1e5)]

    answer = {
        "names": list(names), "english": english,
        "lots": [v for at, *rest in sorted(table) for v in steps(at) + rest],
        "streets": [v for key, at in sorted(streets, key=lambda s: s[1]) for v in steps(at) + [key]],
    }
    target = pathlib.Path(__file__).parent.parent / "ParkAndRide/Resources/Streets/parking-atlas.json"
    target.write_text(json.dumps(answer, ensure_ascii=False, separators=(",", ":")))
    print(f"{len(table)} car parks ({sum(1 for t in table if t[1])} with a name, {sum(1 for t in table if t[3])} with",
          f"a number of spaces, {sum(1 for t in table if t[4])} with a fee, {sum(1 for t in table if t[6])} for disabled drivers),{len(streets)} street points,",
          f"{target.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main(*sys.argv[1:])
