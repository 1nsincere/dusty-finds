"""The 8 items that had no model or only greybox blocks (2026-12-05), in one batch:
  Common:  RubberDuck (Wipe, Polish), SpinningTop (Wipe, Polish, Test Wind)
  Epic:    PlatinumRubberDuck (Wipe, Scrape, Polish, Test Shake)
  Mythic:  JadeDragonClock (Replace Hand), RestorersMiniatureShop (Reassemble Sign)
  Secret:  SunIdol (Reassemble Gem), Astrolabe (Replace Ring), HourglassOfInfiniteDust (Replace Sand)
Style and kit from clockwork_crate.py: Z up, front toward Blender -Y, 1 unit = 1 stud, bottom at Z 0, one object per part
name, no textures (Studio colours them). Repair parts (Hand, Sign, Gem, Ring, Sand) are their own objects.
Pass 1 renders a preview per item (assets/previews/<Id>.png). Pass 2 builds all 8 side by side (6 studs apart, object names
"<Id>__<Part>") into ONE file, assets/models/ItemFixes.glb, so Studio needs a single Import 3D. It also writes
tools/studio/WrapItemFixes.luau, which turns that import into the 8 finished items (run it in the Command Bar).
Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/items_fix.py
Skip renders:  set DF_NO_RENDER=1
"""

import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import mathutils  # noqa: E402
from clockwork_crate import *  # noqa: E402,F401,F403
from clockwork_crate import PALETTE, PI, BR, CH, DB, EN, PA, WD, REG  # noqa: E402

PALETTE.update(
    {
        "sunny": "F2C94C", "sunnydark": "E0AE33", "beak": "E8892B", "white": "FAF7F2", "platinum": "D9DDE3",
        "toyred": "C0392B", "cream": "F4F0E8", "jade": "4E9A76", "darkjade": "2F6B52", "stone": "6E7466",
        "sand": "E2C48A", "aqua": "3FC1C9", "coral": "E9795F", "kelp": "4F6B3A", "plaster": "EFE3CC",
        "roof": "7A2630", "sage": "7FA37C", "warm": "FFD9A0", "teal": "1F7A7A", "barnacle": "D8D2C4",
    }
)
GL = (0.1, 0.08)  # gem surface
GLASS = (0.0, 0.05)


def turn_all(P, angle):
    """Turn a whole item around the world Z axis (a three-quarter pose reads better than head-on from the bench)."""
    M = mathutils.Matrix.Rotation(angle, 4, "Z")
    for o in P:
        o.matrix_world = M @ o.matrix_world
    return P


def bake(parts):
    """Apply rotation and scale so every mesh is world-aligned: bounding boxes (here and the Studio MeshPart sizes) stay tight."""
    for o in parts:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.object.select_all(action="DESELECT")
    return parts


def place(o, loc=(0, 0, 0), rx=0.0, ry=0.0, rz=0.0):
    """Rotate an object built around the origin, then move it (rotations bake into the mesh)."""
    rot(o, rx, ry, rz)
    o.location = loc
    return o


