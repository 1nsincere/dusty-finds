"""Clockwork Crate, all 6 items in one batch (docs/item-specs.md, section "Clockwork (crate Clockwork)").
BrassPocketSeismograph (Epic 6/10), ClockworkNightingale (Epic 6/10), GrandfatherOfTime (Legendary 8/10),
PerpetualChronosphere (Mythic 9/10), ToymakersBrassHeart (Secret 9.5/10), GrandAutomatonScribe (Relic 10/10).
Style/rig follows gramophone_diamond.py: Z up, front toward Blender -Y, 1 unit = 1 stud, one object per part name, no textures.
Reassemble/Replace part names (Needle, Wing, Pendulum, Ring, Key, Quill) are real separate objects. No FFD43B, no rarity colours.
Also writes assets/models/clockwork_wrap_configs.lua (a WrapImportedItem CONFIG block for every item).
Run all:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/clockwork_crate.py
Run one:  ... --python tools/blender/clockwork_crate.py -- GrandfatherOfTime
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import mathutils  # noqa: E402
from common import *  # noqa: E402,F401,F403

PI = math.pi
PALETTE.update(
    {
        "royal": "2E4A7D", "brass": "B08D57", "deepbrass": "9A7438", "chrome": "C9CED6", "walnut": "9C6B43",
        "darkwalnut": "6B4528", "steel": "3A3F4A", "verdigris": "3F8F7F", "ivory": "EDE6D3", "ice": "E8F4FF",
        "oxblood": "7A2630", "ink": "1B1F2A", "glass": "9FC4D6", "copper": "B5683A",
    }
)

REG = []  # (part name, colour key, metallic) for the Studio colour table


def cyl(r, depth, loc, rot=(0, 0, 0), verts=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    return bpy.context.active_object


def cone(r1, r2, depth, loc, rot=(0, 0, 0), verts=12):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    return bpy.context.active_object


def gem(radius, loc, scale=(1, 1, 1)):
    """Faceted gem: low-poly icosphere, flat shaded so it sparkles."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=radius, location=loc)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return o


def rot(o, rx=0.0, ry=0.0, rz=0.0):
    o.rotation_euler = (rx, ry, rz)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    o.select_set(False)
    return o


