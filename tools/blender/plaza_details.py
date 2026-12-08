"""Small Pinoy plaza details round the Bayan park (Blender 5.x, headless).

Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/plaza_details.py
Writes assets/models/PlazaDetails.glb and a preview assets/previews/PlazaDetails_All.png (git-ignored).
Env: DF_NO_RENDER=1 skips the preview.

Scale: 1 unit = 1 stud, Z up, every piece stands on z = 0 centred at its own X offset (OFFSETS), its front faces -Y.
Objects are <Piece>_<Group>, one per material; tools/studio/BuildPlazaDetails.luau places them. Kept cheap on purpose
(perf handoff: phones): no textures, no lights, a few hundred triangles each.

Pieces
  Tarp    barangay greeting tarpaulin on a bamboo frame (Tarp_Sign is the plate the Studio SurfaceGui writes on)
  Crates  two stacked plastic softdrink crates full of glass bottles
  Aspin   a sleeping brown street dog, curled up
  Cat     a curled-up orange cat
  Bike    an old bike with a front basket, on its kickstand (leans a little)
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
    "bamboo": "C8A866", "tarp": "F6F2E8", "rope": "B79B6B", "crate": "C8323C", "crate2": "E8B22C", "bottle": "3E6E4A",
    "cap": "D9D4C8", "dog": "A9773F", "dogdk": "6E4A28", "nose": "222222", "cat": "E09A4A", "catlt": "F3D2A2",
    "frame": "2F6E8F", "tyre": "23262B", "steel": "C9CED3", "seat": "3A2A22", "basket": "B98A58",
})
random.seed(4)
c.reset_scene()
GROUPS: dict[str, list] = {}
COLOURS: dict[str, str] = {}
OFFSETS = [("Tarp", 0), ("Crates", 9), ("Aspin", 13), ("Cat", 17), ("Bike", 21)]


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


def cyl(name, r, h, loc, verts=8, r2=None):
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


def blob(name, loc, scale, seg=10, rings=6):
    return c.sphere(name, 1, loc, scale, seg, rings)


# ---- Tarp: 5.6 wide x 2.4 tall plate, bottom edge at 2.6 (people walk past under nothing: it stands at the side)
x = 0
for sx in (-3.0, 3.0):
    add("Tarp_Pole", rod("pole", (x + sx, 0, 0), (x + sx, 0, 5.4), 0.13, 8), "bamboo")
    for k in (1.2, 2.6, 4.0):  # bamboo nodes
        add("Tarp_Pole", c.torus("node", 0.14, 0.035, (x + sx, 0, k), (0, 0, 0), 10, 4), "bamboo")
add("Tarp_Pole", rod("bar", (x - 3.1, 0, 5.15), (x + 3.1, 0, 5.15), 0.09, 6), "bamboo")
add("Tarp_Sign", c.box("tarp", (5.6, 0.04, 2.4), (x, -0.05, 3.85)), "tarp")
for sx in (-2.75, 2.75):  # rope ties at the corners
    for z in (2.7, 5.0):
        add("Tarp_Rope", c.torus("tie", 0.1, 0.025, (x + sx, -0.02, z), (math.pi / 2, 0, 0), 8, 4), "rope")

# ---- Crates: 2 stacked crates (1.5 x 1.0 x 0.75), 12 bottles each poking out of the top
x = 9
for level, (col, rot) in enumerate([("crate", 0.0), ("crate2", 0.12)]):
    z0 = level * 0.78
    cx = x + (0.08 if level else 0)
    cr = c.box("crate", (1.5, 1.0, 0.75), (cx, 0, z0 + 0.375))
    m = cr.modifiers.new("Bev", "BEVEL")
    m.width = 0.05
    cr.rotation_euler = (0, 0, rot)
    apply_all(cr)
    add(f"Crates_Body{level + 1}", cr, col)
    for i in range(4):
        for j in range(3):
            bx = cx - 0.54 + i * 0.36
            by = -0.3 + j * 0.3
            add("Crates_Bottle", cyl("b", 0.1, 0.55, (bx, by, z0 + 0.6), 7, 0.06), "bottle")
            add("Crates_Cap", cyl("c", 0.05, 0.05, (bx, by, z0 + 0.9), 6), "cap")

# ---- Aspin: curled sleeping dog (about 1.9 long)
x = 13
add("Aspin_Fur", blob("body", (x, 0, 0.42), (0.95, 0.62, 0.42), 12, 8), "dog")
add("Aspin_Fur", blob("head", (x - 0.62, -0.38, 0.36), (0.34, 0.32, 0.27)), "dog")
add("Aspin_Fur", blob("snout", (x - 0.72, -0.66, 0.3), (0.16, 0.2, 0.13)), "dog")
add("Aspin_Fur", blob("paw", (x - 0.25, -0.62, 0.14), (0.32, 0.12, 0.1)), "dog")
add("Aspin_Dark", blob("ear", (x - 0.78, -0.3, 0.55), (0.1, 0.16, 0.05)), "dogdk")
add("Aspin_Dark", blob("ear2", (x - 0.45, -0.32, 0.56), (0.1, 0.16, 0.05)), "dogdk")
add("Aspin_Dark", blob("back", (x + 0.15, 0.15, 0.7), (0.45, 0.32, 0.12)), "dogdk")
tail = c.torus("tail", 0.5, 0.08, (x + 0.35, -0.2, 0.2), (0, 0, 0), 14, 5)
add("Aspin_Fur", tail, "dog")
add("Aspin_Nose", blob("nose", (x - 0.74, -0.85, 0.33), (0.05, 0.04, 0.04), 6, 4), "nose")

# ---- Cat: smaller curl, lighter belly
x = 17
add("Cat_Fur", blob("body", (x, 0, 0.27), (0.55, 0.42, 0.27), 12, 8), "cat")
add("Cat_Fur", blob("head", (x - 0.38, -0.25, 0.27), (0.22, 0.2, 0.18)), "cat")
for sx in (-0.47, -0.3):
    ear = cyl("ear", 0.07, 0.14, (x + sx, -0.24, 0.47), 4, 0.0)
    add("Cat_Fur", ear, "cat")
add("Cat_Light", blob("chest", (x - 0.25, -0.38, 0.17), (0.2, 0.1, 0.1)), "catlt")
add("Cat_Fur", c.torus("tail", 0.4, 0.05, (x + 0.05, -0.05, 0.1), (0, 0, 0), 14, 5), "cat")
for i in range(3):  # tabby stripes on the back
    add("Cat_Stripe", blob("stripe", (x + 0.15 - i * 0.18, 0.05, 0.5), (0.04, 0.3, 0.05), 6, 4), "dogdk")

# ---- Bike: about 3.2 long, wheels r 0.6, leaning on its kickstand (8 degrees)
x = 21
bike = []
for wx in (x - 1.1, x + 1.1):
    bike.append(add("Bike_Tyre", c.torus("tyre", 0.6, 0.06, (wx, 0, 0.66), (math.pi / 2, 0, 0), 22, 6), "tyre"))
    bike.append(add("Bike_Steel", c.torus("rim", 0.52, 0.025, (wx, 0, 0.66), (math.pi / 2, 0, 0), 22, 4), "steel"))
    for k in range(6):
        a = k * math.pi / 6
        bike.append(add("Bike_Steel", rod("spoke", (wx - math.cos(a) * 0.5, 0, 0.66 - math.sin(a) * 0.5),
                                          (wx + math.cos(a) * 0.5, 0, 0.66 + math.sin(a) * 0.5), 0.012, 3), "steel"))
pedal = Vector((x - 0.1, 0, 0.62))
seat_top = Vector((x - 0.35, 0, 1.55))
head = Vector((x + 0.85, 0, 1.62))
for a, b in [((x - 1.1, 0, 0.66), pedal), (pedal, seat_top), ((x - 1.1, 0, 0.66), seat_top + Vector((0.05, 0, -0.1))),
             (pedal, head + Vector((0, 0, -0.15))), (seat_top + Vector((0.05, 0, -0.12)), head + Vector((0, 0, -0.1))),
             ((x + 1.1, 0, 0.66), head)]:
    bike.append(add("Bike_Frame", rod("tube", a, b, 0.045, 6), "frame"))
bike.append(add("Bike_Steel", rod("bars", head + Vector((-0.1, -0.35, 0.12)), head + Vector((-0.1, 0.35, 0.12)), 0.03, 5), "steel"))
bike.append(add("Bike_Seat", blob("seat", seat_top + Vector((0, 0, 0.06)), (0.22, 0.1, 0.05), 8, 4), "seat"))
bk = c.box("basket", (0.55, 0.5, 0.35), (head.x + 0.3, 0, head.z - 0.05))
bk.modifiers.new("Solid", "SOLIDIFY").thickness = 0.03
bike.append(add("Bike_Basket", bk, "basket"))
bike.append(add("Bike_Steel", rod("stand", pedal, pedal + Vector((-0.1, 0.5, -0.62)), 0.02, 4), "steel"))
for o in bike:  # lean onto the kickstand side (bake each part's position first, then tilt round the ground line)
    apply_all(o)
    o.rotation_euler = (math.radians(-8), 0, 0)
    apply_all(o)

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
    c.finish(obj, group, COLOURS[group], smooth=not group.endswith("_Sign"))
    final.append(obj)

print("TRIANGLES", c.triangle_count(final))
for p, _ in OFFSETS:
    print(f"  {p:8s} {c.triangle_count([o for o in final if o.name.startswith(p + '_')]):6d}")
os.makedirs(c.OUT_MODELS, exist_ok=True)
os.makedirs(c.OUT_PREVIEWS, exist_ok=True)
c.export_glb(os.path.join(c.OUT_MODELS, "PlazaDetails.glb"), final)
print("EXPORTED", os.path.join(c.OUT_MODELS, "PlazaDetails.glb"))

if os.environ.get("DF_NO_RENDER") != "1":
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_cavity = True
    scene.render.resolution_x, scene.render.resolution_y = 1400, 520
    world = bpy.data.worlds.new("W")
    world.color = (0.80, 0.86, 0.92)
    scene.world = world
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    cam.location = (11, -17, 6)
    cam.rotation_euler = (Vector((11, 0, 1.6)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 35
    scene.render.filepath = os.path.join(c.OUT_PREVIEWS, "PlazaDetails_All.png")
    bpy.ops.render.render(write_still=True)
    print("PREVIEW", scene.render.filepath)
