"""The Diamond-Needle Gramophone (item id DiamondNeedleGramophone), Legendary, visual tier 8/10.
Royal-blue lacquered cabinet, antique-brass flared horn with filigree rims, chrome tonearm tipped with a faceted diamond,
brass crank, scalloped feet, crest gem. Width about 2.4 studs. Horn mouth faces +X (appears on the RIGHT with ROTATE_Y_DEGREES = 0).
Part names are the Studio wrapper keys (tools/studio/WrapImportedItem.luau): Cabinet, Plinth, Horn, HornRim, Turntable, Tonearm,
Needle (the Replace part), Crank, Trim, Feet, Gem. Target: under 5,000 triangles.
Run: "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/gramophone_diamond.py
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
from common import *  # noqa: E402,F401,F403

PALETTE.update({"royal": "2E4A7D", "brass": "B08D57", "chrome": "C9CED6", "ice": "E8F4FF", "platter": "2A2D34"})
reset_scene()


def metal(obj, color, metallic=0.9, rough=0.3):
    metal_material(obj, color, metallic, rough)


def cone(name, r1, r2, depth, location, rotation=(0, 0, 0), verts=12):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=location, rotation=rotation)
    o = bpy.context.active_object
    o.name = name
    return o


def gem(name, radius, location, scale=(1, 1, 1)):
    """A faceted gem: low-poly icosphere left flat shaded so it sparkles."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=radius, location=location)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.name = name
    return o


# ---- plinth (stepped base) + cabinet (tapered body with a lid shelf) ----
plinth = box("Plinth", (2.00, 1.55, 0.16), location=(0, 0, 0.08))
finish(plinth, "Plinth", "brass", bevel=0.03, subsurf=0)
metal(plinth, "brass")

cabinet = box("Cabinet", (1.74, 1.30, 0.86), location=(0, 0, 0.16 + 0.43))
finish(cabinet, "Cabinet", "royal", bevel=0.06, subsurf=1)
metal(cabinet, "royal", 0.25, 0.28)

lid = box("Lid", (1.82, 1.38, 0.08), location=(0, 0, 1.02 + 0.04))
finish(lid, "Trim", "brass", bevel=0.025, subsurf=0)
metal(lid, "brass")

# brass corner trim strips + a front panel frame (filigree feel)
strips = []
for sx in (-0.86, 0.86):
    for sy in (-0.64, 0.64):
        strips.append(box(f"cs{sx}{sy}", (0.06, 0.06, 0.88), location=(sx, sy, 0.16 + 0.44)))
for z in (0.30, 0.95):
    strips.append(box(f"band{z}", (1.80, 1.36, 0.035), location=(0, 0, z)))
front_frame = [
    box("ff1", (1.12, 0.03, 0.03), location=(0, -0.665, 0.34)),
    box("ff2", (1.12, 0.03, 0.03), location=(0, -0.665, 0.88)),
    box("ff3", (0.03, 0.03, 0.57), location=(-0.56, -0.665, 0.61)),
    box("ff4", (0.03, 0.03, 0.57), location=(0.56, -0.665, 0.61)),
]
trim = join(strips + [lid] + front_frame, "Trim")
finish(trim, "Trim", "brass", subsurf=0)
metal(trim, "brass")

# scalloped feet (4 spheres) under the plinth corners
feet = [sphere(f"f{i}", 0.11, location=(x, y, 0.0), scale=(1, 1, 0.8), segments=10, rings=6) for i, (x, y) in enumerate([(-0.85, -0.65), (0.85, -0.65), (-0.85, 0.65), (0.85, 0.65)])]
feet = join(feet, "Feet")
finish(feet, "Feet", "brass", subsurf=0)
metal(feet, "brass")

# crest gem on the front panel + two flanking pearls
crest = gem("Gem", 0.10, (0, -0.68, 0.61), scale=(1, 0.6, 1.3))
pearls = [sphere(f"p{i}", 0.05, location=(x, -0.68, 0.61), segments=10, rings=6) for i, x in enumerate((-0.28, 0.28))]
gem_obj = join([crest] + pearls, "Gem")
finish(gem_obj, "Gem", "ice", subsurf=0, smooth=False)
metal(gem_obj, "ice", 0.1, 0.08)

