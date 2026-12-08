"""Bayan park pond details: lily pads, lotus, reeds, mossy stones, koi + a seamless ripple texture (Blender 5.x, headless).

Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/pond_life.py
Writes assets/models/PondLife.glb, assets/textures/pond_ripples.png and previews assets/previews/PondLife_<Piece>.png
(all git-ignored). Env: DF_NO_RENDER=1 skips the previews.

Scale: 1 unit = 1 stud, Z up. Every piece sits on z = 0 (its waterline / ground) centred at its own X offset (OFFSETS).
Koi swim toward -Y (head at -Y). Objects are named <Piece>_<Group>, one object per material; tools/studio/BuildPondLife.luau
splits them by prefix and places them round the moat. No textures on the models (Roblox materials carry the look);
the ripple PNG is white + alpha: two copies drift over the water in opposite directions (ParkLifeController).

Pieces
  Pad1 / Pad2   lily pads (big / small), notched, slightly cupped
  Lotus         a pad with a pink lotus flower (two rings of petals, yellow seed head)
  Reeds         a clump of tapered reed blades with cattail heads
  Stone1/Stone2 lumpy river stones with a moss cap
  Koi1 / Koi2   koi: white with orange patches / gold with black patches; tail + side fins
"""

import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
import common as c  # noqa: E402

c.PALETTE.update({
    "pad": "4E8A3A", "paddk": "3B6E2C", "petal": "F2A0BE", "petalin": "FBD3E2", "seed": "E8C23A",
    "reed": "6F8A3A", "cattail": "6B4426", "stone": "8C8A82", "stonedk": "6E6C66", "moss": "5F7F3A",
    "koiwhite": "F7F3EA", "koiorange": "E8662A", "koigold": "E9A93A", "koiblack": "25221F", "fin": "F4D9C2",
})

random.seed(11)
c.reset_scene()
GROUPS: dict[str, list] = {}
COLOURS: dict[str, str] = {}
OFFSETS = [("Pad1", 0), ("Pad2", 4), ("Lotus", 8), ("Reeds", 13), ("Stone1", 19), ("Stone2", 23), ("Koi1", 27), ("Koi2", 31)]


def add(group, obj, colour):
    GROUPS.setdefault(group, []).append(obj)
    COLOURS.setdefault(group, colour)
    return obj


def apply_all(obj):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.select_set(False)
    return obj


def mesh_from(name, verts, faces):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def cyl(name, r, h, loc, verts=10, r2=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r if r2 is None else r2, depth=h, location=loc)
    o = bpy.context.active_object
    o.name = name
    return o


def rod(name, p1, p2, r, verts=6, r2=None):
    p1, p2 = Vector(p1), Vector(p2)
    d = p2 - p1
    o = cyl(name, r, d.length, (0, 0, 0), verts, r2)
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    o.location = (p1 + p2) / 2
    return apply_all(o)


def pad(prefix, x, r, notch_deg=24, z=0.0, group="Pad", colour="pad"):
    """A cupped disc with a wedge cut out (the lily-pad notch). Two layers so it has a little thickness."""
    seg = 28
    verts, faces = [(x, 0, z + 0.02)], []
    a0 = math.radians(notch_deg / 2)
    span = 2 * math.pi - 2 * a0
    for i in range(seg + 1):
        a = a0 + span * i / seg
        rr = r * (1 + 0.04 * math.sin(a * 5))
        verts.append((x + math.cos(a) * rr, math.sin(a) * rr, z + 0.06))  # rim a bit higher than the centre: cupped
    for i in range(1, seg + 1):
        faces.append((0, i, i + 1))
    o = mesh_from(f"{prefix}_{group}", verts, faces)
    m = o.modifiers.new("Solid", "SOLIDIFY")
    m.thickness = 0.05
    return add(f"{prefix}_{group}", o, colour)


def petal(prefix, group, colour, centre, angle, length, width, tilt):
    o = c.sphere("petal", 1, (0, 0, 0), (width, length, 0.05), 10, 6)
    o.location = (0, length * 0.9, 0)
    apply_all(o)
    o.rotation_euler = (tilt, 0, angle)
    apply_all(o)
    o.location = centre
    apply_all(o)
    return add(f"{prefix}_{group}", o, colour)


