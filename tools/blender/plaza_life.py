"""Plaza life props: banderitas strings, monobloc chairs, a karinderya table, clay plant pots (Blender 5.x, headless).

Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/plaza_life.py
Writes assets/models/PlazaLife.glb and previews assets/previews/PlazaLife_<Piece>.png (git-ignored). DF_NO_RENDER=1 skips previews.

Scale: 1 unit = 1 stud, Z up, fronts face -Y, each piece on z = 0 at its own X offset. Objects are <Piece>_<Group>; Studio
(tools/studio/BuildPlazaLife.luau) splits by prefix and colours by group. No textures (Roblox materials carry it, phone friendly).

Pieces
  Band24, Band34, Band44  banderitas: a sagging rope from x = 0 to x = L with triangle flags in 5 colours (Studio stretches the
                          nearest length to fit between two posts; the pivot is the rope's START, at z = 0)
  Monobloc                the white plastic chair every Filipino party has
  Table                   round folding table with a red-and-white cloth, a napkin holder, a calamansi plate, sauce bottles
  Pot1, Pot2              clay pots with a palm-ish plant / a round shrub with little flowers
"""

import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
import common as c  # noqa: E402

c.PALETTE.update({
    "rope": "8C7A5C", "fred": "D6343C", "fyel": "F2C230", "fblu": "2F6FC0", "fwht": "F7F3EA", "fgrn": "2F9A55",
    "plastic": "F4F4F1", "cloth": "C8323C", "clothw": "F7F3EA", "steel": "B9BEC3", "calamansi": "6FA83A", "plate": "F7F3EA",
    "sauce": "5A2E1A", "clay": "B5603E", "leaf": "3F8F3A", "leaf2": "5FAE4A", "bloom": "E85C8A", "soil": "3B2A1E",
})
ONLY = set(filter(None, os.environ.get("DF_PIECES", "").split(",")))
c.reset_scene()
random.seed(3)
GROUPS: dict[str, list] = {}
COLOURS: dict[str, str] = {}


def want(p):
    return not ONLY or p in ONLY


def add(group, obj, colour):
    GROUPS.setdefault(group, []).append(obj)
    COLOURS.setdefault(group, colour)
    return obj


def apply_rot(obj):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    obj.select_set(False)
    return obj


def cyl(name, r, h, loc, verts=16, r2=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r if r2 is None else r2, depth=h, location=loc)
    o = bpy.context.active_object
    o.name = name
    return o


def rod(name, p1, p2, r, verts=8, r2=None):
    p1, p2 = Vector(p1), Vector(p2)
    d = p2 - p1
    o = cyl(name, r, d.length, (0, 0, 0), verts, r2)
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    apply_rot(o)
    o.location = (p1 + p2) / 2
    return o


def bev(o, w=0.04):
    m = o.modifiers.new("Bevel", "BEVEL")
    m.width = w
    m.segments = 2
    m.limit_method = "ANGLE"
    return o


def mesh_from(name, verts, faces):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def solid(o, t):
    m = o.modifiers.new("Solid", "SOLIDIFY")
    m.thickness = t
    return o


FLAGS = [("FlagRed", "fred"), ("FlagYellow", "fyel"), ("FlagBlue", "fblu"), ("FlagWhite", "fwht"), ("FlagGreen", "fgrn")]


def build_band(x0, L, name):
    sag = 0.06 * L
    def y_of(t):  # rope height at t in 0..1 (parabola)
        return -4 * sag * t * (1 - t)
    pts = [(x0 + L * i / 24, 0, y_of(i / 24)) for i in range(25)]
    add(f"{name}_Rope", c.tube("rope", pts, [1] * 25, 0.035, 8), "rope")
    n = int(L / 1.15)
    for i in range(1, n):
        t = i / n
        x = x0 + L * t
        z = y_of(t)
        w, h = 0.8, 0.95
        slope = 4 * sag * (2 * t - 1) / L  # tilt the flag with the rope
        top_l = (x - w / 2, 0, z - slope * w / 2)
        top_r = (x + w / 2, 0, z + slope * w / 2)
        tip = (x + random.uniform(-0.06, 0.06), random.uniform(-0.12, 0.12), z - h)  # a little flutter
        o = solid(mesh_from("flag", [top_l, top_r, tip], [(0, 1, 2)]), 0.03)
        g, col = FLAGS[i % len(FLAGS)]
        add(f"{name}_{g}", o, col)