# ---- turntable platter on the lid ----
lid_top = 1.10
platter = lathe("Turntable", [(0.0, 0.0), (0.60, 0.0), (0.62, 0.02), (0.62, 0.05), (0.0, 0.05)], steps=40)
platter.location = (-0.20, 0.0, lid_top)
finish(platter, "Turntable", "platter", subsurf=0)
spindle = cone("Spindle", 0.025, 0.012, 0.14, (-0.20, 0.0, lid_top + 0.12), verts=8)
finish(spindle, "Spindle", "chrome", subsurf=0)
metal(spindle, "chrome", 1.0, 0.15)

# ---- tonearm: chrome tube on a pivot post, ending in the diamond needle ----
post = cone("Post", 0.07, 0.05, 0.34, (0.55, 0.30, lid_top + 0.17), verts=14)
finish(post, "Tonearm", "chrome", subsurf=0)
metal(post, "chrome", 1.0, 0.15)
arm = tube("Tonearm", [(0.55, 0.30, lid_top + 0.36), (0.30, 0.22, lid_top + 0.40), (0.02, 0.05, lid_top + 0.24), (-0.18, -0.02, lid_top + 0.10)], [1.0, 1.0, 0.9, 0.8], bevel=0.022, resolution=10)
finish(arm, "Tonearm", "chrome", subsurf=0)
metal(arm, "chrome", 1.0, 0.15)
tonearm = join([post, arm], "Tonearm")
needle = gem("Needle", 0.055, (-0.20, -0.03, lid_top + 0.07), scale=(0.8, 0.8, 1.4))
finish(needle, "Needle", "ice", subsurf=0, smooth=False)
metal(needle, "ice", 0.1, 0.06)

# ---- horn: flared brass bell rising from the cabinet's back-right, mouth toward +X ----
horn_profile = [(0.0, 0.0), (0.06, 0.0), (0.08, 0.20), (0.13, 0.45), (0.22, 0.70), (0.36, 0.90), (0.54, 1.04), (0.74, 1.12), (0.72, 1.14), (0.52, 1.07), (0.34, 0.93), (0.20, 0.73), (0.11, 0.48), (0.06, 0.22), (0.0, 0.02)]
horn = lathe("Horn", horn_profile, steps=32)
horn.rotation_euler = (0, math.radians(68), 0)  # axis tips toward +X
horn.location = (0.08, 0.0, 1.10 + 0.35)
bpy.ops.object.select_all(action="DESELECT")
bpy.context.view_layer.objects.active = horn
horn.select_set(True)
bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
finish(horn, "Horn", "brass", subsurf=0)
metal(horn, "brass", 0.95, 0.25)
# a royal-blue inner lining ring + filigree rim tori at the mouth
mouth_c = (horn.location[0] + 1.14 * math.sin(math.radians(68)), 0.0, horn.location[2] + 1.14 * math.cos(math.radians(68)))
rim1 = torus("HornRim", 0.74, 0.03, location=mouth_c, rotation=(0, math.radians(68), 0), major_seg=32, minor_seg=6)
rim2 = torus("HornRim2", 0.64, 0.018, location=(mouth_c[0] - 0.05 * math.sin(math.radians(68)), 0, mouth_c[2] - 0.05 * math.cos(math.radians(68))), rotation=(0, math.radians(68), 0), major_seg=28, minor_seg=5)
horn_rim = join([rim1, rim2], "HornRim")
finish(horn_rim, "HornRim", "royal", subsurf=0)
metal(horn_rim, "royal", 0.4, 0.3)

# ---- crank on the left side ----
crank = tube("Crank", [(-0.87, 0.0, 0.55), (-1.12, 0.0, 0.55), (-1.12, 0.0, 0.30)], [1, 1, 1], bevel=0.035, resolution=8)
knob = sphere("CrankKnob", 0.07, location=(-1.12, 0.0, 0.26), segments=10, rings=6)
crank = join([crank, knob], "Crank")
finish(crank, "Crank", "brass", subsurf=0)
metal(crank, "brass")

parts = [plinth, cabinet, trim, feet, gem_obj, platter, spindle, tonearm, needle, horn, horn_rim, crank]
print("TRIANGLES", triangle_count(parts))
for o in parts:
    print(" ", o.name, len(o.data.polygons))
os.makedirs(OUT_PREVIEWS, exist_ok=True)
os.makedirs(OUT_MODELS, exist_ok=True)
preview_cycles(os.path.join(OUT_PREVIEWS, "DiamondNeedleGramophone.png"), distance=6.0, height=2.6, look_z=1.0, samples=40)
export_glb(os.path.join(OUT_MODELS, "DiamondNeedleGramophone.glb"), parts)
print("DONE DiamondNeedleGramophone")
