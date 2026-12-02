"""ShinShin's Mansion: PROPOSAL render only (not a game asset yet). Blender 5.x, headless.

Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/shinshin_mansion_proposal.py
Writes assets/proposals/ShinShinMansion_{front,corner,garden}.png. Study of a pink-and-lilac mansion for the lot of ShinShin's House
(current house is 46.6 x 32.6 x 47.1 studs, pink walls, purple trim). Units: 1 unit = 1 stud. Front faces -Y.
"""

import math
import os

import bpy
from mathutils import Vector

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "proposals")
os.makedirs(OUT, exist_ok=True)

PAL = {
    "wall": "F6C9D9", "wall2": "F0B3CB", "trim": "B79BDD", "trimdark": "8E6FBF", "cream": "FFF3DD", "roof": "B8453F",
    "glass": "9FD3EE", "wood": "7A4E34", "gold": "F2C14E", "grass": "7DBB5A", "path": "E8D9BC", "leaf": "4E9A4A", "leaf2": "6BB35A",
    "water": "8FD6F2", "stone": "D9D2C5", "flower": "FF7FAE", "flower2": "FFE066",
}


def hexc(h):
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    f = lambda v: ((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92
    return (f(r), f(g), f(b), 1)


mats = {}


def mat(name):
    if name not in mats:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = hexc(PAL[name])
        bsdf.inputs["Roughness"].default_value = 0.2 if name in ("glass", "water") else 0.75
        if name == "gold":
            bsdf.inputs["Metallic"].default_value = 0.6
        mats[name] = m
    return mats[name]


def put(obj, name, color):
    obj.name = name
    obj.data.materials.append(mat(color))
    return obj


def box(name, loc, size, color):
    bpy.ops.mesh.primitive_cube_add(location=loc)
    o = bpy.context.object
    o.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    return put(o, name, color)


def cyl(name, loc, r, h, color, r2=None, verts=32):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=h, location=loc)
    return put(bpy.context.object, name, color)


def sphere(name, loc, r, color):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, radius=r, location=loc)
    return put(bpy.context.object, name, color)


def hip_roof(name, cx, cy, z, w, d, h, color, overhang=1.6, ridge=0.0):
    """A hip roof: a pyramid-like frustum (flat ridge if ridge > 0)."""
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=1, radius2=0.001, depth=h, location=(cx, cy, z + h / 2))
    o = bpy.context.object
    o.rotation_euler[2] = math.radians(45)
    o.scale = ((w + overhang * 2) / 2 * math.sqrt(2) / 1, (d + overhang * 2) / 2 * math.sqrt(2) / 1, 1)
    return put(o, name, color)


def window(prefix, x, y, z, facing_y=True, w=2.6, h=4.2):
    """A framed window with shutters on the front (-Y) wall."""
    s = -1
    box(prefix + "_frame", (x, y + s * 0.05, z), (w + 0.7, 0.5, h + 0.7), "trim")
    box(prefix + "_glass", (x, y + s * 0.3, z), (w, 0.2, h), "glass")
    box(prefix + "_barH", (x, y + s * 0.42, z), (w, 0.12, 0.2), "trim")
    box(prefix + "_barV", (x, y + s * 0.42, z), (0.2, 0.12, h), "trim")
    for sx in (-1, 1):
        box(prefix + "_shutter", (x + sx * (w / 2 + 0.95), y + s * 0.2, z), (1.1, 0.25, h), "trimdark")


def column(name, x, y, z0, h):
    cyl(name + "_shaft", (x, y, z0 + h / 2), 0.62, h, "cream")
    cyl(name + "_base", (x, y, z0 + 0.35), 0.95, 0.7, "cream")
    box(name + "_cap", (x, y, z0 + h - 0.3), (1.8, 1.8, 0.6), "cream")


def tree(x, y, s=1.0):
    cyl("trunk", (x, y, 1.6 * s), 0.45 * s, 3.2 * s, "wood")
    sphere("crown", (x, y, 4.6 * s), 2.6 * s, "leaf")
    sphere("crown2", (x + 0.8 * s, y - 0.6 * s, 6.0 * s), 1.9 * s, "leaf2")


def hedge(x, y, w, d):
    box("hedge", (x, y, 0.9), (w, d, 1.8), "leaf")