def build_monobloc(x0):
    P = "Monobloc"
    # seat: a soft rounded slab, a little dish
    add(f"{P}_Plastic", bev(c.box("seat", (1.55, 1.45, 0.12), (x0, 0, 1.55)), 0.06), "plastic")
    # back: a curved shell with three slots between four slats
    for k in range(4):
        u = -0.6 + k * 0.4
        pts = [(x0 + u, 0.68, 1.62), (x0 + u * 1.05, 0.78, 2.3), (x0 + u * 1.08, 0.9, 3.0)]
        add(f"{P}_Plastic", c.tube("slat", pts, [1, 1, 1], 0.1, 8), "plastic")
    add(f"{P}_Plastic", c.tube("backTop", [(x0 - 0.75, 0.88, 3.0), (x0, 0.96, 3.08), (x0 + 0.75, 0.88, 3.0)], [1, 1, 1], 0.12, 10), "plastic")
    # arms
    for sx in (-1, 1):
        add(f"{P}_Plastic", c.tube("arm", [(x0 + sx * 0.78, 0.7, 2.4), (x0 + sx * 0.82, 0.0, 2.25), (x0 + sx * 0.8, -0.6, 2.2), (x0 + sx * 0.78, -0.62, 1.6)],
                                   [1, 1, 1, 1], 0.08, 8), "plastic")
    # four splayed legs
    for sx in (-1, 1):
        for sy in (-1, 1):
            add(f"{P}_Plastic", rod("leg", (x0 + sx * 0.62, sy * 0.58, 1.5), (x0 + sx * 0.78, sy * 0.72, 0.0), 0.09, 8, 0.07), "plastic")


def build_table(x0):
    P = "Table"
    R = 1.9
    # cloth: a top disc plus a draped skirt, red with white panels
    add(f"{P}_Cloth", cyl("top", R, 0.06, (x0, 0, 2.6), 32), "cloth")
    for i in range(16):
        a0, a1 = i * 2 * math.pi / 16, (i + 1) * 2 * math.pi / 16
        verts = [(x0 + R * math.cos(a0), R * math.sin(a0), 2.6), (x0 + R * math.cos(a1), R * math.sin(a1), 2.6),
                 (x0 + (R + 0.12) * math.cos(a1), (R + 0.12) * math.sin(a1), 1.95), (x0 + (R + 0.12) * math.cos(a0), (R + 0.12) * math.sin(a0), 1.95)]
        o = solid(mesh_from("skirt", verts, [(0, 1, 2, 3)]), 0.03)
        if i % 2 == 0:
            add(f"{P}_Cloth", o, "cloth")
        else:
            add(f"{P}_ClothWhite", o, "clothw")
    for k in range(4):  # white checks on the top
        a = k * math.pi / 2 + math.pi / 4
        add(f"{P}_ClothWhite", cyl("dot", 0.45, 0.02, (x0 + 1.0 * math.cos(a), 1.0 * math.sin(a), 2.64), 4), "clothw")
    # folding legs (steel), crossed
    for sx in (-1, 1):
        add(f"{P}_Steel", rod("legA", (x0 + sx * 1.1, -0.9, 0), (x0 - sx * 0.2, 0.9, 2.55), 0.05, 6), "steel")
        add(f"{P}_Steel", rod("legB", (x0 + sx * 1.1, 0.9, 0), (x0 - sx * 0.2, -0.9, 2.55), 0.05, 6), "steel")
    # on the table: napkin holder, calamansi plate, two sauce bottles
    add(f"{P}_Steel", c.box("napkin", (0.5, 0.25, 0.4), (x0 + 0.4, 0.3, 2.83)), "steel")
    add(f"{P}_ClothWhite", c.box("napkins", (0.45, 0.18, 0.3), (x0 + 0.4, 0.3, 2.9)), "clothw")
    add(f"{P}_Plate", cyl("plate", 0.4, 0.05, (x0 - 0.5, -0.3, 2.66), 20), "plate")
    for k in range(5):
        a = k * 1.3
        add(f"{P}_Calamansi", c.sphere("cal", 0.09, (x0 - 0.5 + 0.18 * math.cos(a), -0.3 + 0.18 * math.sin(a), 2.75), segments=8, rings=5), "calamansi")
    for k, bx in enumerate((x0 - 0.1, x0 + 0.1)):
        add(f"{P}_Sauce", cyl("sauce", 0.1, 0.45, (bx, 0.55, 2.86), 10), "sauce")