def koi(prefix, x, body_col, patch_col):
    # body: a lathe along Z (head at the top), laid down to point at -Y, flattened sideways
    prof = [(0, 0), (0.05, 0.03), (0.13, 0.2), (0.2, 0.55), (0.21, 0.85), (0.17, 1.15), (0.1, 1.42), (0.05, 1.52), (0, 1.55)]
    body = c.lathe("body", prof, steps=16)
    body.rotation_euler = (-math.pi / 2, 0, 0)  # +Z -> -Y: the head (top of the lathe) now points at -Y
    body.scale = (0.85, 1, 0.78)
    body.location = (x, 0.75, 0)
    apply_all(body)
    add(f"{prefix}_Body", body, body_col)
    # patches: flattened blobs sitting on the back
    for (py, s) in [(-0.45, 0.17), (0.05, 0.2), (0.45, 0.13)]:
        b = c.sphere("patch", 1, (x + random.uniform(-0.04, 0.04), py, 0.1), (s * 0.9, s * 1.4, 0.11), 10, 6)
        add(f"{prefix}_Patch", b, patch_col)
    # tail: a flat forked fan at +Y
    tail = mesh_from("tail", [(x, 0.72, 0), (x - 0.32, 1.12, 0.02), (x - 0.08, 0.98, 0), (x, 1.0, 0.01), (x + 0.08, 0.98, 0), (x + 0.32, 1.12, 0.02)],
                     [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 5)])
    tail.modifiers.new("Solid", "SOLIDIFY").thickness = 0.03
    add(f"{prefix}_Fin", tail, "fin")
    for side in (-1, 1):
        f = c.sphere("fin", 1, (x + side * 0.24, -0.25, -0.04), (0.16, 0.09, 0.02), 8, 4)
        f.rotation_euler = (0, 0, side * 0.5)
        apply_all(f)
        add(f"{prefix}_Fin", f, "fin")
    # whiskers would be invisible at this size: skip; dark eyes instead
    for side in (-1, 1):
        add(f"{prefix}_Eye", c.sphere("eye", 0.03, (x + side * 0.1, -0.6, 0.07)), "koiblack")


def stone(prefix, x, size, seed):
    rnd = random.Random(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1, location=(0, 0, 0))
    o = bpy.context.active_object
    for v in o.data.vertices:
        v.co *= 1 + rnd.uniform(-0.13, 0.13)
    o.scale = (size, size * rnd.uniform(0.7, 0.9), size * 0.55)
    o.location = (x, 0, size * 0.2)
    apply_all(o)
    add(f"{prefix}_Rock", o, "stone")
    # moss: a squashed cap on the upper side, a little wider than half the stone
    m = c.sphere("moss", 1, (x - size * 0.1, size * 0.05, size * 0.6), (size * 0.66, size * 0.52, size * 0.22), 12, 6)
    add(f"{prefix}_Moss", m, "moss")


# ------------------------------------------------------------------------------------------------ pieces
pad("Pad1", 0, 1.25)
pad("Pad2", 4, 0.8, notch_deg=30, group="Pad", colour="pad")

# Lotus: a pad + flower
pad("Lotus", 8, 1.1, notch_deg=20, colour="pad")
ctr = (8.25, 0.1, 0.12)
for i in range(8):
    petal("Lotus", "Petal", "petal", ctr, i * math.tau / 8, 0.42, 0.17, math.radians(38))
for i in range(6):
    petal("Lotus", "PetalIn", "petalin", (ctr[0], ctr[1], ctr[2] + 0.04), i * math.tau / 6 + 0.3, 0.3, 0.13, math.radians(62))
add("Lotus_Seed", cyl("seed", 0.11, 0.12, (ctr[0], ctr[1], ctr[2] + 0.18), 12, 0.09), "seed")

