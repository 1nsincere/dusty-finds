"""The Sovereign's Crown Orrery (item id SovereignsCrownOrrery), Relic, visual tier 10/10 showpiece.
Stepped royal-blue lacquer pedestal with brass bands and scroll feet, a glowing sun core on a brass axis, three tilted
concentric armillary rings (Ring1 outer .. Ring3 inner) with spokes, five jewelled planets, and a crowned finial with faceted
gems. Width about 3.0 studs, height about 3.2. Part names are the Studio wrapper keys: Pedestal, Trim, Feet, Stem, SunCore,
Ring1, Ring2, Ring3, Spokes, Planets, Crown, Gems. Ring1 is the piece the Reassemble step removes. SunCore should be Neon in
Studio. Target: under 7,000 triangles.
Run: "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/orrery_crown.py
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
import mathutils  # noqa: E402
from common import *  # noqa: E402,F401,F403

PALETTE.update({"royal": "2E4A7D", "brass": "B08D57", "chrome": "C9CED6", "ice": "E8F4FF", "sun": "FFF1C2", "planet": "4FA3D1"})
reset_scene()

CZ = 1.95  # centre height of the armillary


def metal(obj, color, metallic=0.9, rough=0.28):
    metal_material(obj, color, metallic, rough)


def cone(name, r1, r2, depth, location, rotation=(0, 0, 0), verts=8):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=location, rotation=rotation)
    o = bpy.context.active_object
    o.name = name
    return o


def gem(name, radius, location, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=radius, location=location)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.name = name
    return o


def ring_point(radius, tilt, theta):
    """A point on a ring of `radius` tilted by Euler `tilt`, around the centre (0, 0, CZ)."""
    m = mathutils.Euler(tilt, "XYZ").to_matrix()
    v = m @ mathutils.Vector((radius * math.cos(theta), radius * math.sin(theta), 0.0))
    return (v.x, v.y, v.z + CZ)


# ---- pedestal: three stepped tiers, tapering waist, rolled collar ----
pedestal = lathe(
    "Pedestal",
    [(0.0, 0.0), (1.18, 0.0), (1.24, 0.05), (1.24, 0.13), (1.10, 0.19), (0.86, 0.25), (0.74, 0.31), (0.60, 0.50), (0.52, 0.72), (0.58, 0.80), (0.60, 0.88), (0.40, 0.94), (0.0, 0.94)],
    steps=48,
)
finish(pedestal, "Pedestal", "royal", subsurf=0)
metal(pedestal, "royal", 0.3, 0.25)

bands = [
    torus("b1", 1.245, 0.035, location=(0, 0, 0.09), major_seg=36, minor_seg=5),
    torus("b2", 0.865, 0.03, location=(0, 0, 0.25), major_seg=32, minor_seg=5),
    torus("b3", 0.585, 0.035, location=(0, 0, 0.84), major_seg=28, minor_seg=5),
]
trim = join(bands, "Trim")
finish(trim, "Trim", "brass", subsurf=0)
metal(trim, "brass")

feet = [sphere(f"ft{i}", 0.13, location=(1.12 * math.cos(a), 1.12 * math.sin(a), 0.05), scale=(1, 1, 0.8), segments=10, rings=6) for i, a in enumerate([math.radians(45 + 90 * k) for k in range(4)])]
feet = join(feet, "Feet")
finish(feet, "Feet", "brass", subsurf=0)
metal(feet, "brass")

# ---- brass axis through the middle + glowing sun core ----
stem = tube("Stem", [(0, 0, 0.90), (0, 0, CZ), (0, 0, 2.85)], [1, 1, 1], bevel=0.045, resolution=8)
finish(stem, "Stem", "brass", subsurf=0)
metal(stem, "brass")
sun = sphere("SunCore", 0.30, location=(0, 0, CZ), segments=20, rings=12)
finish(sun, "SunCore", "sun", subsurf=0)

# ---- three tilted concentric rings (outer to inner), each with two spokes to the axis ----
tilts = [(math.radians(25), 0.0, 0.0), (math.radians(-35), 0.0, math.radians(55)), (math.radians(70), 0.0, math.radians(-20))]
radii = [1.42, 1.10, 0.80]
rings = []
spoke_objs = []
for i, (r, t) in enumerate(zip(radii, tilts)):
    ring = torus(f"Ring{i + 1}", r, 0.05 - 0.006 * i, location=(0, 0, CZ), rotation=t, major_seg=40, minor_seg=6)
    finish(ring, f"Ring{i + 1}", "brass", subsurf=0)
    metal(ring, "brass")
    rings.append(ring)
    for theta in (0.0, math.pi):
        p = ring_point(r, t, theta)
        spoke_objs.append(tube(f"sp{i}{int(theta)}", [(0, 0, CZ), p], [1, 1], bevel=0.018, resolution=6))
spokes = join(spoke_objs, "Spokes")
finish(spokes, "Spokes", "chrome", subsurf=0)
metal(spokes, "chrome", 1.0, 0.18)

# ---- five jewelled planets sitting on the rings ----
plan = [(0, 1.0, 0.13, 0.4), (0, 1.0, 0.09, 3.6), (1, 1.0, 0.11, 2.2), (2, 1.0, 0.08, 4.9), (1, 1.0, 0.07, 5.4)]
planets = []
for k, (ri, _, pr, theta) in enumerate(plan):
    planets.append(sphere(f"pl{k}", pr, location=ring_point(radii[ri], tilts[ri], theta), segments=14, rings=8))
planets = join(planets, "Planets")
finish(planets, "Planets", "planet", subsurf=0)
metal(planets, "planet", 0.3, 0.2)

# ---- crown finial: band, eight spikes, tip gems, crest gem ----
crown_band = torus("cb", 0.34, 0.045, location=(0, 0, 2.82), major_seg=32, minor_seg=6)
spikes = []
gems = []
for k in range(8):
    a = math.radians(45 * k)
    spikes.append(cone(f"sk{k}", 0.065, 0.0, 0.34, (0.34 * math.cos(a), 0.34 * math.sin(a), 3.0), verts=6))
    gems.append(gem(f"g{k}", 0.05, (0.34 * math.cos(a), 0.34 * math.sin(a), 3.2)))
crown = join([crown_band] + spikes, "Crown")
finish(crown, "Crown", "brass", subsurf=0)
metal(crown, "brass")
gems.append(gem("gc", 0.11, (0, 0, 3.12), scale=(1, 1, 1.5)))
for k, ang in enumerate((0, 90, 180, 270)):  # royal-blue and ice jewels set in the pedestal collar
    a = math.radians(ang)
    gems.append(gem(f"gp{k}", 0.07, (0.62 * math.cos(a), 0.62 * math.sin(a), 0.60), scale=(1, 1, 1.3)))
gem_obj = join(gems, "Gems")
finish(gem_obj, "Gems", "ice", subsurf=0, smooth=False)
metal(gem_obj, "ice", 0.1, 0.06)

parts = [pedestal, trim, feet, stem, sun] + rings + [spokes, planets, crown, gem_obj]
print("TRIANGLES", triangle_count(parts))
for o in parts:
    print(" ", o.name, len(o.data.polygons))
os.makedirs(OUT_PREVIEWS, exist_ok=True)
os.makedirs(OUT_MODELS, exist_ok=True)
preview_cycles(os.path.join(OUT_PREVIEWS, "SovereignsCrownOrrery.png"), distance=8.0, height=3.4, look_z=1.7, samples=40)
export_glb(os.path.join(OUT_MODELS, "SovereignsCrownOrrery.glb"), parts)
print("DONE SovereignsCrownOrrery")