def build_pot(x0, name, kind):
    pot = [(0, 0), (0.55, 0), (0.75, 0.2), (0.9, 1.1), (1.0, 1.2), (1.0, 1.32), (0.82, 1.32), (0.0, 1.2)]
    o = c.lathe("pot", pot, steps=20)
    o.location = (x0, 0, 0)
    add(f"{name}_Clay", o, "clay")
    add(f"{name}_Soil", cyl("soil", 0.82, 0.05, (x0, 0, 1.25), 18), "soil")
    if kind == "palm":
        for i in range(9):
            a = i * 2 * math.pi / 9 + random.uniform(-0.2, 0.2)
            L = random.uniform(1.8, 2.6)
            p0 = (x0, 0, 1.3)
            p1 = (x0 + math.cos(a) * L * 0.4, math.sin(a) * L * 0.4, 1.3 + L * 0.9)
            p2 = (x0 + math.cos(a) * L * 0.9, math.sin(a) * L * 0.9, 1.3 + L * 0.55)
            add(f"{name}_Leaf", c.tube("frond", [p0, p1, p2], [0.6, 1.0, 0.3], 0.14, 10), "leaf")
    else:
        for i in range(7):
            a = random.uniform(0, 2 * math.pi)
            r = random.uniform(0, 0.45)
            add(f"{name}_Leaf2", c.sphere("bush", random.uniform(0.5, 0.7), (x0 + r * math.cos(a), r * math.sin(a), 1.9 + random.uniform(-0.1, 0.4)),
                                         segments=10, rings=7), "leaf2")
        for i in range(10):
            a = random.uniform(0, 2 * math.pi)
            add(f"{name}_Bloom", c.sphere("bloom", 0.11, (x0 + 0.75 * math.cos(a), 0.75 * math.sin(a), random.uniform(1.8, 2.6)), segments=6, rings=4), "bloom")


OFFSETS = [
    ("Band24", lambda x: build_band(x, 24, "Band24"), 0),
    ("Band34", lambda x: build_band(x, 34, "Band34"), 0),
    ("Band44", lambda x: build_band(x, 44, "Band44"), 0),
    ("Monobloc", build_monobloc, 50),
    ("Table", build_table, 56),
    ("Pot1", lambda x: build_pot(x, "Pot1", "palm"), 64),
    ("Pot2", lambda x: build_pot(x, "Pot2", "shrub"), 70),
]
# the strings are built on top of each other at x = 0 but on separate Y rows so previews and the import stay apart
for i, (piece, builder, x) in enumerate(OFFSETS):
    if want(piece):
        before = set(bpy.data.objects)
        builder(x)
        if piece.startswith("Band"):
            row = {"Band24": 0, "Band34": 6, "Band44": 12}[piece]
            for o in set(bpy.data.objects) - before:
                o.location.y += row
                o.location.z += 8  # hang the strings in the air in the file (Studio re-pivots on the rope start)

final = []
for group, objs in GROUPS.items():
    for o in objs:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if o.type == "CURVE":
            bpy.ops.object.convert(target="MESH")
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
        o.select_set(False)
    obj = c.join(objs, group) if len(objs) > 1 else objs[0]
    c.finish(obj, group, COLOURS[group], smooth=not group.split("_")[1].startswith("Flag"))
    final.append(obj)

print("TRIANGLES", c.triangle_count(final))
os.makedirs(c.OUT_MODELS, exist_ok=True)
os.makedirs(c.OUT_PREVIEWS, exist_ok=True)
if not ONLY:
    c.export_glb(os.path.join(c.OUT_MODELS, "PlazaLife.glb"), final)
    print("EXPORTED")

if os.environ.get("DF_NO_RENDER") != "1":
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_shadows = True
    scene.render.resolution_x, scene.render.resolution_y = 1000, 560
    world = bpy.data.worlds.new("W")
    world.color = (0.80, 0.86, 0.92)
    scene.world = world
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    for o in final:
        o.hide_render = False
    cam.location = Vector((40, -48, 22))
    cam.rotation_euler = (Vector((40, 4, 3)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(c.OUT_PREVIEWS, "PlazaLife_All.png")
    bpy.ops.render.render(write_still=True)
    print("PREVIEWS")
