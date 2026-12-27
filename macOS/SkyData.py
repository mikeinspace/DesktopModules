#!/usr/bin/env python3
"""Writes Resources/Sky.json and its web copy: bright stars, star patterns and a place for each time zone.

Usage: python3 macOS/SkyData.py stars.6.json /usr/share/zoneinfo
The star file comes from the d3-celestial package (BSD license). Only positions and brightness are used, and the
patterns below are drawn for this app. The time zone places are from the public domain tz database."""
import json
import math
import re
import sys
from pathlib import Path

# Each corner is a right ascension in hours and a declination in degrees, near enough to find its star.
FIGURES = {
    "Orion": ("5.92 7.4,5.24 -8.2,5.42 6.3,5.80 -9.7,5.68 -1.9,5.60 -1.2,5.53 -0.3", "04 43 31 16 62 20 45 56"),
    "Big Dipper": ("11.06 61.8,11.03 56.4,11.90 53.7,12.26 57.0,12.90 56.0,13.40 54.9,13.79 49.3", "01 12 23 30 34 45 56"),
    "Little Dipper": ("2.53 89.3,17.54 86.6,16.77 82.0,15.73 77.8,14.85 74.2,15.35 71.8,16.29 75.8", "01 12 23 34 45 56 63"),
    "Cassiopeia": ("0.15 59.1,0.68 56.5,0.95 60.7,1.43 60.2,1.91 63.7", "01 12 23 34"),
    "Gemini": ("7.58 31.9,7.76 28.0,6.63 16.4,6.73 25.1,6.38 22.5,7.34 22.0", "01 03 34 15 52"),
    "Taurus": ("4.60 16.5,5.44 28.6,5.63 21.1,4.48 19.2,4.33 15.6", "13 34 40 02"),
    "Canis Major": ("6.75 -16.7,6.38 -18.0,7.14 -26.4,6.98 -29.0,7.40 -29.3", "10 02 23 24"),
    "Leo": ("10.14 12.0,10.33 19.8,11.82 14.6,11.24 20.5,11.24 15.4,9.76 23.8,10.28 23.4", "01 16 65 13 32 24 40"),
    "Cygnus": ("20.69 45.3,20.37 40.3,19.51 28.0,20.77 34.0,19.75 45.1", "01 12 31 14"),
    "Lyra": ("18.62 38.8,18.75 37.6,18.83 33.4,18.98 32.7,18.91 36.9", "01 12 23 34 41"),
    "Aquila": ("19.85 8.9,19.77 10.6,19.92 6.4,19.42 3.1,19.09 13.9,20.19 -0.8,19.10 -4.9", "10 02 03 04 35 36"),
    "Auriga": ("5.28 46.0,5.99 44.9,5.99 37.2,5.44 28.6,4.95 33.2", "01 12 23 34 40"),
    "Perseus": ("3.41 49.9,3.14 41.0,3.08 53.5,3.96 40.0,3.90 31.9,3.72 47.8", "20 01 05 53 34"),
    "Andromeda": ("0.14 29.1,0.66 30.9,1.16 35.6,2.06 42.3", "01 12 23"),
    "Pegasus": ("23.08 15.2,23.06 28.1,0.22 15.2,0.14 29.1,21.74 9.9", "01 13 32 20 04"),
    "Aries": ("2.12 23.5,1.91 20.8,1.89 19.3,2.83 27.3", "01 12 03"),
    "Bootes": ("14.26 19.2,14.75 27.1,15.26 33.3,15.03 40.4,14.53 38.3,14.53 30.4,13.91 18.4", "01 12 23 34 45 50 06"),
    "Northern Crown": ("15.55 31.4,15.46 29.1,15.58 26.7,15.71 26.3,15.83 26.1,15.96 26.9", "01 12 23 34 45"),
    "Hercules": ("16.50 21.5,16.69 31.6,16.71 38.9,17.25 36.8,17.00 30.9,17.25 24.8", "01 12 23 34 41 45"),
    "Virgo": ("13.42 -11.2,13.17 -5.5,12.69 -1.4,12.93 3.4,13.04 11.0,13.58 -0.6", "01 12 23 34 50 53"),
    "Corvus": ("12.26 -17.5,12.50 -16.5,12.57 -23.4,12.17 -22.6", "01 12 23 30"),
    "Libra": ("14.85 -16.0,15.28 -9.4,15.07 -25.3,15.59 -14.8", "01 02 13 30"),
    "Scorpius": ("16.49 -26.4,16.01 -22.6,15.98 -26.1,16.09 -19.8,16.60 -28.2,16.84 -34.3,16.86 -38.0,17.20 -43.2,17.62 -43.0,17.71 -39.0,17.56 -37.1", "31 12 10 04 45 56 67 78 89 9a"),
    "Teapot": ("18.10 -30.4,18.35 -29.8,18.40 -34.4,19.04 -29.9,18.76 -27.0,18.47 -25.4,18.92 -26.3,19.12 -27.7", "01 02 12 23 34 41 15 54 46 67 73"),
    "Capricornus": ("20.30 -12.5,20.35 -14.8,20.77 -25.3,20.86 -26.9,21.44 -22.4,21.78 -16.1,21.67 -16.7", "01 12 23 34 45 56 60"),
    "Southern Cross": ("12.44 -63.1,12.52 -57.1,12.80 -59.7,12.25 -58.7", "01 23"),
    "Centaurus": ("14.66 -60.8,14.06 -60.4,13.66 -53.5,12.69 -49.0,13.93 -47.3,14.11 -36.4,13.34 -36.7", "02 12 23 24 45 56"),
    "Carina": ("6.40 -52.7,9.22 -69.7,10.23 -70.0,10.72 -64.4,9.79 -65.1,9.28 -59.3,8.38 -59.5", "61 12 23 34 45 56 60"),
    "Grus": ("22.14 -47.0,22.71 -46.9,21.90 -37.4,22.49 -43.5,22.81 -51.3", "23 31 30 14"),
    "Triangulum Australe": ("16.81 -69.0,15.92 -63.4,15.32 -68.7", "01 12 20"),
}
# Bright stars outside those patterns are kept down to this magnitude.
FAINTEST = 3.6