def gear(r_out, r_in, teeth, thick, loc, rotation=(0, 0, 0)):
    """Flat cog around local Z (axis), square teeth; rotate to point the axis where you want."""
    bm = bmesh.new()
    ring_b, ring_t = [], []
    step = 2 * PI / teeth
    for i in range(teeth):
        for off, r in ((0.0, r_in), (0.12, r_out), (0.38, r_out), (0.5, r_in)):
            a = (i + off) * step
            ring_b.append(bm.verts.new((r * math.cos(a), r * math.sin(a), -thick / 2)))
            ring_t.append(bm.verts.new((r * math.cos(a), r * math.sin(a), thick / 2)))
    n = len(ring_b)
    bm.faces.new(ring_b[::1])
    bm.faces.new(ring_t[::1])
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((ring_b[i], ring_b[j], ring_t[j], ring_t[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("gear")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("gear", me)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = rotation
    return o


def part(objs, name, color, metal=(0.0, 0.55), bevel=0.0, subsurf=0, smooth=True):
    if isinstance(objs, (list, tuple)):
        o = join(list(objs), name) if len(objs) > 1 else objs[0]
    else:
        o = objs
    finish(o, name, color, bevel=bevel, subsurf=subsurf, smooth=smooth)
    metal_material(o, color, metal[0], metal[1])
    REG.append((name, color, metal[0]))
    return o


BR = (0.9, 0.28)   # polished brass
DB = (0.9, 0.3)    # deep brass
CH = (1.0, 0.15)   # chrome
WD = (0.05, 0.5)   # wood
EN = (0.3, 0.3)    # enamel / lacquer
PA = (0.0, 0.75)   # paper, matte


# ======================================================================================================================
def build_seismograph():
    """Brass Pocket Seismograph, Epic 6/10. Walnut plinth, brass cradle with a paper drum, chrome Needle on a pivot post,
    gauge dial on a pedestal, cog. Needle = Reassemble part. ~1.9 studs wide."""
    P = []
    P.append(part(box("a", (1.9, 1.2, 0.22), (0, 0, 0.11)), "Plinth", "walnut", WD, bevel=0.04, subsurf=1))
    P.append(part(box("a", (1.74, 1.04, 0.05), (0, 0, 0.245)), "Plate", "brass", BR, bevel=0.015))
    feet = [sphere("f", 0.09, (x, y, 0.02), (1, 1, 0.7), 10, 6) for x in (-0.8, 0.8) for y in (-0.5, 0.5)]
    P.append(part(feet, "Feet", "brass", BR))
    sup = [box("s", (0.10, 0.74, 0.95), (x, 0, 0.745)) for x in (-0.62, 0.62)]
    sup += [box("b", (1.34, 0.08, 0.08), (0, y, 0.38)) for y in (-0.3, 0.3)]
    sup += [box("c", (0.16, 0.20, 0.06), (x, 0, 1.24)) for x in (-0.62, 0.62)]
    P.append(part(sup, "Frame", "brass", BR, bevel=0.02))
    drum = cyl(0.30, 1.14, (0, 0, 0.78), (0, PI / 2, 0), 36)
    P.append(part(drum, "Drum", "deepbrass", DB))
    paper = cyl(0.318, 0.72, (0, 0, 0.78), (0, PI / 2, 0), 40)
    P.append(part(paper, "Paper", "cream", PA))
    axle = cyl(0.045, 1.55, (0, 0, 0.78), (0, PI / 2, 0), 12)
    crank = tube("k", [(-0.78, 0, 0.78), (-0.9, -0.18, 0.78), (-0.9, -0.3, 0.58)], [1, 1, 1], bevel=0.03, resolution=8)
    knob = sphere("kn", 0.06, (-0.9, -0.3, 0.55), segments=10, rings=6)
    P.append(part([axle, crank, knob], "Axle", "chrome", CH))
    post = cyl(0.045, 0.9, (0, 0.5, 0.72), verts=12)
    wt = sphere("w", 0.09, (0, 0.62, 1.12), segments=12, rings=8)
    P.append(part([post, wt], "Post", "chrome", CH))
    needle = tube("Needle", [(0, 0.5, 1.15), (0, 0.3, 1.24), (0, 0.1, 1.15), (0, 0.0, 1.078)], [1, 1, 0.9, 0.7], bevel=0.026, resolution=12)
    P.append(part(needle, "Needle", "chrome", CH))
    ped = box("p", (0.48, 0.14, 0.55), (0.55, -0.42, 0.52))
    P.append(part(ped, "Pedestal", "brass", BR, bevel=0.02))
    dial = cyl(0.19, 0.04, (0.55, -0.5, 0.64), (PI / 2, 0, 0), 32)
    P.append(part(dial, "Dial", "cream", PA))
    bez = torus("z", 0.19, 0.028, (0.55, -0.51, 0.64), (PI / 2, 0, 0), 32, 8)
    hand = box("h", (0.02, 0.012, 0.15), (0.55, -0.525, 0.68))
    rot(hand, 0, 0.6, 0)
    P.append(part([bez], "Bezel", "brass", BR))
    P.append(part(hand, "Hand", "ink", EN))
    g = gear(0.25, 0.19, 14, 0.06, (0.74, 0, 0.78), (0, PI / 2, 0))
    P.append(part(g, "Gear", "brass", BR, smooth=False))
    return P


def build_nightingale():
    """Clockwork Nightingale, Epic 6/10. Walnut base with brass cage, teal enamel bird facing +X, brass Wing on the front
    (-Y) side = Reassemble part, winding key at -X. ~1.8 studs wide."""
    P = []
    base = lathe("b", [(0, 0), (0.85, 0), (0.9, 0.05), (0.9, 0.12), (0.72, 0.2), (0.62, 0.32), (0, 0.32)], steps=40)
    P.append(part(base, "Plinth", "walnut", WD, subsurf=0))
    ring = torus("t", 0.62, 0.035, (0, 0, 0.33), major_seg=32, minor_seg=6)
    P.append(part(ring, "Trim", "brass", BR))
    gr = gear(0.26, 0.2, 14, 0.06, (0, -0.86, 0.17), (PI / 2, 0, 0))
    P.append(part(gr, "Cog", "brass", BR, smooth=False))
    ribs = []
    for i in range(4):
        a = i * PI / 2
        pts = [(0.62 * math.cos(a), 0.62 * math.sin(a), 0.32), (0.76 * math.cos(a), 0.76 * math.sin(a), 0.9),
               (0.5 * math.cos(a), 0.5 * math.sin(a), 1.55), (0, 0, 1.88)]
        ribs.append(tube("r", pts, [1, 1, 1, 1], bevel=0.022, resolution=4))
    ribs.append(torus("c1", 0.74, 0.025, (0, 0, 0.9), major_seg=28, minor_seg=5))
    ribs.append(torus("c2", 0.52, 0.025, (0, 0, 1.52), major_seg=24, minor_seg=5))
    ribs.append(sphere("fin", 0.08, (0, 0, 1.95), segments=12, rings=8))
    P.append(part(ribs, "Cage", "brass", BR))
    perch = [cyl(0.04, 0.62, (0, 0, 0.62), verts=10), tube("br", [(-0.4, 0, 0.9), (0, 0, 0.84), (0.42, 0, 0.9)], [1, 1, 1], bevel=0.035, resolution=8)]
    P.append(part(perch, "Perch", "darkwalnut", WD))
    body = sphere("body", 1.0, (0, 0, 1.12), (0.36, 0.22, 0.26), 20, 12)
    wingB = sphere("wb", 1.0, (-0.05, 0.2, 1.14), (0.28, 0.04, 0.16), 14, 8)
    head = sphere("head", 0.15, (0.34, 0, 1.36), segments=16, rings=10)
    P.append(part([body, wingB, head], "Body", "teal", EN))
    P.append(part(cone(0.05, 0.0, 0.22, (0.54, 0, 1.36), (0, PI / 2, 0), 10), "Beak", "chrome", CH))
    P.append(part(gem(0.03, (0.42, -0.1, 1.42)), "Eyes", "ink", EN, smooth=False))
    tail = sphere("tail", 1.0, (-0.5, 0, 1.06), (0.34, 0.12, 0.04), 16, 8)
    rot(tail, 0, -0.35, 0)
    P.append(part(tail, "Tail", "verdigris", EN))
    wing = sphere("Wing", 1.0, (-0.05, -0.2, 1.14), (0.3, 0.04, 0.17), 18, 10)
    rot(wing, 0, -0.2, 0)
    P.append(part(wing, "Wing", "deepbrass", DB))
    key = [tube("k", [(-0.85, 0, 0.17), (-1.08, 0, 0.17)], [1, 1], bevel=0.035, resolution=8)]
    key += [sphere("b", 1.0, (-1.16, y, 0.17), (0.06, 0.1, 0.04), 12, 6) for y in (-0.1, 0.1)]
    P.append(part(key, "Key", "brass", BR))
    return P


def build_grandfather():
    """Grandfather of Time, Legendary 8/10. Walnut hollow case with glass door, brass pendulum (Replace part) swinging
    behind it, brass-bezel dial, weights, gem spandrels, finials. ~2.4 wide, 3.4 tall."""
    P = []
    plinth = [box("p", (2.0, 1.2, 0.18), (0, 0, 0.09)), box("p2", (1.7, 1.0, 0.16), (0, 0, 0.26))]
    P.append(part(plinth, "Plinth", "darkwalnut", WD, bevel=0.035))
    case = [box("bk", (1.0, 0.08, 1.6), (0, 0.36, 1.14)), box("sl", (0.14, 0.8, 1.6), (-0.57, 0, 1.14)),
            box("sr", (0.14, 0.8, 1.6), (0.57, 0, 1.14)), box("t", (1.28, 0.8, 0.1), (0, 0, 1.99)),
            box("b", (1.28, 0.8, 0.1), (0, 0, 0.39))]
    case += [box("hood", (1.5, 0.92, 0.98), (0, 0, 2.55))]
    P.append(part(case, "Case", "walnut", WD, bevel=0.03))
    frame = [box("f1", (0.9, 0.04, 0.05), (0, -0.42, 1.92)), box("f2", (0.9, 0.04, 0.05), (0, -0.42, 0.46)),
             box("f3", (0.05, 0.04, 1.5), (-0.45, -0.42, 1.19)), box("f4", (0.05, 0.04, 1.5), (0.45, -0.42, 1.19))]
    frame += [cyl(0.06, 1.0, (x, -0.44, 2.55), verts=12) for x in (-0.78, 0.78)]
    frame += [box("pd", (1.7, 1.04, 0.1), (0, 0, 3.09))]
    P.append(part(frame, "Trim", "brass", BR, bevel=0.012))
    glass = part(box("g", (0.84, 0.02, 1.4), (0, -0.4, 1.19)), "Glass", "glass", (0.0, 0.1))
    glass.data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.25
    P.append(glass)
    P.append(part([sphere("ft", 0.1, (x, y, 0.0), (1, 1, 0.7), 10, 6) for x in (-0.9, 0.9) for y in (-0.5, 0.5)], "Feet", "brass", BR))
    dome = sphere("dome", 1.0, (0, 0, 3.14), (0.72, 0.46, 0.34), 24, 8)
    P.append(part(dome, "Hood", "walnut", WD))
    fin = [sphere("fs", 0.08, (x, 0, 3.2), segments=10, rings=6) for x in (-0.7, 0.7)]
    fin += [cone(0.06, 0.0, 0.3, (0, 0, 3.58), verts=10), sphere("fc", 0.09, (0, 0, 3.4), segments=10, rings=6)]
    P.append(part(fin, "Finial", "brass", BR))
    dial = cyl(0.5, 0.05, (0, -0.47, 2.55), (PI / 2, 0, 0), 40)
    P.append(part(dial, "Dial", "ivory", PA))
    bez = [torus("z", 0.5, 0.035, (0, -0.5, 2.55), (PI / 2, 0, 0), 32, 6)]
    for i in range(12):
        a = i * PI / 6
        m = box("m", (0.03, 0.02, 0.09), (0.4 * math.sin(a), -0.5, 2.55 + 0.4 * math.cos(a)))
        rot(m, 0, a, 0)
        bez.append(m)
    P.append(part(bez, "Marks", "brass", BR))
    h1 = box("h1", (0.04, 0.015, 0.34), (0.08, -0.51, 2.65))
    rot(h1, 0, -0.45, 0)
    h2 = box("h2", (0.035, 0.015, 0.24), (-0.1, -0.51, 2.5))
    rot(h2, 0, 1.9, 0)
    P.append(part([h1, h2, sphere("hub", 0.04, (0, -0.52, 2.55), segments=10, rings=6)], "Hands", "ink", EN))
    gems = [gem(0.06, (x, -0.47, 2.55 + z), (1, 0.6, 1)) for x in (-0.64, 0.64) for z in (-0.3, 0.3)]
    P.append(part(gems, "Gems", "royal", EN, smooth=False))
    rod = box("rod", (0.035, 0.035, 1.05), (0, -0.02, 1.38))
    bob = lathe("bob", [(0, -0.03), (0.15, -0.03), (0.24, 0.0), (0.26, 0.03), (0.22, 0.06), (0.0, 0.06)], steps=28)
    rot(bob, PI / 2, 0, 0)
    bob.location = (0, -0.02, 0.85)
    P.append(part([rod, bob], "Pendulum", "deepbrass", DB))
    wts = [cyl(0.1, 0.5, (x, 0.18, 0.78), verts=14) for x in (-0.3, 0.3)]
    wts += [cyl(0.012, 0.5, (x, 0.18, 1.3), verts=6) for x in (-0.3, 0.3)]
    P.append(part(wts, "Weights", "brass", BR))
    return P


def build_chronosphere():
    """Perpetual Chronosphere, Mythic 9/10. Tiered steel pedestal with brass bands and gems, three-arm armature, teal
    verdigris Core (Neon in Studio), outer hour Ring (the Reassemble part), two gimbal rings, cog train. ~3.1 wide."""
    P = []
    ped = lathe("p", [(0, 0), (1.5, 0), (1.55, 0.06), (1.55, 0.16), (1.36, 0.24), (1.3, 0.4), (1.05, 0.5), (1.0, 0.64), (0, 0.64)], steps=48)
    P.append(part(ped, "Pedestal", "steel", EN))
    tr = [torus("t1", 1.32, 0.045, (0, 0, 0.42), major_seg=48, minor_seg=8), torus("t2", 1.0, 0.04, (0, 0, 0.66), major_seg=40, minor_seg=8)]
    P.append(part(tr, "Trim", "brass", BR))
    arms = []
    for k in range(3):
        a = PI / 2 + k * 2 * PI / 3
        pts = [(0.92 * math.cos(a), 0.92 * math.sin(a), 0.64), (1.0 * math.cos(a), 1.0 * math.sin(a), 1.4),
               (0.7 * math.cos(a), 0.7 * math.sin(a), 2.5), (0.12 * math.cos(a), 0.12 * math.sin(a), 3.12)]
        arms.append(tube("a", pts, [1.2, 1, 0.9, 0.8], bevel=0.065, resolution=10))
    arms.append(sphere("cap", 0.17, (0, 0, 3.2), segments=14, rings=8))
    arms.append(cone(0.07, 0.0, 0.32, (0, 0, 3.5), verts=8))
    P.append(part(arms, "Armature", "deepbrass", DB))
    P.append(part(sphere("core", 0.55, (0, 0, 1.75), segments=24, rings=14), "Core", "verdigris", (0.2, 0.15)))
    ring = [torus("R", 1.12, 0.065, (0, 0, 1.75), major_seg=56, minor_seg=8)]
    for i in range(12):
        a = i * PI / 6
        m = box("m", (0.06, 0.06, 0.16), (1.12 * math.cos(a), 1.12 * math.sin(a), 1.75))
        rot(m, 0, 0, a)
        ring.append(m)
    P.append(part(ring, "Ring", "brass", BR))
    P.append(part(torus("R2", 0.86, 0.045, (0, 0, 1.75), (PI / 3, 0, 0), 44, 6), "Ring2", "chrome", CH))
    P.append(part(torus("R3", 0.72, 0.04, (0, 0, 1.75), (0, PI / 3, PI / 2), 40, 6), "Ring3", "deepbrass", DB))
    gs = [gear(0.55, 0.44, 16, 0.1, (-0.55, -1.03, 0.82), (PI / 2, 0, 0)), gear(0.36, 0.28, 12, 0.1, (0.38, -1.03, 0.6), (PI / 2, 0, 0)),
          gear(0.22, 0.17, 10, 0.1, (0.95, -0.9, 0.9), (PI / 2, 0, 0.4))]
    P.append(part(gs, "Gears", "brass", BR, smooth=False))
    gm = [gem(0.1, (1.3 * math.cos(a), 1.3 * math.sin(a), 0.5), (1, 1, 1.2)) for a in [i * PI / 3 + PI / 6 for i in range(6)]]
    P.append(part(gm, "Gems", "ice", (0.1, 0.08), smooth=False))
    return P


def build_brass_heart():
    """Toymaker's Brass Heart, Secret 9.5/10. Oxblood enamel heart in a brass rib cage on a walnut plinth with toy
    blocks, a glowing Core in a framed window (Neon in Studio), cogs, an arcane Halo with runes, a big winding Key (Reassemble)
    sticking out at +X. ~3.0 wide."""
    P = []
    pl = lathe("p", [(0, 0), (1.05, 0), (1.1, 0.06), (1.1, 0.2), (0.95, 0.3), (0.4, 0.42), (0.3, 0.9), (0.38, 0.96), (0.32, 1.0), (0, 1.0)], steps=36)
    P.append(part(pl, "Plinth", "darkwalnut", WD))
    P.append(part(torus("t", 1.1, 0.04, (0, 0, 0.2), major_seg=40, minor_seg=8), "Trim", "brass", BR))
    bl = [box("b1", (0.34, 0.34, 0.34), (-0.7, -0.62, 0.37)), box("b2", (0.3, 0.3, 0.3), (0.62, -0.7, 0.35)), box("b3", (0.28, 0.28, 0.28), (0.1, -0.85, 0.34))]
    rot(bl[0], 0, 0, 0.4)
    rot(bl[1], 0, 0, -0.3)
    rot(bl[2], 0, 0, 0.8)
    P.append(part(bl, "Blocks", "teal", EN, bevel=0.025))
    sl = sphere("sl", 1.0, (-0.4, 0, 2.2), (0.62, 0.52, 0.6), 24, 14)
    sr = sphere("sr", 1.0, (0.4, 0, 2.2), (0.62, 0.52, 0.6), 24, 14)
    tip = cone(0.98, 0.0, 1.25, (0, 0, 1.55), (PI, 0, 0), 28)
    tip.scale = (1, 0.55, 1)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = tip
    tip.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    P.append(part([sl, sr, tip], "Heart", "oxblood", EN))
    ribs = []
    for s in (-1, 1):
        ribs.append(tube("rb", [(0, -0.42, 2.7), (s * 0.85, -0.4, 2.55), (s * 0.85, -0.34, 2.0), (s * 0.4, -0.22, 1.5), (0, -0.1, 1.05)], [1, 1, 1, 1, 1], bevel=0.035, resolution=10))
    ribs.append(torus("win", 0.38, 0.05, (0, -0.42, 2.0), (PI / 2, 0, 0), 32, 8))
    P.append(part(ribs, "Ribs", "deepbrass", DB))
    P.append(part(sphere("core", 0.3, (0, -0.4, 2.0), segments=20, rings=12), "Core", "verdigris", (0.2, 0.15)))
    P.append(part([gear(0.24, 0.18, 12, 0.07, (-0.6, -0.46, 1.5), (PI / 2, 0, 0)), gear(0.18, 0.13, 10, 0.07, (0.62, -0.44, 1.45), (PI / 2, 0, 0.3)),
                   gear(0.15, 0.11, 10, 0.07, (0.0, -0.3, 1.2), (PI / 2, 0, 0.1))], "Gears", "brass", BR, smooth=False))
    key = [tube("k", [(0.95, 0, 2.1), (1.4, 0, 2.1)], [1, 1], bevel=0.05, resolution=8)]
    key += [torus("kb", 0.16, 0.035, (1.5, y, 2.1), (0, PI / 2, 0), 18, 6) for y in (-0.17, 0.17)]
    key += [sphere("kn", 0.06, (1.42, 0, 2.1), segments=10, rings=6)]
    P.append(part(key, "Key", "brass", BR))
    halo = [torus("h", 1.25, 0.03, (0, 0, 2.0), (PI / 2, 0, 0.0), 56, 6)]
    for i in range(8):
        a = i * PI / 4 + PI / 8
        m = box("ru", (0.1, 0.03, 0.14), (1.25 * math.cos(a), 0, 2.0 + 1.25 * math.sin(a)))
        rot(m, 0, -a, 0)
        halo.append(m)
    P.append(part(halo, "Halo", "verdigris", (0.3, 0.2)))
    return P


def build_scribe():
    """Grand Automaton Scribe, Relic 10/10 showpiece. Walnut writing desk with brass trim, drawers, scroll, inkwell, books;
    royal-blue robed automaton with ivory mask, brass pauldrons, jewelled crown, a large clockwork back-gear halo, and a
    feather Quill in its hand (the Replace part). ~3.2 wide, 3.4 tall."""
    P = []
    top = box("top", (3.0, 1.5, 0.14), (0, -0.2, 1.0))
    legs = [lathe("lg", [(0, 0), (0.1, 0), (0.1, 0.05), (0.06, 0.15), (0.1, 0.4), (0.07, 0.7), (0.11, 0.85), (0.0, 0.85)], steps=14) for _ in range(4)]
    for lg, (x, y) in zip(legs, [(-1.3, -0.82), (1.3, -0.82), (-1.3, 0.42), (1.3, 0.42)]):
        lg.location = (x, y, 0.0)
    dr = [box("d", (1.1, 0.06, 0.5), (x, -0.95, 0.62)) for x in (-0.65, 0.65)] + [box("pn", (2.86, 1.3, 0.08), (0, -0.2, 0.34)), box("bk", (2.9, 0.06, 0.6), (0, 0.45, 0.65))]
    P.append(part([top] + legs + dr, "Desk", "walnut", WD, bevel=0.03))
    tr = [box("e1", (3.1, 0.06, 0.06), (0, -0.96, 1.07)), box("e2", (3.1, 0.06, 0.06), (0, 0.56, 1.07))]
    tr += [box("e3", (0.06, 1.58, 0.06), (x, -0.2, 1.07)) for x in (-1.52, 1.52)]
    tr += [sphere("hd", 0.07, (x, -0.99, 0.62), segments=10, rings=6) for x in (-0.65, 0.65)]
    P.append(part(tr, "Trim", "brass", BR, bevel=0.012))
    sc = [box("sc", (1.15, 0.8, 0.015), (0.2, -0.45, 1.08)), cyl(0.05, 0.85, (-0.4, -0.45, 1.12), (PI / 2, 0, 0), 12), cyl(0.05, 0.85, (0.8, -0.45, 1.12), (PI / 2, 0, 0), 12)]
    P.append(part(sc, "Scroll", "cream", PA))
    ink = lathe("ink", [(0, 0), (0.12, 0), (0.15, 0.08), (0.12, 0.2), (0.07, 0.24), (0.0, 0.24)], steps=18)
    ink.location = (-1.15, -0.5, 1.07)
    P.append(part(ink, "Inkwell", "verdigris", (0.2, 0.15)))
    bk = [box("b1", (0.5, 0.36, 0.1), (1.12, -0.55, 1.12)), box("b2", (0.46, 0.34, 0.1), (1.14, -0.54, 1.22))]
    rot(bk[1], 0, 0, 0.2)
    P.append(part(bk, "Books", "oxblood", EN, bevel=0.015))
    robe = lathe("robe", [(0, 0), (0.62, 0), (0.6, 0.12), (0.5, 0.6), (0.42, 0.95), (0.33, 1.1), (0.15, 1.18), (0.0, 1.18)], steps=28)
    robe.location = (0, 0.15, 1.07)
    P.append(part(robe, "Body", "royal", EN))
    pauld = [sphere("ps", 0.2, (x, 0.15, 2.18), (1, 1, 0.8), 14, 8) for x in (-0.43, 0.43)]
    pauld += [torus("col", 0.2, 0.04, (0, 0.15, 2.22), major_seg=20, minor_seg=6)]
    P.append(part(pauld, "Pauldrons", "brass", BR))
    P.append(part(sphere("hd", 0.3, (0, 0.1, 2.55), (0.92, 0.9, 1.05), 22, 14), "Head", "ivory", (0.1, 0.35)))
    P.append(part([gem(0.035, (x, -0.2, 2.6), (1, 0.6, 1.4)) for x in (-0.11, 0.11)], "Eyes", "ink", EN, smooth=False))
    chest = [torus("cp", 0.17, 0.035, (0, -0.4, 1.75), (PI / 2, 0, 0), 24, 6), gear(0.12, 0.09, 8, 0.05, (0, -0.42, 1.75), (PI / 2, 0, 0))]
    P.append(part(chest, "Chest", "brass", BR, smooth=False))
    crown = [torus("cr", 0.3, 0.035, (0, 0.1, 2.82), major_seg=28, minor_seg=6)]
    for i in range(7):
        a = i * 2 * PI / 7
        crown.append(cone(0.045, 0.0, 0.2, (0.3 * math.cos(a), 0.1 + 0.3 * math.sin(a), 2.94), verts=6))
    P.append(part(crown, "Crown", "deepbrass", DB))
    gms = [gem(0.045, (0.3 * math.cos(a), 0.1 + 0.3 * math.sin(a), 3.08)) for a in [i * 2 * PI / 7 for i in range(7)]]
    P.append(part(gms, "Gems", "ice", (0.1, 0.08), smooth=False))
    arm_r = tube("ar", [(0.43, 0.15, 2.1), (0.8, 0.0, 1.7), (0.55, -0.45, 1.32), (0.32, -0.62, 1.2)], [1, 1, 1, 1], bevel=0.09, resolution=10)
    arm_l = tube("al", [(-0.43, 0.15, 2.1), (-0.85, 0.0, 1.7), (-0.55, -0.4, 1.2), (-0.35, -0.5, 1.12)], [1, 1, 1, 1], bevel=0.09, resolution=10)
    hands = [sphere("hr", 0.11, (0.32, -0.62, 1.2), segments=12, rings=8), sphere("hl", 0.11, (-0.35, -0.5, 1.13), segments=12, rings=8)]
    P.append(part([arm_r, arm_l] + hands, "Arms", "deepbrass", DB))
    shaft = tube("qs", [(0.32, -0.62, 1.22), (0.26, -0.68, 1.55), (0.2, -0.72, 1.95)], [1, 1, 0.7], bevel=0.018, resolution=8)
    vane = sphere("qv", 1.0, (0.2, -0.74, 1.72), (0.03, 0.16, 0.5), 10, 8)
    rot(vane, 0.0, 0.15, 0.0)
    P.append(part([shaft, vane], "Quill", "ivory", PA))
    nib = cone(0.025, 0.0, 0.14, (0.36, -0.6, 1.15), (0.2, 0.2, 0), 8)
    P.append(part(nib, "Nib", "chrome", CH))
    big = gear(1.05, 0.9, 22, 0.1, (0, 0.85, 2.2), (PI / 2, 0, 0))
    inner = [torus("ir", 0.62, 0.05, (0, 0.78, 2.2), (PI / 2, 0, 0), 36, 6)]
    for i in range(6):
        a = i * PI / 3
        sp = box("sp", (0.07, 0.07, 0.5), (0.35 * math.cos(a), 0.78, 2.2 + 0.35 * math.sin(a)))
        rot(sp, 0, -(a - PI / 2), 0)
        inner.append(sp)
    P.append(part([big] + inner, "Gears", "brass", BR, smooth=False))
    return P


ITEMS = {
    # id: (builder, rarity, polish parts, dirt spots (blender x,y), rust spots, reassemble/replace parts, tray offsets, decoys, camera)
    "BrassPocketSeismograph": (build_seismograph, "Epic 6/10", ["Plinth", "Plate", "Frame", "Drum"], [(-0.55, -0.45), (0.1, -0.5), (0.65, -0.3)], [(-0.5, 0.0), (0.4, 0.3)], ["Needle"], False, (5.0, 2.4, 0.7)),
    "ClockworkNightingale": (build_nightingale, "Epic 6/10", ["Plinth", "Body", "Cage", "Trim"], [(-0.4, -0.55), (0.0, -0.72), (0.4, -0.55)], [(0.55, 0.3)], ["Wing"], False, (5.4, 2.4, 0.95)),
    "GrandfatherOfTime": (build_grandfather, "Legendary 8/10", ["Case", "Trim", "Pendulum", "Hood"], [(-0.55, -0.5), (0.0, -0.55), (0.55, -0.5)], [(-0.6, -0.1), (0.6, 0.0)], ["Pendulum"], True, (9.0, 3.4, 1.7)),
    "PerpetualChronosphere": (build_chronosphere, "Mythic 9/10", ["Pedestal", "Ring", "Armature", "Trim"], [(-0.9, -0.55), (0.0, -1.1), (0.9, -0.6)], [(0.0, 1.0), (-1.0, 0.3)], ["Ring"], False, (10.0, 3.8, 1.7)),
    "ToymakersBrassHeart": (build_brass_heart, "Secret 9.5/10", ["Plinth", "Heart", "Ribs", "Key"], [(-0.6, -0.6), (0.0, -0.9), (0.6, -0.6)], [(-0.8, -0.1), (0.7, 0.2)], ["Key"], False, (9.0, 3.2, 1.6)),
    "GrandAutomatonScribe": (build_scribe, "Relic 10/10", ["Desk", "Body", "Pauldrons", "Trim"], [(-1.1, -0.7), (0.0, -0.95), (1.1, -0.7)], [(-1.2, 0.3), (1.2, 0.2)], ["Quill"], True, (11.0, 4.4, 1.8)),
}
# where each reassemble/replace part sits when fitted (Blender coords), read from the built object


def bbox(objs):
    pts = [o.matrix_world @ mathutils.Vector(c) for o in objs for c in o.bound_box]
    mn = mathutils.Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = mathutils.Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return mn, mx


def lua_config(item_id, meta, parts):
    _, _, polish, dirt, rust, loose, decoys, _ = meta
    by = {o.name: o for o in parts}
    mn, mx = bbox(parts)
    amn, amx = bbox([by[polish[0]]])
    ax, ay = (amn.x + amx.x) / 2, (amn.y + amx.y) / 2
    base_h = 0.12
    w, d = mx.x - mn.x, mx.y - mn.y
    base = (round(max(w, d) * 0.5 + 0.4, 1) * 2 / 2, base_h)  # square-ish plate, a little under the footprint
    base_xz = (round(w * 0.8, 1), round(d * 0.8, 1))

    def st(x, y):  # Blender -> Studio offset from the anchor: x flips, front (-Y) lands on -Z
        return (round(-(x - ax), 2), round(y - ay, 2))

    colors = {}
    for n, c, m in REG:
        colors[n] = (PALETTE[c], round(0.3 * m, 2))
    lines = [f"-- {item_id}  ({meta[1]})   triangles: see Blender log", "{"]
    lines.append(f'\tITEM_ID = "{item_id}",')
    lines.append("\tROTATE_Y_DEGREES = 0,")
    lines.append(f"\tBASE_SIZE = Vector3.new({base_xz[0]}, 0.12, {base_xz[1]}),")
    lines.append("\tSCALE = 1,")
    lines.append("\tCOLORS = {")
    for n, (h, r) in colors.items():
        lines.append(f'\t\t{n} = {{ "{h}", {r} }},')
    lines.append("\t},")
    lines.append("\tPOLISH_PARTS = { " + ", ".join(f'"{p}"' for p in polish) + " },")
    lines.append("\tDIRT_SPOTS = { " + ", ".join("{ %s, %s }" % st(x, y) for x, y in dirt) + " },")
    lines.append("\tRUST_SPOTS = { " + ", ".join("{ %s, %s }" % st(x, y) for x, y in rust) + " },")
    socks = []
    for i, n in enumerate(loose):
        smn, smx = bbox([by[n]])
        cx, cy, cz = (smn.x + smx.x) / 2, (smn.y + smx.y) / 2, (smn.z + smx.z) / 2
        sx, sz = st(cx, cy)
        sy = round(cz - mn.z + base_h, 2)
        tx, tz = round(-1.6 + i * 0.8, 2), round(-(d * 0.4) - 1.0, 2)
        socks.append(f'{{ name = "{n}", socket = Vector3.new({sx}, {sy}, {sz}), tray = Vector3.new({tx}, 0.35, {tz}) }}')
    lines.append("\tSOCKETS = { " + ", ".join(socks) + " },")
    lines.append(f"\tDECOYS = {'true' if decoys else 'false'},")
    lines.append(f"\tTEST_POINT = Vector3.new(0, {round(mx.z - mn.z + base_h + 0.6, 2)}, 0),")
    lines.append("}")
    return "\n".join(lines), mx - mn


def main(items=None, out_name="clockwork_wrap_configs.lua"):
    items = items or ITEMS
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    wanted = argv or list(items)
    os.makedirs(OUT_PREVIEWS, exist_ok=True)
    os.makedirs(OUT_MODELS, exist_ok=True)
    configs, summary = [], []
    for item_id in wanted:
        meta = items[item_id]
        reset_scene()
        REG.clear()
        try:
            parts = meta[0]()
            tris = triangle_count(parts)
            cfg, size = lua_config(item_id, meta, parts)
            print(f"SUMMARY {item_id} {meta[1]} tris={tris} size=({size.x:.2f},{size.y:.2f},{size.z:.2f}) parts={len(parts)}")
            for o in parts:
                print("   ", o.name, len(o.data.polygons))
            assert tris < 20000, f"{item_id} over the 20,000 hard limit"
            cam = meta[7]
            preview_cycles(os.path.join(OUT_PREVIEWS, item_id + ".png"), distance=cam[0], height=cam[1], look_z=cam[2], samples=40)
            export_glb(os.path.join(OUT_MODELS, item_id + ".glb"), parts)
            configs.append(cfg)
            summary.append((item_id, tris, size))
            print("DONE", item_id)
        except Exception as exc:  # keep the batch going; report at the end
            import traceback

            traceback.print_exc()
            print("FAILED", item_id, exc)
    with open(os.path.join(OUT_MODELS, out_name), "w", encoding="utf-8") as f:
        f.write("\n\n".join(configs) + "\n")
    print("BATCH COMPLETE", [(i, t) for i, t, _ in summary])


if __name__ == "__main__":
    main()
