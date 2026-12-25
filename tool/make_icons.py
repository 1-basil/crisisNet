"""Draws the CrisisNet mark for every platform: you in the middle, a hazard on
the ring at its bearing. Run from the repository root (needs Pillow)."""
import json
import math
import os
from PIL import Image, ImageDraw

INK, PAPER, HAZARD = "#1A1C1B", "#ECEEEA", "#F2776D"
# In units of the icon size, measured from the centre.
RING, STROKE, YOU, DOT, GAP = 0.27, 0.05, 0.065, 0.095, 0.145
BEARING = math.radians(45)
RES = "android/app/src/main/res"


def mark(size, background=INK, rounded=0.0, scale=1.0):
    s = size * 8 if size < 256 else size * 4
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if rounded:
        d.rounded_rectangle([0, 0, s - 1, s - 1], s * rounded, fill=background)
    else:
        d.rectangle([0, 0, s, s], fill=background)
    c, u = s / 2, s * scale

    def disc(x, y, r, fill):
        d.ellipse([x - r, y - r, x + r, y + r], fill=fill)

    disc(c, c, (RING + STROKE / 2) * u, PAPER)
    disc(c, c, (RING - STROKE / 2) * u, background)
    disc(c, c, YOU * u, PAPER)
    x, y = c + math.sin(BEARING) * RING * u, c - math.cos(BEARING) * RING * u
    disc(x, y, GAP * u, background)
    disc(x, y, DOT * u, HAZARD)
    return img.resize((size, size), Image.LANCZOS)


def vector(path, viewport, unit, ring, hazard, dp):
    """The same mark as an Android vector, with a real gap around the dot."""
    c, r = viewport / 2, RING * unit
    # Angle covered on the ring by the gap around the hazard.
    half = 2 * math.asin(GAP / (2 * RING))
    def at(a):
        return f"{c + math.sin(a) * r:.3f},{c - math.cos(a) * r:.3f}"
    def disc(x, y, q):
        return f"M{x - q:.3f},{y:.3f}a{q:.3f},{q:.3f} 0,1 1,{2 * q:.3f} 0a{q:.3f},{q:.3f} 0,1 1,{-2 * q:.3f} 0z"
    hx, hy = c + math.sin(BEARING) * r, c - math.cos(BEARING) * r
    with open(path, "w", newline="\n") as f:
        f.write(f'''<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="{dp}dp" android:height="{dp}dp"
    android:viewportWidth="{viewport}" android:viewportHeight="{viewport}">
    <path android:strokeColor="{ring}" android:strokeWidth="{STROKE * unit:.3f}"
        android:pathData="M{at(BEARING + half)}A{r:.3f},{r:.3f} 0,1 1,{at(BEARING - half)}" />
    <path android:fillColor="{ring}" android:pathData="{disc(c, c, YOU * unit)}" />
    <path android:fillColor="{hazard}" android:pathData="{disc(hx, hy, DOT * unit)}" />
</vector>
''')


vector(f"{RES}/drawable/ic_launcher_foreground.xml", 108, 84, PAPER, HAZARD, 108)
vector(f"{RES}/drawable/ic_launcher_monochrome.xml", 108, 84, "#FFFFFF", "#FFFFFF", 108)
vector(f"{RES}/drawable/ic_stat_alert.xml", 24, 31, "#FFFFFF", "#FFFFFF", 24)

for name, px in dict(mdpi=48, hdpi=72, xhdpi=96, xxhdpi=144, xxxhdpi=192).items():
    mark(px, rounded=0.22).save(f"{RES}/mipmap-{name}/ic_launcher.png")

for folder in ("ios", "macos"):
    base = f"{folder}/Runner/Assets.xcassets/AppIcon.appiconset"
    for entry in json.load(open(f"{base}/Contents.json"))["images"]:
        if "filename" not in entry:
            continue
        px = round(float(entry["size"].split("x")[0]) * int(entry["scale"][0]))
        if folder == "ios":  # iOS rejects transparency and rounds it itself.
            mark(px).convert("RGB").save(f"{base}/{entry['filename']}")
        else:
            mark(px, rounded=0.22).save(f"{base}/{entry['filename']}")

mark(32, rounded=0.22).save("web/favicon.png")
for px in (192, 512):
    mark(px, rounded=0.22).save(f"web/icons/Icon-{px}.png")
    mark(px, scale=0.9).save(f"web/icons/Icon-maskable-{px}.png")
mark(256, rounded=0.22).save(
    "windows/runner/resources/app_icon.ico",
    sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)],
)
os.makedirs("docs", exist_ok=True)
mark(256, rounded=0.22).save("docs/icon.png")
