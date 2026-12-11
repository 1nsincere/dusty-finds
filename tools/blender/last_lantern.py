"""The Last Lantern (item id LastLantern): the story item of the new-player intro (docs/24).
An old kerosene storm lantern: a lathed brass fuel font, an iron wire cage around a glass globe, a vented hood, a carry bail
and a small flame. Restore recipe: Wipe -> Scrape -> Polish (Config/Items).

Run: "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/last_lantern.py
Out: assets/models/LastLantern.glb, assets/previews/LastLantern.png

Scale: 1 unit = 1 stud, Z up, origin at the bottom centre. About 1.3 studs wide and 2.4 tall (the Teacup is ~1.8 wide).
Objects (one per material, the Studio wrapper colours them by name):
  Font   brass fuel tank + burner collar   (polished)
  Hood   brass top with vents               (polished)
  Cage   dark iron guard wires + rings
  Bail   dark iron carry handle
  Glass  the globe                          (Glass material, polished)
  Flame  the wick flame                     (Neon; the intro lights it)
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
from common import *  # noqa: E402,F401,F403

reset_scene()

# --- fuel font: a squat round tank with a foot ring and a burner collar on top ---
font = lathe(
    "Font",
    [
        (0.0, 0.0), (0.52, 0.0), (0.56, 0.04), (0.56, 0.10), (0.50, 0.13),  # foot ring
        (0.58, 0.22), (0.62, 0.36), (0.58, 0.50), (0.44, 0.58),  # tank belly
        (0.30, 0.60), (0.30, 0.70), (0.36, 0.72), (0.36, 0.78), (0.0, 0.78),  # burner collar
    ],
    steps=28,
)

# fuel cap + wick knob on the side (small, sells "real lantern")
knob = sphere("knob", 0.07, location=(0.0, -0.40, 0.66), scale=(1, 0.6, 1), segments=10, rings=6)
stem = tube("stem", [(0, -0.30, 0.66), (0, -0.38, 0.66)], [1, 1], bevel=0.025, resolution=6)
cap = lathe("cap", [(0.0, 0.0), (0.09, 0.0), (0.09, 0.06), (0.0, 0.08)], steps=12)
cap.location = (0.36, 0.0, 0.50)
font = join([font, knob, stem, cap], "Font")
finish(font, "Font", "mustard", bevel=0.0, subsurf=0)

# --- glass globe: a bulged chimney from the collar up to the hood ---
glass = lathe(
    "Glass",
    [(0.0, 0.78), (0.30, 0.78), (0.42, 0.95), (0.46, 1.20), (0.42, 1.45), (0.28, 1.62), (0.26, 1.66), (0.0, 1.66)],
    steps=24,
)
finish(glass, "Glass", "warm", bevel=0.0, subsurf=1)

# --- flame: a teardrop on the wick ---
flame = sphere("Flame", 0.07, location=(0, 0, 0.98), scale=(1, 1, 2.0), segments=10, rings=8)
finish(flame, "Flame", "warm", subsurf=0)

# --- wire cage: 6 bowed guard wires + two rings ---
wires = []
for i in range(6):
    a = i * 2 * math.pi / 6 + math.pi / 6
    pts, radii = [], []
    for z, r in [(0.80, 0.36), (0.98, 0.50), (1.20, 0.54), (1.42, 0.50), (1.62, 0.34)]:
        pts.append((math.cos(a) * r, math.sin(a) * r, z))
        radii.append(1.0)
    wires.append(tube(f"w{i}", pts, radii, bevel=0.028, resolution=6))
wires.append(torus("r1", 0.38, 0.035, location=(0, 0, 0.80), major_seg=24, minor_seg=5))
wires.append(torus("r2", 0.545, 0.03, location=(0, 0, 1.20), major_seg=24, minor_seg=5))
cage = join(wires, "Cage")
finish(cage, "Cage", "black", subsurf=0)

# --- hood: a cone cap with a vent ring and a finial ---
hood = lathe(
    "Hood",
    [(0.0, 1.62), (0.40, 1.62), (0.42, 1.66), (0.30, 1.80), (0.16, 1.88), (0.16, 1.96), (0.20, 1.98), (0.12, 2.06), (0.0, 2.08)],
    steps=24,
)
vents = []
for i in range(8):
    a = i * 2 * math.pi / 8
    vents.append(sphere(f"v{i}", 0.04, location=(math.cos(a) * 0.30, math.sin(a) * 0.30, 1.78), scale=(1, 1, 0.6), segments=6, rings=4))
hood = join([hood] + vents, "Hood")
finish(hood, "Hood", "mustard", bevel=0.0, subsurf=0)

# --- bail: the carry handle arching over the hood, hinged on the top ring ---
bail_pts = []
for k in range(9):
    t = k / 8
    a = math.pi * t
    bail_pts.append((math.cos(a) * 0.46, 0.0, 1.66 + math.sin(a) * 0.62))
bail = tube("Bail", bail_pts, [1.0] * len(bail_pts), bevel=0.035, resolution=10)
grip = lathe("grip", [(0.0, -0.12), (0.06, -0.12), (0.07, 0.0), (0.06, 0.12), (0.0, 0.12)], steps=12)
grip.rotation_euler = (0, math.pi / 2, 0)
grip.location = (0, 0, 2.28)
bail = join([bail, grip], "Bail")
finish(bail, "Bail", "black", subsurf=0)

parts = [font, glass, flame, cage, hood, bail]
print("TRIANGLES", triangle_count(parts), {p.name: triangle_count([p]) for p in parts})
preview(os.path.join(OUT_PREVIEWS, "LastLantern.png"), parts, distance=4.6, height=1.9, look_z=1.15)
export_glb(os.path.join(OUT_MODELS, "LastLantern.glb"), parts)
print("DONE LastLantern")
