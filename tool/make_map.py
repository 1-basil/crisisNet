"""Packs Natural Earth data (public domain) into assets/map.json.

Usage: python tool/make_map.py <folder with the .geojson files>
Files: https://github.com/nvkelso/natural-earth-vector/tree/master/geojson

Borders are left out on purpose. Several are disputed, and which country a
place is in does not change how far away a hazard is.
"""
import json
import sys

SCALE = 500  # Steps per degree, about 200 m.


def features(name):
    with open(f"{sys.argv[1]}/{name}.geojson", encoding="utf-8") as f:
        return json.load(f)["features"]


def pack(line):
    """Turns points into differences, which are short to write down."""
    out, px, py = [], 0, 0
    for lon, lat, *_ in line:
        x = round(lon * SCALE)
        y = round(max(-85.0, min(85.0, lat)) * SCALE)
        if out and x == px and y == py:
            continue
        out += [x - px, y - py]
        px, py = x, y
    return out


def shapes(name):
    result = []
    for feature in features(name):
        kind = feature["geometry"]["type"]
        parts = feature["geometry"]["coordinates"]
        if kind == "MultiPolygon":
            result += [[pack(ring) for ring in polygon] for polygon in parts]
        elif kind == "LineString":
            result.append([pack(parts)])
        elif kind == "MultiLineString":
            result += [[pack(line)] for line in parts]
        else:
            result.append([pack(ring) for ring in parts])
    return result


places = sorted(
    (p["properties"] for p in features("ne_10m_populated_places_simple")),
    key=lambda p: (p["min_zoom"], -p["pop_max"]),
)
data = {
    "scale": SCALE,
    "land": shapes("ne_50m_land"),
    "lakes": shapes("ne_50m_lakes"),
    "rivers": shapes("ne_50m_rivers_lake_centerlines"),
    # Most important first: name, longitude, latitude, zoom to show it from.
    "places": [
        [
            p["name"],
            round(p["longitude"] * SCALE),
            round(p["latitude"] * SCALE),
            p["min_zoom"],
        ]
        for p in places
    ],
}
with open("assets/map.json", "w", encoding="utf-8", newline="\n") as f:
    json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