def main():
    here = Path(__file__).resolve().parent
    catalog = []
    for item in json.loads(Path(sys.argv[1]).read_text())["features"]:
        ra, dec = item["geometry"]["coordinates"]
        catalog.append((ra % 360, dec, float(item["properties"]["mag"])))

    def apart(star, ra, dec):
        across = (star[0] - ra + 180) % 360 - 180
        return math.hypot(across * math.cos(math.radians(dec)), star[1] - dec)

    chosen = [star for star in catalog if star[2] <= FAINTEST]
    figures = []
    for name, (corners, lines) in FIGURES.items():
        places = []
        for corner in corners.split(","):
            hours, dec = map(float, corner.split())
            star = min((s for s in catalog if s[2] < 5), key=lambda s: apart(s, hours * 15, dec) + s[2] * 0.05)
            assert apart(star, hours * 15, dec) < 0.6, (name, corner, star)
            if star not in chosen:
                chosen.append(star)
            places.append(star)
        figures.append((name, places, [[int(end, 16) for end in line] for line in lines.split()]))
    chosen.sort(key=lambda star: star[2])
    stars = [[round(ra, 2), round(dec, 2), round(mag, 1)] for ra, dec, mag in chosen]
    patterns = [{"name": name, "lines": [[chosen.index(places[a]), chosen.index(places[b])] for a, b in lines]} for name, places, lines in figures]

    zones = {}
    for line in (Path(sys.argv[2]) / "zone.tab").read_text().splitlines():
        if line.startswith("#"):
            continue
        _, spot, name = line.split("\t")[:3]
        parts = re.match(r"([+-])(\d\d)(\d\d)(?:\d\d)?([+-])(\d{3})(\d\d)", spot).groups()
        zones[name] = [round((int(d) + int(m) / 60) * (-1 if sign == "-" else 1), 1) for sign, d, m in (parts[:3], parts[3:])]
    # Older names that some systems still report.
    links = [line.split()[1:3] for line in (Path(sys.argv[2]) / "tzdata.zi").read_text().splitlines() if line.startswith("L ")]
    for target, name in links:
        if name not in zones and "/" in name and not name.startswith(("Etc/", "US/")) and target in zones:
            zones[name] = zones[target]
    text = json.dumps({"stars": stars, "patterns": patterns, "zones": dict(sorted(zones.items()))}, separators=(",", ":"), ensure_ascii=False)
    (here / "Resources" / "Sky.json").write_text(text + "\n")
    (here.parent / "web" / "js" / "skydata.js").write_text("// A copy of macOS/Resources/Sky.json. Run macOS/SkyData.py to change both.\nexport default " + text + ";\n")
    print(len(stars), "stars,", len(patterns), "patterns,", len(zones), "zones,", len(text), "bytes")


main()