def prism_roof(name, w, d, h, loc):
    """Gable roof: ridge along X at the top, eaves at the bottom front and back."""
    me = bpy.data.meshes.new(name)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    bm = bmesh.new()
    x, y = w / 2, d / 2
    v = [bm.verts.new(p) for p in [(-x, -y, 0), (x, -y, 0), (x, y, 0), (-x, y, 0), (-x, 0, h), (x, 0, h)]]
    for f in [(0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5), (0, 3, 2, 1)]:
        bm.faces.new([v[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o.location = loc
    return o


# ------------------------------------------------------------------------------------------------- ducks
def duck_shapes(body_col, wing_col, beak_col, eye_col, body_metal, lift=0.0):
    P = []
    z = lift
    body = sphere("b", 0.62, (0, 0.1, 0.5 + z), (0.95, 1.25, 0.8), segments=24, rings=12)
    tail = cone(0.3, 0.02, 0.5, (0, 0.82, 0.78 + z), (-0.95, 0, 0), 14)
    P.append(part([body, tail], "Body", body_col, body_metal, subsurf=1))
    head = sphere("h", 0.38, (0, -0.4, 1.2 + z), (1, 1, 0.96), segments=20, rings=10)
    neck = cyl(0.27, 0.35, (0, -0.32, 0.95 + z), (0.25, 0, 0), 16)
    P.append(part([head, neck], "Head", body_col, body_metal, subsurf=1))
    wings = [sphere("w", 0.34, (s * 0.55, 0.15, 0.62 + z), (0.32, 1.0, 0.58), segments=14, rings=8) for s in (-1, 1)]
    for w, s in zip(wings, (-1, 1)):
        rot(w, 0.25, 0, s * -0.12)
        w.location = (s * 0.55, 0.15, 0.62 + z)
    P.append(part(wings, "Wings", wing_col, body_metal, subsurf=1))
    beak = sphere("bk", 0.2, (0, -0.74, 1.12 + z), (1.15, 1.35, 0.42), segments=20, rings=10)
    P.append(part(beak, "Beak", beak_col, (0.0, 0.4)))
    eyes = [sphere("e", 0.075, (s * 0.17, -0.68, 1.3 + z), (1, 0.7, 1.15), segments=14, rings=8) for s in (-1, 1)]
    P.append(part(eyes, "Eyes", eye_col, (0.1, 0.1)))
    glints = [sphere("g", 0.025, (s * 0.15, -0.735, 1.33 + z), segments=8, rings=6) for s in (-1, 1)]
    P.append(part(glints, "Glints", "white", (0.0, 0.2)))
    return P


def build_duck():
    """Rubber Duck, Common. The classic bath duck, sunny yellow with an orange beak, turned three-quarter. ~1.6 long."""
    return turn_all(duck_shapes("sunny", "sunnydark", "beak", "ink", (0.0, 0.35)), math.radians(-35))


def build_platinum_duck():
    """Platinum Rubber Duck, Epic. The same duck in polished platinum with sapphire eyes and a little brass crown,
    sitting on a royal velvet cushion with tassels."""
    lift = 0.3
    P = duck_shapes("platinum", "platinum", "brass", "royal", (1.0, 0.18), lift=lift)
    cush = lathe("cu", [(0, 0), (0.85, 0), (0.98, 0.07), (0.92, 0.2), (0.6, 0.3), (0, 0.3)], steps=40)
    P.append(part(cush, "Cushion", "royal", (0.0, 0.8), subsurf=1))
    tas = []
    for a in [PI / 4 + k * PI / 2 for k in range(4)]:
        x, y = 0.86 * math.cos(a), 0.86 * math.sin(a)
        tas.append(sphere("t", 0.06, (x, y, 0.2), segments=10, rings=6))
        tas.append(cone(0.06, 0.015, 0.16, (x, y, 0.1), (PI, 0, 0), 8))
    P.append(part(tas, "Tassels", "brass", BR))
    crown = [cyl(0.16, 0.08, (0, -0.4, 1.56 + lift), verts=20)]
    for k in range(5):
        a = k * 2 * PI / 5
        crown.append(cone(0.045, 0.0, 0.14, (0.15 * math.cos(a), -0.4 + 0.15 * math.sin(a), 1.66 + lift), verts=6))
    P.append(part(crown, "Crown", "deepbrass", DB))
    P.append(part(gem(0.04, (0, -0.56, 1.57 + lift)), "Jewel", "oxblood", GL, smooth=False))
    return turn_all(P, math.radians(-35))


# ------------------------------------------------------------------------------------------------- spinning top
def build_top():
    """Spinning Top, Common. Lathed toy-red body with cream bands, royal cap, walnut handle, steel tip it stands on."""
    P = []
    body = lathe("b", [(0, 0.18), (0.12, 0.2), (0.45, 0.42), (0.78, 0.66), (0.86, 0.76), (0.82, 0.86), (0.6, 0.96), (0.3, 1.02), (0, 1.04)], steps=56)
    P.append(part(body, "Body", "toyred", (0.0, 0.3), subsurf=1))
    bands = [torus("b1", 0.84, 0.045, (0, 0, 0.76), major_seg=56, minor_seg=8), torus("b2", 0.5, 0.03, (0, 0, 0.44), major_seg=48, minor_seg=6),
             torus("b3", 0.68, 0.03, (0, 0, 0.93), major_seg=48, minor_seg=6)]
    P.append(part(bands, "Band", "cream", (0.0, 0.35)))
    cap = lathe("c", [(0, 1.0), (0.34, 1.0), (0.33, 1.07), (0.2, 1.12), (0, 1.13)], steps=40)
    P.append(part(cap, "Cap", "royal", (0.0, 0.3), subsurf=1))
    stem = [cyl(0.075, 0.5, (0, 0, 1.37), verts=20), sphere("k", 0.12, (0, 0, 1.66), segments=20, rings=12)]
    P.append(part(stem, "Stem", "walnut", WD))
    P.append(part(cone(0.14, 0.015, 0.2, (0, 0, 0.1), (PI, 0, 0), 20), "Tip", "chrome", CH))
    return P


# ------------------------------------------------------------------------------------------------- jade dragon clock
def build_jade_clock():
    """Jade Dragon Clock, Mythic. A jade drum clock on a brass cradle and dark walnut plinth, a dragon coiled around it
    clutching a pearl, ivory face with gold markers. Replace part: the minute Hand."""
    P = []
    C = (0, 0.05, 1.18)  # clock centre; face toward -Y
    P.append(part(box("p", (1.9, 1.05, 0.22), (0, 0.05, 0.11)), "Plinth", "darkwalnut", WD, bevel=0.05, subsurf=1))
    P.append(part([box("t", (1.94, 1.09, 0.04), (0, 0.05, 0.2))], "Trim", "brass", BR, bevel=0.015))
    cr = lathe("cr", [(0, 0.22), (0.34, 0.22), (0.3, 0.28), (0.16, 0.38), (0.13, 0.46), (0.22, 0.5), (0, 0.5)], steps=32)
    cr.location = (0, 0.05, 0)
    P.append(part(cr, "Stand", "deepbrass", DB))
    drum = lathe("d", [(0, -0.21), (0.64, -0.21), (0.71, -0.17), (0.74, 0), (0.71, 0.17), (0.64, 0.21), (0, 0.21)], steps=56)
    place(drum, C, rx=PI / 2)
    P.append(part(drum, "Body", "jade", (0.05, 0.25), subsurf=1))
    P.append(part(torus("bz", 0.65, 0.05, (C[0], C[1] - 0.2, C[2]), (PI / 2, 0, 0), 56, 8), "Bezel", "brass", BR))
    P.append(part(cyl(0.61, 0.02, (C[0], C[1] - 0.215, C[2]), (PI / 2, 0, 0), 48), "Face", "ivory", (0.0, 0.4)))
    marks = []
    for i in range(12):
        a = i * PI / 6
        m = box("m", (0.035, 0.012, 0.12 if i % 3 == 0 else 0.07), (0, 0, 0))
        place(m, (C[0] + 0.5 * math.sin(a), C[1] - 0.228, C[2] + 0.5 * math.cos(a)), ry=a)
        marks.append(m)
    P.append(part(marks, "Markers", "deepbrass", DB))
    hh = box("hh", (0.05, 0.014, 0.3), (0, 0, 0))
    hh.data.transform(mathutils.Matrix.Translation((0, 0, 0.13)))  # pivot at the clock centre, not the middle of the hand
    place(hh, (C[0], C[1] - 0.235, C[2]), ry=math.radians(120))
    pin = sphere("pin", 0.045, (C[0], C[1] - 0.24, C[2]), segments=12, rings=8)
    P.append(part([hh, pin], "HourHand", "ink", (0.3, 0.3)))
    hand = box("h", (0.035, 0.014, 0.46), (0, 0, 0))
    hand.data.transform(mathutils.Matrix.Translation((0, 0, 0.19)))
    place(hand, (C[0], C[1] - 0.25, C[2]), ry=math.radians(-25))
    P.append(part(hand, "Hand", "deepbrass", DB))
    # the dragon: a tapering coil around the drum, head resting on top-front, tail curling down the back
    pts, radii = [], []
    n = 14
    for k in range(n):
        t = k / (n - 1)
        a = math.radians(-250 + 320 * t)  # tail top-left, round the bottom, head on the top right
        r = 0.86 + 0.04 * math.sin(t * 9)
        pts.append((C[0] + r * math.cos(a), C[1] + 0.26 * math.sin(t * 2 * PI * 1.5), C[2] + r * math.sin(a)))
        radii.append(0.55 + 0.75 * t)
    P.append(part(tube("dr", pts, radii, bevel=0.09, resolution=14), "Dragon", "darkjade", (0.05, 0.3)))
    hx, hy, hz = pts[-1]
    head = [sphere("hd", 0.17, (hx, hy - 0.05, hz + 0.05), (1.0, 1.3, 0.85), segments=20, rings=12),
            box("sn", (0.18, 0.26, 0.12), (hx, hy - 0.25, hz + 0.02))]
    P.append(part(head, "DragonHead", "darkjade", (0.05, 0.3), bevel=0.03))
    horns = [cone(0.04, 0.0, 0.26, (hx + s * 0.09, hy + 0.1, hz + 0.2), (-0.7, s * 0.4, 0), 8) for s in (-1, 1)]
    fins = []
    for k in range(2, n - 1, 2):
        x, y, z = pts[k]
        d = mathutils.Vector((x - C[0], 0, z - C[2])).normalized()
        fins.append(cone(0.05, 0.0, 0.14, (x + d.x * 0.1, y, z + d.z * 0.1), (0, math.atan2(d.x, d.z), 0), 6))
    P.append(part(horns + fins, "Fins", "brass", BR))
    P.append(part([sphere("ey", 0.03, (hx + s * 0.08, hy - 0.2, hz + 0.1), segments=8, rings=6) for s in (-1, 1)], "DragonEyes", "oxblood", GL))
    P.append(part(sphere("pearl", 0.11, (C[0] - 0.62, C[1] - 0.3, C[2] - 0.62), segments=20, rings=12), "Pearl", "ivory", (0.1, 0.12)))
    return P


# ------------------------------------------------------------------------------------------------- sunken sun idol
def build_sun_idol():
    """The Sunken Sun Idol, Secret. A tarnished gold seated idol with a rayed sun disc behind its head, on a chiselled stone
    plinth crusted with barnacles, kelp and coral. Reassemble part: the sea-glass Gem in its chest."""
    P = []
    ped = lathe("p", [(0, 0), (0.92, 0), (0.95, 0.06), (0.88, 0.12), (0.8, 0.16), (0.74, 0.42), (0.82, 0.46), (0.84, 0.54), (0, 0.54)], steps=8)
    P.append(part(ped, "Pedestal", "stone", (0.0, 0.85), bevel=0.02, smooth=False))
    body = lathe("b", [(0, 0.54), (0.52, 0.54), (0.54, 0.62), (0.47, 0.9), (0.4, 1.12), (0.31, 1.28), (0.14, 1.36), (0, 1.37)], steps=32)
    arms = [tube("a", [(s * 0.34, 0.0, 1.22), (s * 0.45, -0.18, 0.98), (s * 0.18, -0.4, 0.84)], [1, 1, 0.9], bevel=0.08, resolution=12) for s in (-1, 1)]
    knees = [sphere("k", 0.2, (s * 0.24, -0.38, 0.66), (1, 1.2, 0.7), segments=16, rings=10) for s in (-1, 1)]
    P.append(part([body] + arms + knees, "Body", "deepbrass", (0.9, 0.38), subsurf=1))
    head = [sphere("h", 0.3, (0, -0.02, 1.58), (1, 0.92, 1.12), segments=28, rings=16),
            box("cr", (0.5, 0.36, 0.12), (0, -0.02, 1.88))]
    P.append(part(head, "Head", "deepbrass", (0.9, 0.38), bevel=0.03, subsurf=1))
    face = [box("brow", (0.42, 0.06, 0.05), (0, -0.3, 1.66)), box("nose", (0.07, 0.07, 0.14), (0, -0.31, 1.56)),
            box("mouth", (0.18, 0.04, 0.03), (0, -0.29, 1.44))]
    face += [box("eye", (0.1, 0.03, 0.035), (s * 0.11, -0.3, 1.6)) for s in (-1, 1)]
    P.append(part(face, "Face", "ink", (0.3, 0.4), bevel=0.01))
    sun = [cyl(0.5, 0.06, (0, 0.26, 1.62), (PI / 2, 0, 0), 40), torus("sr", 0.5, 0.035, (0, 0.22, 1.62), (PI / 2, 0, 0), 48, 6)]
    for i in range(16):
        a = i * PI / 8
        ln = 0.34 if i % 2 == 0 else 0.2
        c = cone(0.07, 0.0, ln, (0, 0, 0), verts=8)
        place(c, (math.sin(a) * (0.5 + ln / 2), 0.26, 1.62 + math.cos(a) * (0.5 + ln / 2)), ry=a)
        sun.append(c)
    P.append(part(sun, "Sun", "brass", BR))
    P.append(part(gem(0.19, (0, -0.44, 1.04), (1, 0.6, 1.25)), "Gem", "aqua", GL, smooth=False))
    barn = []
    for i, (a, z, r) in enumerate([(0.3, 0.5, 0.06), (0.9, 0.3, 0.05), (2.2, 0.45, 0.07), (3.6, 0.2, 0.05), (4.4, 0.5, 0.06), (5.4, 0.35, 0.05), (1.6, 0.08, 0.06)]):
        rr = 0.84 if z > 0.44 else 0.78 if z > 0.15 else 0.92
        barn.append(cone(r, r * 0.45, r * 1.1, (rr * math.cos(a), rr * math.sin(a), z), (0, 0, 0), 8))
    barn += [cone(0.05, 0.02, 0.05, (s * 0.36, -0.18, 0.72), verts=8) for s in (-1, 1)]
    P.append(part(barn, "Barnacles", "barnacle", (0.0, 0.8)))
    kelp = [tube("kp", [(0.78 * math.cos(a), 0.78 * math.sin(a), 0.14), (0.86 * math.cos(a + 0.1), 0.86 * math.sin(a + 0.1), 0.34), (0.82 * math.cos(a - 0.05), 0.82 * math.sin(a - 0.05), 0.56)], [1.0, 0.8, 0.4], bevel=0.035, resolution=8)
            for a in (2.6, 3.0, 5.9)]
    P.append(part(kelp, "Kelp", "kelp", (0.0, 0.6)))
    coral = []
    for a, sc in ((-1.2, 1.0), (-1.45, 0.7)):
        x, y = 0.8 * math.cos(a), 0.8 * math.sin(a)
        coral.append(cone(0.05, 0.02, 0.26 * sc, (x, y, 0.54 + 0.13 * sc), verts=8))
        coral.append(cone(0.035, 0.015, 0.18 * sc, (x + 0.06, y, 0.56 + 0.08 * sc), (0, 0.6, 0), 8))
        coral.append(cone(0.035, 0.015, 0.18 * sc, (x - 0.06, y, 0.56 + 0.08 * sc), (0, -0.6, 0), 8))
    P.append(part(coral, "Coral", "coral", (0.0, 0.6)))
    return P


# ------------------------------------------------------------------------------------------------- astrolabe
def build_astrolabe():
    """The Celestial Astrolabe, Secret. A brass astrolabe held upright in a yoke on a walnut plinth: royal-blue enamelled
    plate with tropic circles, openwork star rete with ice gems, alidade rule, throne and shackle on top.
    Replace part: the outer degree Ring."""
    P = []
    C = (0, 0, 1.22)
    P.append(part(lathe("pl", [(0, 0), (0.86, 0), (0.9, 0.05), (0.86, 0.14), (0.68, 0.2), (0, 0.2)], steps=48), "Plinth", "walnut", WD, subsurf=1))
    yoke = []
    pts = []
    for k in range(9):
        a = math.radians(200 + 140 * k / 8)
        pts.append((C[0] + 0.98 * math.cos(a), 0, C[2] + 0.98 * math.sin(a)))
    yoke.append(tube("yk", pts, [1] * len(pts), bevel=0.05, resolution=12))
    yoke.append(cyl(0.09, 0.2, (0, 0, 0.3), verts=20))
    yoke += [sphere("kn", 0.08, (pts[0][0], 0, pts[0][2]), segments=14, rings=8), sphere("kn", 0.08, (pts[-1][0], 0, pts[-1][2]), segments=14, rings=8)]
    for deg in (200, 340):  # axles from the yoke ends in to the disc rim
        a = math.radians(deg)
        ax = box("ax", (0.04, 0.04, 0.27), (0, 0, 0))
        place(ax, (C[0] + 0.855 * math.cos(a), 0, C[2] + 0.855 * math.sin(a)), ry=math.atan2(math.cos(a), math.sin(a)))
        yoke.append(ax)
    P.append(part(yoke, "Yoke", "deepbrass", DB))
    mater = lathe("m", [(0, -0.05), (0.7, -0.05), (0.73, -0.02), (0.73, 0.02), (0.7, 0.05), (0, 0.05)], steps=64)
    place(mater, C, rx=PI / 2)
    P.append(part(mater, "Mater", "brass", BR))
    P.append(part(cyl(0.62, 0.012, (C[0], -0.056, C[2]), (PI / 2, 0, 0), 56), "Plate", "royal", EN))
    lines = [torus("tl", r, 0.008, (C[0], -0.064, C[2]), (PI / 2, 0, 0), 48, 4) for r in (0.22, 0.4, 0.58)]
    lines.append(box("ax", (1.2, 0.01, 0.012), (C[0], -0.064, C[2])))
    lines.append(box("ay", (0.012, 0.01, 1.2), (C[0], -0.064, C[2])))
    P.append(part(lines, "Lines", "brass", BR))
    rete = [torus("r1", 0.55, 0.022, (C[0], -0.08, C[2]), (PI / 2, 0, 0), 56, 6), torus("ec", 0.34, 0.02, (C[0] + 0.1, -0.08, C[2] + 0.12), (PI / 2, 0, 0), 48, 6)]
    gems = []
    for i in range(8):
        a = i * PI / 4 + 0.2
        c = cone(0.035, 0.0, 0.2, (0, 0, 0), verts=6)
        place(c, (C[0] + math.sin(a) * 0.43, -0.08, C[2] + math.cos(a) * 0.43), ry=a)
        rete.append(c)
        gems.append(gem(0.03, (C[0] + math.sin(a) * 0.32, -0.095, C[2] + math.cos(a) * 0.32)))
    P.append(part(rete, "Rete", "deepbrass", DB))
    P.append(part(gems, "Gems", "ice", GL, smooth=False))
    al = box("al", (1.36, 0.03, 0.06), (0, 0, 0))
    place(al, (C[0], -0.11, C[2]), ry=math.radians(32))
    P.append(part([al, sphere("pin", 0.05, (C[0], -0.12, C[2]), segments=12, rings=8)], "Alidade", "chrome", CH, bevel=0.01))
    ring = [torus("R", 0.8, 0.04, C, (PI / 2, 0, 0), 72, 8)]
    for i in range(36):
        a = i * PI / 18
        t = box("t", (0.02, 0.05, 0.08 if i % 3 == 0 else 0.05), (0, 0, 0))
        place(t, (C[0] + math.sin(a) * 0.8, -0.03, C[2] + math.cos(a) * 0.8), ry=a)
        ring.append(t)
    P.append(part(ring, "Ring", "brass", BR))
    throne = [lathe("th", [(0, 0), (0.12, 0), (0.08, 0.1), (0.13, 0.18), (0.06, 0.24), (0, 0.26)], steps=20), torus("sh", 0.09, 0.02, (0, 0, 0.36), (PI / 2, 0, 0), 20, 6)]
    for o in throne:
        o.location = (C[0], 0, C[2] + 0.84 + o.location.z)
    P.append(part(throne, "Throne", "deepbrass", DB))
    return P


# ------------------------------------------------------------------------------------------------- hourglass
def build_hourglass():
    """The Hourglass of Infinite Dust, Secret. Walnut caps with brass bands, four turned brass balusters, a glass bulb
    with the Sand (Replace part: the bottom mound, the top remainder and the falling stream), star finial on top."""
    P = []
    capp = [(0, 0), (0.72, 0), (0.75, 0.04), (0.75, 0.14), (0.68, 0.18), (0, 0.18)]
    bottom = lathe("cb", capp, steps=48)
    top = lathe("ct", [(r, 2.18 - z) for r, z in capp], steps=48)
    P.append(part([bottom, top], "Caps", "darkwalnut", WD, subsurf=1))
    P.append(part([torus("tb", 0.75, 0.03, (0, 0, 0.09), major_seg=56, minor_seg=6), torus("tt", 0.75, 0.03, (0, 0, 2.09), major_seg=56, minor_seg=6)], "Trim", "brass", BR))
    prof = [(0, 0), (0.07, 0), (0.07, 0.1), (0.045, 0.2), (0.062, 0.5), (0.04, 0.8), (0.072, 0.91), (0.04, 1.02), (0.062, 1.32), (0.045, 1.62), (0.07, 1.72), (0.07, 1.82), (0, 1.82)]
    pil = []
    for k in range(4):
        a = PI / 4 + k * PI / 2
        o = lathe("pi", prof, steps=14)
        o.location = (0.58 * math.cos(a), 0.58 * math.sin(a), 0.18)
        pil.append(o)
    P.append(part(pil, "Pillars", "deepbrass", DB))
    glass = lathe("g", [(0, 0.2), (0.42, 0.2), (0.46, 0.3), (0.44, 0.55), (0.34, 0.8), (0.12, 1.02), (0.06, 1.09), (0.12, 1.16), (0.34, 1.38), (0.44, 1.63), (0.46, 1.88), (0.42, 1.98), (0, 1.98)], steps=48)
    P.append(part(glass, "Glass", "glass", GLASS, subsurf=1))
    sand = [lathe("s1", [(0, 0.22), (0.4, 0.22), (0.42, 0.3), (0.38, 0.42), (0.2, 0.56), (0, 0.63)], steps=40),
            lathe("s2", [(0, 1.12), (0.1, 1.2), (0.3, 1.4), (0.39, 1.53), (0, 1.53)], steps=40),
            cyl(0.018, 0.5, (0, 0, 0.87), verts=8)]
    P.append(part(sand, "Sand", "sand", (0.0, 0.7)))
    fin = [cyl(0.12, 0.06, (0, 0, 2.21), verts=24), cone(0.05, 0.0, 0.2, (0, 0, 2.34), verts=8)]
    P.append(part(fin, "Finial", "brass", BR))
    P.append(part(gem(0.07, (0, 0, 2.48), (1, 1, 1.3)), "Star", "ice", GL, smooth=False))
    P.append(part(box("pq", (0.36, 0.03, 0.08), (0, -0.745, 0.09)), "Plaque", "brass", BR, bevel=0.01))
    return P


# ------------------------------------------------------------------------------------------------- miniature shop
def build_mini_shop():
    """The Restorer's Miniature Shop, Mythic. A diorama of a little restoration shop: cream walls with walnut timber,
    oxblood gable roof and copper chimney, striped awning, glowing shop window (lights up in Studio), lamp post, crates and
    a flower box on a walnut plinth with a cobble path. Reassemble part: the hanging shop Sign."""
    P = []
    P.append(part(box("p", (2.1, 1.6, 0.16), (0, 0, 0.08)), "Plinth", "walnut", WD, bevel=0.04, subsurf=1))
    path = [cyl(0.09, 0.02, (0.3 + dx, -0.45 - dy, 0.165), verts=10) for dx, dy in ((0, 0), (-0.12, 0.17), (0.1, 0.3), (-0.05, 0.44), (0.16, 0.12))]
    P.append(part(path, "Path", "stone", (0.0, 0.8)))
    W = (1.4, 0.9, 0.95)
    wz = 0.16 + W[2] / 2
    P.append(part(box("w", W, (0, 0.18, wz)), "Walls", "plaster", (0.0, 0.7), bevel=0.02))
    tim = []
    for x in (-0.7, 0.7):
        for y in (-0.27, 0.63):
            tim.append(box("c", (0.07, 0.07, W[2]), (x, y, wz)))
    tim += [box("cor", (1.48, 0.98, 0.07), (0, 0.18, 0.16 + W[2])), box("sill", (1.46, 0.04, 0.05), (0, -0.29, 0.2))]
    tim += [box("dfr", (0.36, 0.05, 0.62), (0.34, -0.285, 0.47))]
    P.append(part(tim, "Timber", "darkwalnut", WD, bevel=0.012))
    P.append(part(prism_roof("rf", 1.62, 1.12, 0.55, (0, 0.18, 0.16 + W[2] + 0.03)), "Roof", "roof", (0.0, 0.55), bevel=0.02))
    P.append(part(box("rd", (1.66, 0.08, 0.06), (0, 0.18, 0.16 + W[2] + 0.58)), "Ridge", "brass", BR, bevel=0.015))
    P.append(part([box("ch", (0.18, 0.18, 0.4), (0.45, 0.35, 1.55)), box("chc", (0.24, 0.24, 0.05), (0.45, 0.35, 1.76))], "Chimney", "copper", (0.6, 0.4), bevel=0.015))
    P.append(part(box("d", (0.28, 0.04, 0.55), (0.34, -0.3, 0.44)), "Door", "teal", EN, bevel=0.012))
    P.append(part([sphere("kn", 0.025, (0.25, -0.33, 0.44), segments=8, rings=6)], "Knob", "brass", BR))
    win = [box("sw", (0.56, 0.03, 0.4), (-0.28, -0.285, 0.55)), box("u1", (0.24, 0.03, 0.2), (-0.36, -0.285, 0.95)), box("u2", (0.24, 0.03, 0.2), (0.34, -0.285, 0.95))]
    P.append(part(win, "Windows", "warm", (0.0, 0.2)))
    mull = [box("m1", (0.03, 0.035, 0.4), (-0.28, -0.3, 0.55)), box("m2", (0.56, 0.035, 0.03), (-0.28, -0.3, 0.55))]
    P.append(part(mull, "Mullions", "darkwalnut", WD))
    aw = []
    for i in range(7):
        b = box("a", (0.1, 0.34, 0.025), (0, 0, 0))
        place(b, (-0.58 + i * 0.1 + 0.05, -0.42, 0.83), rx=-0.45)
        aw.append(b)
    P.append(part(aw[0::2], "Awning", "coral", (0.0, 0.6)))
    P.append(part(aw[1::2], "AwningStripe", "cream", (0.0, 0.6)))
    P.append(part([box("bk", (0.04, 0.3, 0.04), (0.34, -0.42, 1.2)), cyl(0.008, 0.1, (0.34, -0.5, 1.14), verts=6)], "Bracket", "steel", (0.8, 0.4)))
    P.append(part(box("sg", (0.8, 0.065, 0.26), (0.34, -0.52, 1.0)), "Sign", "teal", EN, bevel=0.015))
    lamp = [cyl(0.025, 0.7, (-0.85, -0.55, 0.51), verts=10), box("lh", (0.1, 0.1, 0.03), (-0.85, -0.55, 0.88))]
    P.append(part(lamp, "LampPost", "steel", (0.8, 0.4)))
    P.append(part(sphere("bl", 0.06, (-0.85, -0.55, 0.93), segments=12, rings=8), "Bulb", "warm", (0.0, 0.2)))
    crates = [box("c1", (0.22, 0.22, 0.2), (0.82, -0.45, 0.26)), box("c2", (0.17, 0.17, 0.16), (0.8, -0.44, 0.44)), cyl(0.1, 0.24, (0.72, -0.15, 0.28), verts=14)]
    P.append(part(crates, "Crates", "walnut", WD, bevel=0.01))
    P.append(part(box("fb", (0.52, 0.1, 0.07), (-0.28, -0.34, 0.31)), "FlowerBox", "darkwalnut", WD))
    P.append(part([sphere("f", 0.05, (-0.48 + i * 0.1, -0.34, 0.37), segments=8, rings=6) for i in range(5)], "Plants", "sage", (0.0, 0.6)))
    P.append(part([sphere("fl", 0.025, (-0.43 + i * 0.1, -0.37, 0.41), segments=6, rings=4) for i in range(4)], "Flowers", "coral", (0.0, 0.5)))
    return P


# ------------------------------------------------------------------------------------------------- the batch
# id: builder, polish parts, dirt spots, rust spots (Studio front-face x, y: the wrapper casts from the bench camera onto the
# model there), repair parts, decoys (Replace), Studio overrides {part: {material, transparency}}, preview camera
ITEMS = {
    "RubberDuck": (build_duck, ["Body", "Head"], [(-0.3, 0.6), (0.15, 0.75), (0.25, 1.25)], [], [], False, {}, (4.0, 1.8, 0.7)),
    "PlatinumRubberDuck": (build_platinum_duck, ["Body", "Head", "Wings"], [(-0.3, 0.9), (0.15, 1.05), (0.25, 1.55)], [(0.35, 0.9), (-0.15, 1.6)], [], False, {}, (4.6, 2.0, 0.9)),
    "SpinningTop": (build_top, ["Body", "Cap", "Stem"], [(-0.45, 0.75), (0.1, 0.5), (0.45, 0.85)], [], [], False, {}, (4.0, 1.8, 0.8)),
    "JadeDragonClock": (build_jade_clock, ["Body", "Bezel", "Dragon", "Plinth"], [(-0.3, 1.0), (0.05, 0.75), (0.0, 0.15)], [(0.55, 1.0), (-0.5, 0.2)], ["Hand"], True,
                        {"Pearl": {"material": "Glass"}}, (5.4, 2.4, 1.1)),
    "SunIdol": (build_sun_idol, ["Body", "Head", "Sun", "Pedestal"], [(-0.25, 0.75), (0.3, 1.25), (0.0, 0.35)], [(0.6, 1.6), (-0.6, 1.8), (0.2, 0.95)], ["Gem"], False,
                {"Gem": {"material": "Glass", "transparency": 0.1}}, (5.4, 2.4, 1.1)),
    "Astrolabe": (build_astrolabe, ["Mater", "Yoke", "Plinth", "Rete"], [(-0.35, 1.0), (0.3, 1.45), (0.0, 0.12)], [(0.55, 0.9), (-0.6, 1.5)], ["Ring"], True, {}, (5.6, 2.4, 1.2)),
    "HourglassOfInfiniteDust": (build_hourglass, ["Caps", "Pillars", "Finial"], [(-0.25, 1.5), (0.2, 0.6), (0.0, 0.1)], [(0.55, 1.2), (-0.55, 0.5)], ["Sand"], True,
                                {"Glass": {"material": "Glass", "transparency": 0.6}, "Star": {"material": "Neon"}}, (5.6, 2.4, 1.2)),
    "RestorersMiniatureShop": (build_mini_shop, ["Walls", "Roof", "Plinth", "Door"], [(-0.4, 0.4), (0.2, 0.75), (-0.1, 1.3)], [(0.6, 0.2), (0.3, 1.5)], ["Sign"], False,
                               {"Windows": {"material": "Neon"}, "Bulb": {"material": "Neon"}}, (5.0, 2.6, 0.8)),
}
SPACING = 6.0


def colours():
    out = {}
    for n, c, m in REG:
        out[n] = [PALETTE[c], round(0.3 * m, 2)]
    return out


def main():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    wanted = argv or list(ITEMS)
    os.makedirs(OUT_PREVIEWS, exist_ok=True)
    os.makedirs(OUT_MODELS, exist_ok=True)
    render = os.environ.get("DF_NO_RENDER") != "1"
    meta = {}
    # pass 1: one item at a time, for its triangle count, colours and preview
    for item_id in wanted:
        b = ITEMS[item_id]
        reset_scene()
        REG.clear()
        parts = bake(b[0]())
        tris = triangle_count(parts)
        assert tris < 20000, f"{item_id} over the 20,000 hard limit"
        names = [o.name for o in parts]
        assert len(names) == len(set(names)), f"{item_id}: duplicate part names {names}"
        mn = [min((o.matrix_world @ mathutils.Vector(c))[i] for o in parts for c in o.bound_box) for i in range(3)]
        mx = [max((o.matrix_world @ mathutils.Vector(c))[i] for o in parts for c in o.bound_box) for i in range(3)]
        print(f"SUMMARY {item_id} tris={tris} parts={len(parts)} size=({mx[0]-mn[0]:.2f},{mx[1]-mn[1]:.2f},{mx[2]-mn[2]:.2f}) minz={mn[2]:.3f}")
        meta[item_id] = {
            "colors": colours(), "polish": b[1], "dirt": b[2], "rust": b[3], "repair": b[4], "decoys": b[5], "overrides": b[6],
        }
        if render:
            cam = b[7]
            preview_cycles(os.path.join(OUT_PREVIEWS, item_id + ".png"), distance=cam[0], height=cam[1], look_z=cam[2], samples=40)
    # pass 2: all of them side by side in one file, names prefixed with the item id
    reset_scene()
    allparts = []
    for i, item_id in enumerate(wanted):
        REG.clear()
        parts = bake(ITEMS[item_id][0]())
        for o in parts:
            o.name = f"{item_id}__{o.name}"
            o.data.name = o.name + "_geo"
            o.location.x += i * SPACING
        allparts += parts
    export_glb(os.path.join(OUT_MODELS, "ItemFixes.glb"), allparts)
    write_wrapper(meta)
    print("BATCH COMPLETE", wanted)


def write_wrapper(meta):
    src = os.path.join(os.path.dirname(__file__), "..", "studio", "WrapItemFixes.template.luau")
    with open(src, encoding="utf-8") as f:
        tpl = f.read()
    blob = json.dumps(meta, separators=(",", ":"))
    out = os.path.join(os.path.dirname(__file__), "..", "studio", "WrapItemFixes.luau")
    with open(out, "w", encoding="utf-8") as f:
        f.write(tpl.replace("__CONFIG_JSON__", blob.replace("]]", "] ]")))
    print("wrote", os.path.abspath(out))


if __name__ == "__main__":
    main()