# Reeds: tapered blades leaning out from a clump, a few cattails
for i in range(16):
    a = random.uniform(0, math.tau)
    base = Vector((13 + math.cos(a) * random.uniform(0, 0.45), math.sin(a) * random.uniform(0, 0.45), 0))
    h = random.uniform(2.2, 3.8)
    lean = Vector((math.cos(a), math.sin(a), 0)) * random.uniform(0.25, 0.8)
    top = base + Vector((0, 0, h)) + lean
    add("Reeds_Blade", rod("blade", base, top, 0.06, 4, 0.008), "reed")
for i in range(4):
    a = i * math.tau / 4 + 0.4
    base = Vector((13 + math.cos(a) * 0.2, math.sin(a) * 0.2, 0))
    top = base + Vector((math.cos(a) * 0.3, math.sin(a) * 0.3, random.uniform(3.0, 3.6)))
    add("Reeds_Blade", rod("stem", base, top, 0.03, 5, 0.025), "reed")
    d = (top - base).normalized()
    add("Reeds_Head", rod("head", top - d * 0.55, top - d * 0.05, 0.085, 8, 0.075), "cattail")

stone("Stone1", 19, 1.0, 3)
stone("Stone2", 23, 0.6, 8)
koi("Koi1", 27, "koiwhite", "koiorange")
koi("Koi2", 31, "koigold", "koiblack")

# ------------------------------------------------------------------------------------------------ join, colour, export
final = []
for group, objs in GROUPS.items():
    for o in objs:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
        o.select_set(False)
    obj = c.join(objs, group) if len(objs) > 1 else objs[0]
    c.finish(obj, group, COLOURS[group], smooth=True)
    final.append(obj)

print("TRIANGLES", c.triangle_count(final))
for p, _ in OFFSETS:
    print(f"  {p:8s} {c.triangle_count([o for o in final if o.name.startswith(p + '_')]):6d}")

os.makedirs(c.OUT_MODELS, exist_ok=True)
os.makedirs(c.OUT_PREVIEWS, exist_ok=True)
c.export_glb(os.path.join(c.OUT_MODELS, "PondLife.glb"), final)
print("EXPORTED", os.path.join(c.OUT_MODELS, "PondLife.glb"))

# ------------------------------------------------------------------------------------------------ ripple texture
# Seamless caustic lines: F2 - F1 of a wrapped Voronoi field (bright where two cells meet), softened. White + alpha.
N, P = 512, 34
rng = np.random.default_rng(5)
pts = rng.random((P, 2)) * N
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
d1 = np.full((N, N), 1e9, np.float32)
d2 = np.full((N, N), 1e9, np.float32)
for px, py in pts:
    dx = np.abs(xx - px)
    dx = np.minimum(dx, N - dx)
    dy = np.abs(yy - py)
    dy = np.minimum(dy, N - dy)
    d = np.sqrt(dx * dx + dy * dy)
    nd2 = np.where(d < d1, d1, np.minimum(d2, d))
    d1 = np.minimum(d1, d)
    d2 = nd2
edge = np.clip(1 - (d2 - d1) / 9.0, 0, 1) ** 2.2
alpha = np.clip(edge * 0.85, 0, 1)
img = bpy.data.images.new("pond_ripples", N, N, alpha=True)
rgba = np.ones((N, N, 4), np.float32)
rgba[..., 3] = alpha
img.pixels = rgba.ravel()
tex_dir = os.path.join(os.path.dirname(c.OUT_MODELS), "textures")
os.makedirs(tex_dir, exist_ok=True)
img.filepath_raw = os.path.join(tex_dir, "pond_ripples.png")
img.file_format = "PNG"
img.save()
print("TEXTURE", img.filepath_raw)

if os.environ.get("DF_NO_RENDER") != "1":
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_cavity = True
    scene.render.resolution_x, scene.render.resolution_y = 1400, 500
    world = bpy.data.worlds.new("W")
    world.color = (0.80, 0.86, 0.92)
    scene.world = world
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    cam.location = (15.5, -15, 9)
    cam.rotation_euler = (Vector((15.5, 0, 0.8)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 38
    scene.render.filepath = os.path.join(c.OUT_PREVIEWS, "PondLife_All.png")
    bpy.ops.render.render(write_still=True)
    print("PREVIEW", scene.render.filepath)