def build():
    # ground, lawn and a cobbled drive
    box("Lawn", (0, 0, -0.5), (150, 130, 1), "grass")
    box("Drive", (0, -45, 0.05), (9, 64, 0.2), "path")
    cyl("Court", (0, -42, 0.08), 15, 0.2, "path")

    # ---- main block: 2 floors, 44 wide x 30 deep ----
    W, D, F = 44, 30, 9
    box("MainF1", (0, 0, F / 2), (W, D, F), "wall")
    box("PlinthBand", (0, 0, 0.6), (W + 0.8, D + 0.8, 1.2), "stone")
    box("MainF2", (0, 0, F + F / 2), (W, D, F), "wall")
    box("Belt", (0, 0, F), (W + 0.8, D + 0.8, 0.8), "trim")
    box("Cornice", (0, 0, 2 * F), (W + 1.6, D + 1.6, 1.0), "trim")
    hip_roof("MainRoof", 0, 0, 2 * F + 0.5, W, D, 9, "roof", overhang=1.2)
    # dormers
    for x in (-12, 12):
        box("DormerBody", (x, -9, 2 * F + 3.5), (5, 5, 5), "wall2")
        box("DormerWin", (x, -11.6, 2 * F + 3.7), (2.4, 0.3, 3), "glass")
        hip_roof("DormerRoof", x, -9, 2 * F + 6, 5, 5, 3.2, "roof", overhang=0.5)

    # ---- grand central portico with balcony ----
    px, py = 0, -D / 2 - 5
    box("PorticoFloor", (px, py, 0.5), (22, 10, 1), "stone")
    for i, x in enumerate((-9, -3, 3, 9)):
        column(f"Col{i}", x, py - 3.2, 1, 2 * F - 1)
    box("PorticoBeam", (px, py - 3.2, 2 * F - 0.2), (22, 3, 1.2), "cream")
    box("PorticoPediment", (px, py - 3.2, 2 * F + 1.6), (22, 2.6, 2.6), "cream")
    hip_roof("PedimentRoof", px, py - 3.2, 2 * F + 1.0, 20, 3, 4.2, "roof", overhang=1.4)
    sphere("PedimentGem", (px, py - 4.7, 2 * F + 2.8), 1.1, "gold")
    # balcony on the second floor (inside the portico) with balusters
    box("BalconyFloor", (px, py - 0.5, F + 0.2), (20, 8, 0.5), "stone")
    box("BalconyRail", (px, py - 4.3, F + 1.4), (20, 0.5, 0.4), "cream")
    for i in range(14):
        cyl("Baluster", (px - 9.5 + i * 1.46, py - 4.3, F + 0.9), 0.17, 1.2, "cream", verts=10)
    # front door and double stairs
    box("DoorFrame", (0, -D / 2 - 0.15, 3.6), (6.4, 0.5, 7.2), "trim")
    box("DoorL", (-1.5, -D / 2 - 0.45, 3.4), (2.8, 0.3, 6.4), "wood")
    box("DoorR", (1.5, -D / 2 - 0.45, 3.4), (2.8, 0.3, 6.4), "wood")
    box("DoorGlass", (0, -D / 2 - 0.5, 6.6), (6, 0.3, 1.2), "glass")
    for i in range(5):
        box("Step", (0, py - 6.5 - i * 1.0, 0.4 - i * 0.08), (10 + i * 1.2, 1.0, 0.8 - i * 0.16), "stone")
    # second floor balcony doors + front windows
    box("BalcDoorFrame", (0, -D / 2 - 0.15, F + 4.2), (5.4, 0.5, 7.0), "trim")
    box("BalcDoor", (0, -D / 2 - 0.4, F + 4.2), (4.6, 0.3, 6.4), "glass")
    for x in (-17, -12, 12, 17):
        window(f"F1w{x}", x, -D / 2, 4.6)
        window(f"F2w{x}", x, -D / 2, F + 4.6)

    # ---- left round tower with conical roof ----
    tx_, ty_ = -W / 2 - 3, -D / 2 + 4
    cyl("TowerBody", (tx_, ty_, 15), 7.5, 30, "wall2")
    cyl("TowerBand1", (tx_, ty_, 9), 7.9, 0.8, "trim")
    cyl("TowerBand2", (tx_, ty_, 18), 7.9, 0.8, "trim")
    cyl("TowerCorniceRing", (tx_, ty_, 27), 8.4, 1.0, "trim")
    cyl("TowerRoof", (tx_, ty_, 30.5), 9.4, 11, "roof", r2=0.2)
    sphere("TowerFinial", (tx_, ty_, 36.6), 0.9, "gold")
    for z in (4.6, 13.6, 22.6):
        for a in (-50, -20, 10):
            ang = math.radians(a - 90)
            x = tx_ + math.cos(ang) * 7.5
            y = ty_ + math.sin(ang) * 7.5
            b = box("TowerWin", (x, y, z), (2.2, 0.5, 3.8), "glass")
            b.rotation_euler[2] = ang + math.pi / 2

    # ---- right wing: gabled with bay window and chimney ----
    rx = W / 2 + 10
    box("WingBody", (rx, 3, 6.5), (20, 24, 13), "wall")
    box("WingBelt", (rx, 3, 6.6), (20.8, 24.8, 0.8), "trim")
    box("WingCornice", (rx, 3, 13), (21.6, 25.6, 0.9), "trim")
    hip_roof("WingRoof", rx, 3, 13.4, 20, 24, 7, "roof", overhang=1.2)
    cyl("BayWindow", (rx, -9.5, 4), 5, 8, "wall2", verts=6)
    for a in (-1, 0, 1):
        box("BayGlass", (rx + a * 3.1, -13.2 + abs(a) * 1.3, 4.6), (2.6, 0.3, 4), "glass")
    box("Chimney", (rx + 6, 8, 18), (3, 3, 9), "stone")
    box("ChimneyCap", (rx + 6, 8, 22.8), (3.8, 3.8, 0.8), "trim")
    for y in (-2, 6, 12):
        box("WingSideWin", (rx - 10.1, y, 5), (0.3, 2.4, 4), "glass")
        box("WingSideWin2", (rx - 10.1, y, 10), (0.3, 2.4, 3), "glass")

    # ---- glass conservatory on the left back (garden room) ----
    box("ConsFrame", (-W / 2 - 14, 8, 3.5), (16, 12, 7), "cream")
    box("ConsGlass", (-W / 2 - 14, 8, 3.7), (15.4, 11.4, 6.2), "glass").data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.45
    hip_roof("ConsRoof", -W / 2 - 14, 8, 7, 16, 12, 4.5, "glass", overhang=0.6)

    # ---- garden: fountain, hedges, trees, flower beds, fence with gate ----
    cyl("FountainBasin", (0, -42, 0.7), 4.5, 1.4, "stone")
    cyl("FountainWater", (0, -42, 1.45), 4.0, 0.15, "water")
    cyl("FountainStem", (0, -42, 2.6), 0.7, 2.4, "stone")
    cyl("FountainBowl", (0, -42, 3.9), 2.0, 0.5, "stone")
    sphere("FountainSpray", (0, -42, 5.2), 0.9, "water")
    for sx in (-1, 1):
        hedge(sx * 14, -31, 14, 2.5)
        hedge(sx * 24, -20, 2.5, 20)
        for i in range(7):
            sphere("Flower", (sx * (7 + i * 1.8), -27, 0.6), 0.55, "flower" if i % 2 else "flower2")
        tree(sx * 33, -28, 1.2)
        tree(sx * 52, -8, 1.4)
        tree(sx * 46, 28, 1.2)
        box("FenceRail", (sx * 37.5, -58, 2.2), (35, 0.5, 0.5), "cream")
        for i in range(12):
            box("FencePost", (sx * (21 + i * 3), -58, 1.5), (0.7, 0.7, 3.4), "cream")
        box("GatePillar", (sx * 5.6, -58, 3), (1.8, 1.8, 6), "stone")
        sphere("GateLamp", (sx * 5.6, -58, 6.6), 0.8, "gold")
    box("FenceSide", (-72, -20, 2.2), (0.5, 90, 0.5), "cream")


def lights_and_world():
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 3.2
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(50), 0, math.radians(-35))
    bpy.context.collection.objects.link(so)
    w = bpy.data.worlds.new("W")
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs[0].default_value = hexc("BFE3F7")
    bg.inputs[1].default_value = 1.1
    bpy.context.scene.world = w


def shot(name, cam_loc, target, lens=35):
    cam = bpy.data.objects.get("Cam") or bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    if cam.name not in bpy.context.scene.objects:
        bpy.context.collection.objects.link(cam)
    cam.data.lens = lens
    cam.location = cam_loc
    direction = Vector(target) - Vector(cam_loc)
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    bpy.context.scene.render.filepath = os.path.abspath(os.path.join(OUT, name))
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scn = bpy.context.scene
    scn.render.engine = "BLENDER_EEVEE"
    scn.render.resolution_x, scn.render.resolution_y = 1800, 1100
    scn.view_settings.view_transform = "Standard"
    build()
    lights_and_world()
    shot("ShinShinMansion_front.png", (0, -118, 22), (0, 0, 15), 40)
    shot("ShinShinMansion_corner.png", (-95, -85, 38), (4, 0, 14), 38)
    shot("ShinShinMansion_garden.png", (70, -70, 12), (-6, -10, 12), 32)


main()
