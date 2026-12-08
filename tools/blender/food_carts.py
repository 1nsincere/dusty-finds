"""Plaza food carts: six one-of-a-kind street food carts that replace the old template carts (Blender 5.x, headless).

Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/food_carts.py
Writes assets/models/FoodCarts.glb and previews assets/previews/FoodCarts_<Cart>.png (git-ignored).
Env: DF_NO_RENDER=1 skips the previews. DF_PIECES=Fishball,Taho builds only those carts (quick look; don't export that).

Scale: 1 unit = 1 stud, Z up, the CUSTOMER side faces -Y, every cart stands on z = 0 centred at its own X offset (OFFSETS).
The vendor stands BEHIND (+Y), so nothing sticks out at the back: push handles are on the sides. Objects are named
<Cart>_<Group> (Fishball_Steel...), one object per material. tools/studio/BuildFoodCarts.luau splits them by prefix, sets
Colour / Material by the group name, and swaps them in for Workspace.CanalTownAssembly.FoodCarts.<Cart>Cart (same names, so
TownTalk's cart vendors keep working). <Cart>_Sign is the painted sign board: Studio puts the FoodSign text on its front.
No textures on purpose: Roblox materials (Wood, Metal, Fabric, Glass, Neon) carry the look, so phones pay no texture memory.

Carts
  Fishball   steel kariton, big wok of bubbling oil, 3 sauce bottles, LPG tank on the shelf, striped beach umbrella, bike wheels
  Taho       bamboo stand, two aluminium taho buckets hung from a carrying pole (pingga), cups, arnibal and sago jars
  HaloHalo   pastel cart, glass case of ingredient jars, hand-crank ice shaver, two tall glasses, striped scalloped canopy
  BananaCue  bamboo cart under a nipa thatch roof, caramel pan on a clay stove with embers, skewers of saba bananas
  Barbecue   ihaw-ihaw grill trough with glowing coals and skewers, prep table, woven fan, corrugated tin roof
  Pandesal   bread bicycle: wooden bread box with a glass lid full of pandesal, bike front with a basket of turon and a horn
"""

import math
import os
import random
import sys

import bpy
import mathutils
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
import common as c  # noqa: E402

c.PALETTE.update({
    "steel": "C9CED3", "iron": "2E3238", "rubber": "23262B", "teal": "2F7F78", "cream": "F4EBD6", "gold": "E3B23C",
    "wood": "8A5A36", "wooddk": "5E3A22", "woodlt": "C99A62", "bamboo": "C8A866", "bamboodk": "9C7A3E", "thatch": "B8945A",
    "red": "C8323C", "yellow": "F2C849", "oil": "B5832A", "ball": "D9893A", "sweet": "5A2E1A", "spicy": "B3261E",
    "vinegar": "E8E2C8", "tank": "C23B2E", "alum": "D5D8DB", "rope": "B79B6B", "cup": "F6F3EA", "arnibal": "7A4320",
    "sago": "E9E3D3", "mint": "9ED9C3", "pink": "F2A7B8", "white": "FBF7EC", "glass": "CFE8F0", "ice": "D8F0FA",
    "ube": "7A4BA8", "leche": "F0C44C", "bean": "8E2A2A", "nata": "7CC26B", "caramel": "8A4A16", "banana": "C98A2E",
    "clay": "A85A3A", "ember": "FF7A2A", "coal": "1E1E1E", "meat": "8E3A22", "isaw": "6B3A26", "tin": "9AA3A8",
    "woven": "C9A46A", "bread": "C9893F", "kraft": "B98A58", "turon": "D8A040", "brass": "C89A3C", "sign": "F4EBD6",
    "signteal": "1F6B63", "basin": "BFC5CA",
})

ONLY = set(filter(None, os.environ.get("DF_PIECES", "").split(",")))
c.reset_scene()
random.seed(7)
GROUPS: dict[str, list] = {}
COLOURS: dict[str, str] = {}


def want(piece: str) -> bool:
    return not ONLY or piece in ONLY


def add(group: str, obj, colour: str):
    GROUPS.setdefault(group, []).append(obj)
    if COLOURS.get(group, colour) != colour:
        print("WARN colour clash in", group, COLOURS[group], "vs", colour)
    COLOURS.setdefault(group, colour)
    return obj


def apply_rot(obj):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    obj.select_set(False)
    return obj


def rot(obj, rx=0.0, ry=0.0, rz=0.0):
    obj.rotation_euler = (rx, ry, rz)
    return apply_rot(obj)


def bev(obj, width=0.05, segments=2):
    m = obj.modifiers.new("Bevel", "BEVEL")
    m.width = width
    m.segments = segments
    m.limit_method = "ANGLE"
    return obj


def solid(obj, t=0.05):
    m = obj.modifiers.new("Solid", "SOLIDIFY")
    m.thickness = t
    return obj


def cyl(name, r, h, loc, verts=16, r2=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r if r2 is None else r2, depth=h, location=loc)
    o = bpy.context.active_object
    o.name = name
    return o


def rod(name, p1, p2, r, verts=8, r2=None):
    """A cylinder from p1 to p2 (legs, poles, spokes, skewers)."""
    p1, p2 = Vector(p1), Vector(p2)
    d = p2 - p1
    o = cyl(name, r, d.length, (0, 0, 0), verts, r2)
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    apply_rot(o)
    o.location = (p1 + p2) / 2
    return o


def box(name, size, loc, b=0.0):
    o = c.box(name, size, loc)
    return bev(o, b) if b > 0 else o


def lathe(name, profile, loc, steps=20):
    o = c.lathe(name, profile, steps=steps)
    o.location = loc
    return o


def mesh_from(name, verts, faces):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def wheel(prefix, centre, r, axis="x", spokes=10, tyre="Tyre", rim="Rim", hub_group="Hub", tyre_col="rubber", rim_col="steel"):
    """A spoked wheel. axis = the axle direction ('x' or 'y')."""
    cx, cy, cz = centre
    rotation = (0, math.pi / 2, 0) if axis == "x" else (math.pi / 2, 0, 0)
    add(f"{prefix}_{tyre}", c.torus("tyre", r, r * 0.09, centre, rotation, 28, 8), tyre_col)
    add(f"{prefix}_{rim}", c.torus("rim", r * 0.86, 0.035, centre, rotation, 28, 6), rim_col)
    for i in range(spokes):
        a = i * 2 * math.pi / spokes
        if axis == "x":
            d = Vector((0, math.cos(a), math.sin(a)))
        else:
            d = Vector((math.cos(a), 0, math.sin(a)))
        add(f"{prefix}_{rim}", rod("spoke", Vector(centre), Vector(centre) + d * r * 0.86, 0.018, 4), rim_col)
    hub = cyl("hub", r * 0.12, 0.3, centre, 12)
    if axis == "x":
        rot(hub, ry=math.pi / 2)
    else:
        rot(hub, rx=math.pi / 2)
    hub.location = centre
    add(f"{prefix}_{hub_group}", hub, rim_col)


def sign_board(prefix, w, h, loc, board_col="sign", frame_group="Trim", frame_col="gold"):
    """The painted sign board (Studio puts the text on its -Y face) with a thin frame behind it."""
    x, y, z = loc
    add(f"{prefix}_Sign", box("sign", (w, 0.1, h), (x, y, z), 0.03), board_col)
    add(f"{prefix}_{frame_group}", box("signframe", (w + 0.22, 0.08, h + 0.22), (x, y + 0.06, z), 0.03), frame_col)


def bottle(group, colour, loc, h=0.9, r=0.18):
    prof = [(0, 0), (r, 0), (r, h * 0.62), (r * 0.45, h * 0.8), (r * 0.4, h), (0, h)]
    add(group, lathe("bottle", prof, loc, 14), colour)


def umbrella(prefix, centre, R, panels=12, drop=0.7, col_a="red", col_b="yellow"):
    cx, cy, cz = centre
    for i in range(panels):
        a0 = i * 2 * math.pi / panels
        a1 = (i + 1) * 2 * math.pi / panels
        am = (a0 + a1) / 2
        apex = (cx, cy, cz + 0.35)
        pts = []
        for a in (a0, am, a1):
            pts.append((cx + R * 0.5 * math.cos(a), cy + R * 0.5 * math.sin(a), cz + 0.12))
        edge = []
        for a, sag in ((a0, 0.0), (am, 0.12), (a1, 0.0)):  # the cloth sags between ribs
            edge.append((cx + R * math.cos(a), cy + R * math.sin(a), cz - drop - sag))
        verts = [apex] + pts + edge
        faces = [(0, 1, 2), (0, 2, 3), (1, 4, 5, 2), (2, 5, 6, 3)]
        o = solid(mesh_from("panel", verts, faces), 0.05)
        grp = "UmbrellaA" if i % 2 == 0 else "UmbrellaB"
        add(f"{prefix}_{grp}", o, col_a if i % 2 == 0 else col_b)
        # rib
        add(f"{prefix}_Pole", rod("rib", (cx, cy, cz + 0.3), edge[0], 0.025, 4), "iron")
    add(f"{prefix}_Trim", c.sphere("tip", 0.12, (cx, cy, cz + 0.45), segments=8, rings=6), "gold")


# ------------------------------------------------------------------------------------------------ carts
def build_fishball(x0):
    P = "Fishball"
    W, D = 4.6, 2.6
    # body: steel box on a frame, teal painted front panel
    add(f"{P}_Steel", box("body", (W, D, 1.9), (x0, 0, 2.2), 0.08), "steel")
    add(f"{P}_Steel", box("top", (W + 0.3, D + 0.3, 0.12), (x0, 0, 3.21), 0.04), "steel")
    add(f"{P}_Paint", box("panel", (W - 0.3, 0.06, 1.5), (x0, -D / 2 - 0.02, 2.2), 0.03), "teal")
    add(f"{P}_Paint", box("panelS1", (0.06, D - 0.4, 1.4), (x0 - W / 2 - 0.02, 0, 2.2), 0.02), "teal")
    add(f"{P}_Paint", box("panelS2", (0.06, D - 0.4, 1.4), (x0 + W / 2 + 0.02, 0, 2.2), 0.02), "teal")
    sign_board(P, 3.8, 0.9, (x0, -D / 2 - 0.12, 2.3))
    # frame legs + lower shelf with an LPG tank
    for sx in (-1, 1):
        for sy in (-1, 1):
            add(f"{P}_Iron", rod("leg", (x0 + sx * (W / 2 - 0.2), sy * (D / 2 - 0.2), 0.25), (x0 + sx * (W / 2 - 0.2), sy * (D / 2 - 0.2), 1.3), 0.06, 8), "iron")
    add(f"{P}_Iron", box("shelf", (W - 0.3, D - 0.3, 0.08), (x0, 0, 0.5), 0.02), "iron")
    tank = [(0, 0), (0.32, 0), (0.36, 0.08), (0.36, 0.7), (0.3, 0.82), (0.12, 0.88), (0.1, 1.0), (0, 1.0)]
    add(f"{P}_Tank", lathe("tank", tank, (x0 + 1.2, 0.3, 0.54), 18), "tank")
    add(f"{P}_Iron", rod("hose", (x0 + 1.2, 0.3, 1.5), (x0 + 0.4, 0.2, 1.3), 0.04, 6), "iron")
    # bike wheels on both ends, a push handle on the +X end
    for sx in (-1, 1):
        wheel(P, (x0 + sx * (W / 2 + 0.22), 0, 0.95), 0.95, "x")
    add(f"{P}_Iron", c.tube("handle", [(x0 + W / 2, -0.9, 3.0), (x0 + W / 2 + 0.7, -0.9, 3.4), (x0 + W / 2 + 0.75, 0, 3.5),
                                       (x0 + W / 2 + 0.7, 0.9, 3.4), (x0 + W / 2, 0.9, 3.0)], [1, 1, 1, 1, 1], 0.05), "iron")
    # big wok of oil with fishballs, a strainer
    wok = [(0, 0), (0.45, 0.04), (0.8, 0.18), (1.0, 0.38), (1.08, 0.46), (1.0, 0.46), (0.78, 0.26), (0.0, 0.14)]
    add(f"{P}_Wok", lathe("wok", wok, (x0 - 0.9, 0, 3.27), 24), "iron")
    add(f"{P}_Oil", cyl("oil", 0.92, 0.04, (x0 - 0.9, 0, 3.67), 24), "oil")
    for i in range(12):
        a = random.uniform(0, 2 * math.pi)
        rr = random.uniform(0.1, 0.7)
        add(f"{P}_Balls", c.sphere("ball", 0.13, (x0 - 0.9 + rr * math.cos(a), rr * math.sin(a), 3.72), segments=8, rings=5), "ball")
    add(f"{P}_Iron", c.torus("strainer", 0.28, 0.025, (x0 - 0.2, -0.2, 3.8), (0.3, 0, 0), 16, 4), "iron")
    add(f"{P}_Iron", rod("strainerH", (x0 + 0.05, -0.2, 3.85), (x0 + 0.7, -0.4, 4.05), 0.03, 6), "iron")
    # three sauce bottles + a cup of skewers
    bottle(f"{P}_Sweet", "sweet", (x0 + 0.8, -0.6, 3.27))
    bottle(f"{P}_Spicy", "spicy", (x0 + 1.25, -0.6, 3.27))
    bottle(f"{P}_Vinegar", "vinegar", (x0 + 1.7, -0.6, 3.27))
    add(f"{P}_Cup", cyl("skcup", 0.2, 0.5, (x0 + 1.3, 0.5, 3.52), 12), "cup")
    for i in range(9):
        a = i * 0.7
        add(f"{P}_Bamboo", rod("stick", (x0 + 1.3 + 0.06 * math.cos(a), 0.5 + 0.06 * math.sin(a), 3.4),
                                 (x0 + 1.3 + 0.22 * math.cos(a), 0.5 + 0.22 * math.sin(a), 4.35), 0.015, 4), "bamboo")
    # beach umbrella on a leaning pole from the back
    add(f"{P}_Pole", rod("pole", (x0 + 0.9, D / 2 + 0.05, 1.0), (x0 + 0.5, 0.25, 7.0), 0.05, 8), "iron")
    umbrella(P, (x0 + 0.5, 0.25, 7.0), 2.6)


def build_taho(x0):
    P = "Taho"
    W, D = 4.4, 1.9
    # bamboo stand: top of slats, legs, braces
    for k in range(7):
        y = -D / 2 + (k + 0.5) * D / 7
        add(f"{P}_Bamboo", rot(cyl("slat", 0.13, W, (0, 0, 0), 10), ry=math.pi / 2), "bamboo").location = (x0, y, 1.6)
    for sx in (-1, 1):
        for sy in (-1, 1):
            add(f"{P}_BambooDk", rod("leg", (x0 + sx * (W / 2 - 0.25), sy * (D / 2 - 0.2), 0), (x0 + sx * (W / 2 - 0.25), sy * (D / 2 - 0.2), 1.6), 0.1, 10), "bamboodk")
        add(f"{P}_BambooDk", rod("brace", (x0 + sx * (W / 2 - 0.25), -D / 2 + 0.2, 0.5), (x0 + sx * (W / 2 - 0.25), D / 2 - 0.2, 0.5), 0.07, 8), "bamboodk")
    add(f"{P}_BambooDk", rod("braceF", (x0 - W / 2 + 0.25, -D / 2 + 0.2, 0.5), (x0 + W / 2 - 0.25, -D / 2 + 0.2, 0.5), 0.07, 8), "bamboodk")
    sign_board(P, 3.2, 0.75, (x0, -D / 2 - 0.15, 1.05), "sign", "Wood", "wood")
    # two aluminium buckets with lids and wooden rims
    bucket = [(0, 0), (0.6, 0), (0.66, 0.08), (0.74, 1.3), (0.78, 1.36), (0.0, 1.36)]
    lid = [(0, 0), (0.8, 0), (0.78, 0.08), (0.5, 0.22), (0.12, 0.28), (0.1, 0.42), (0.16, 0.48), (0, 0.5)]
    for sx in (-1, 1):
        bx = x0 + sx * 1.25
        add(f"{P}_Alum", lathe("bucket", bucket, (bx, 0, 1.73), 22), "alum")
        add(f"{P}_Alum", lathe("lid", lid, (bx, 0, 3.09), 22), "alum")
        add(f"{P}_Wood", c.torus("rim", 0.76, 0.05, (bx, 0, 2.2), (0, 0, 0), 22, 6), "wood")
        add(f"{P}_Wood", c.torus("rim2", 0.7, 0.05, (bx, 0, 1.85), (0, 0, 0), 22, 6), "wood")
        # ropes from the bucket handle up to the carrying pole
        for sy in (-1, 1):
            add(f"{P}_Rope", rod("rope", (bx + 0.7 * sy * 0.0, sy * 0.72, 2.95), (bx, 0, 4.45), 0.03, 4), "rope")
        add(f"{P}_Rope", c.torus("loop", 0.12, 0.03, (bx, 0, 4.45), (math.pi / 2, 0, 0), 10, 4), "rope")
    # the pingga (carrying pole) resting on two forked posts
    add(f"{P}_Bamboo", rod("pingga", (x0 - 2.5, 0.1, 4.55), (x0 + 2.5, 0.1, 4.55), 0.1, 10), "bamboo")
    for sx in (-1, 1):
        px = x0 + sx * 2.05
        add(f"{P}_BambooDk", rod("post", (px, 0.55, 1.6), (px, 0.25, 4.25), 0.08, 8), "bamboodk")
        add(f"{P}_BambooDk", rod("fork1", (px, 0.25, 4.25), (px - 0.18, 0.1, 4.6), 0.05, 6), "bamboodk")
        add(f"{P}_BambooDk", rod("fork2", (px, 0.25, 4.25), (px + 0.18, 0.1, 4.6), 0.05, 6), "bamboodk")
    # between the buckets: a stack of cups, the arnibal (syrup) and sago jars, a ladle
    for k in range(5):
        add(f"{P}_Cup", cyl("cup", 0.17, 0.3, (x0, -0.45, 1.88 + k * 0.08), 12, 0.13), "cup")
    jar = [(0, 0), (0.2, 0), (0.22, 0.05), (0.22, 0.5), (0.16, 0.56), (0.16, 0.62), (0, 0.62)]
    add(f"{P}_Arnibal", lathe("jarA", jar, (x0 - 0.05, 0.25, 1.73), 14), "arnibal")
    add(f"{P}_Sago", lathe("jarS", jar, (x0 + 0.35, 0.3, 1.73), 14), "sago")
    add(f"{P}_Alum", rod("ladle", (x0 + 1.0, -0.2, 3.3), (x0 + 0.55, -0.55, 2.4), 0.03, 6), "alum")


def build_halohalo(x0):
    P = "HaloHalo"
    W, D = 4.8, 2.6
    add(f"{P}_Pastel", box("body", (W, D, 2.0), (x0, 0, 1.55), 0.18), "mint")
    add(f"{P}_Pink", box("stripe", (W + 0.04, D + 0.04, 0.22), (x0, 0, 0.75), 0.06), "pink")
    add(f"{P}_Pink", box("top", (W + 0.25, D + 0.25, 0.14), (x0, 0, 2.6), 0.05), "pink")
    sign_board(P, 3.6, 0.85, (x0, -D / 2 - 0.06, 1.55), "white", "Pink", "pink")
    for sx in (-1, 1):
        for sy in (-1, 1):
            wheel(P, (x0 + sx * (W / 2 - 0.5), sy * (D / 2 - 0.1), 0.38), 0.33, "x", 6, "Tyre", "Rim", "Hub", "rubber", "white")
    add(f"{P}_Steel", c.tube("handle", [(x0 - W / 2, -0.8, 2.3), (x0 - W / 2 - 0.6, -0.8, 2.6), (x0 - W / 2 - 0.65, 0, 2.7),
                                        (x0 - W / 2 - 0.6, 0.8, 2.6), (x0 - W / 2, 0.8, 2.3)], [1, 1, 1, 1, 1], 0.05), "steel")
    # glass case with ingredient jars
    cx = x0 - 0.7
    add(f"{P}_Glass", box("case", (2.9, 1.7, 1.15), (cx, 0.15, 3.25), 0.02), "glass")
    for sx in (-1, 1):
        for sy in (-1, 1):
            add(f"{P}_Frame", box("post", (0.08, 0.08, 1.2), (cx + sx * 1.45, 0.15 + sy * 0.85, 3.25)), "white")
    add(f"{P}_Frame", box("frameTop", (3.0, 1.8, 0.07), (cx, 0.15, 3.85), 0.02), "white")
    fills = [("FillUbe", "ube"), ("FillYellow", "leche"), ("FillRed", "bean"), ("FillGreen", "nata"), ("FillPink", "pink"), ("FillYellow", "leche")]
    for i, (g, col) in enumerate(fills):
        jx = cx - 1.1 + (i % 3) * 1.1
        jy = -0.15 + (i // 3) * 0.6
        add(f"{P}_{g}", cyl("fill", 0.22, 0.45, (jx, jy, 2.93), 14), col)
        add(f"{P}_Lid", cyl("lid", 0.24, 0.08, (jx, jy, 3.2), 14), "gold")
    # hand-crank ice shaver with a block of ice
    sx = x0 + 1.55
    add(f"{P}_Pink", box("shaverBase", (0.9, 0.9, 0.25), (sx, 0.2, 2.8), 0.05), "pink")
    add(f"{P}_Steel", rod("shaverPost", (sx + 0.35, 0.55, 2.9), (sx + 0.35, 0.55, 4.5), 0.06, 8), "steel")
    add(f"{P}_Steel", rod("shaverArm", (sx + 0.35, 0.55, 4.45), (sx, 0.2, 4.45), 0.05, 6), "steel")
    add(f"{P}_Ice", box("ice", (0.6, 0.6, 0.7), (sx, 0.2, 3.85), 0.05), "ice")
    add(f"{P}_Steel", c.torus("crank", 0.3, 0.035, (sx, 0.2, 4.7), (0, 0, 0), 16, 4), "steel")
    add(f"{P}_Steel", rod("crankH", (sx + 0.3, 0.2, 4.7), (sx + 0.3, 0.2, 5.0), 0.04, 6), "steel")
    add(f"{P}_Pink", cyl("crankKnob", 0.07, 0.2, (sx + 0.3, 0.2, 5.1), 8), "pink")
    # two tall glasses of halo-halo on the front ledge
    for k, gx in enumerate((x0 + 0.95, x0 + 1.55)):
        gy = -0.85
        add(f"{P}_FillRed", cyl("l1", 0.2, 0.25, (gx, gy, 2.8), 12, 0.22), "bean")
        add(f"{P}_FillGreen", cyl("l2", 0.22, 0.2, (gx, gy, 3.02), 12, 0.24), "nata")
        add(f"{P}_Ice", cyl("l3", 0.24, 0.3, (gx, gy, 3.27), 12, 0.26), "ice")
        add(f"{P}_FillUbe", c.sphere("ube", 0.17, (gx, gy, 3.5), segments=10, rings=6), "ube")
        add(f"{P}_FillYellow", cyl("flan", 0.11, 0.08, (gx + 0.08, gy - 0.05, 3.62), 10), "leche")
        add(f"{P}_Steel", rod("spoon", (gx - 0.05, gy, 3.4), (gx - 0.15, gy + 0.05, 3.95), 0.02, 4), "steel")
    # canopy: striped roof on four thin posts, scalloped valance
    for sx in (-1, 1):
        for sy in (-1, 1):
            add(f"{P}_Frame", rod("cpost", (x0 + sx * (W / 2 - 0.1), sy * (D / 2 - 0.1), 2.65), (x0 + sx * (W / 2 - 0.1), sy * (D / 2 - 0.1), 6.0), 0.06, 8), "white")
    stripes = 9
    RW, RD = W + 0.8, D + 1.2
    for i in range(stripes):
        sw = RW / stripes
        sxp = x0 - RW / 2 + (i + 0.5) * sw
        g = f"{P}_Pink" if i % 2 == 0 else f"{P}_Frame"
        col = "pink" if i % 2 == 0 else "white"
        add(g, rot(box("roofStripe", (sw, RD, 0.1), (0, 0, 0)), rx=math.radians(8)), col).location = (sxp, 0, 6.15)
    for i in range(9):
        u = -RW / 2 + (i + 0.5) * RW / 9
        add(f"{P}_Pink" if i % 2 == 0 else f"{P}_Frame", c.sphere("scallop", 0.26, (x0 + u, -RD / 2 * math.cos(math.radians(8)) - 0.02, 6.15 - RD / 2 * math.sin(math.radians(8)) - 0.16),
                                                                  scale=(1, 0.22, 0.75), segments=10, rings=6), "pink" if i % 2 == 0 else "white")


def build_bananacue(x0):
    P = "BananaCue"
    W, D = 4.6, 2.4
    add(f"{P}_WoodDk", box("body", (W, D, 1.9), (x0, 0, 2.05), 0.06), "wooddk")
    for k in range(6):  # bamboo slat skin on the front and sides
        z = 1.25 + k * 0.32
        add(f"{P}_Bamboo", rot(cyl("slatF", 0.15, W + 0.1, (0, 0, 0), 10), ry=math.pi / 2), "bamboo").location = (x0, -D / 2 - 0.05, z)
        for sx in (-1, 1):
            add(f"{P}_Bamboo", rot(cyl("slatS", 0.15, D, (0, 0, 0), 10), rx=math.pi / 2), "bamboo").location = (x0 + sx * (W / 2 + 0.05), 0, z)
    add(f"{P}_WoodLt", box("top", (W + 0.3, D + 0.3, 0.14), (x0, 0, 3.07), 0.05), "woodlt")
    sign_board(P, 3.4, 0.8, (x0, -D / 2 - 0.27, 2.05), "sign", "Wood", "wood")
    for sx in (-1, 1):
        wheel(P, (x0 + sx * (W / 2 + 0.3), 0, 0.85), 0.85, "x", 8, "Tyre", "WheelWood", "Hub", "wood", "wooddk")
    # clay stove with embers under a wide caramel pan
    stove = [(0, 0), (0.75, 0), (0.85, 0.1), (0.8, 0.5), (0.9, 0.55), (0, 0.55)]
    add(f"{P}_Clay", lathe("stove", stove, (x0 - 0.95, 0, 3.14), 18), "clay")
    add(f"{P}_Glow", c.torus("embers", 0.62, 0.07, (x0 - 0.95, 0, 3.52), (0, 0, 0), 18, 5), "ember")
    pan = [(0, 0), (0.7, 0.02), (1.0, 0.18), (1.08, 0.28), (1.02, 0.28), (0.68, 0.1), (0, 0.08)]
    add(f"{P}_Iron", lathe("pan", pan, (x0 - 0.95, 0, 3.67), 24), "iron")
    add(f"{P}_Caramel", cyl("caramel", 0.95, 0.04, (x0 - 0.95, 0, 3.86), 24), "caramel")
    # skewers: two bananas each, some in the pan, a rack standing upright
    def banana_skewer(base, top, n=2):
        base, top = Vector(base), Vector(top)
        add(f"{P}_Bamboo", rod("stick", base, top, 0.02, 4), "bamboo")
        d = (top - base)
        for k in range(n):
            t = 0.35 + k * 0.32
            ctr = base + d * t
            side = d.cross(Vector((0, 0, 1)))
            if side.length < 0.01:
                side = Vector((1, 0, 0))
            side.normalize()
            pts = [tuple(ctr - d.normalized() * 0.18 + side * 0.04), tuple(ctr + side * 0.09), tuple(ctr + d.normalized() * 0.18 + side * 0.04)]
            add(f"{P}_Banana", c.tube("banana", pts, [0.7, 1.0, 0.7], 0.11, 8), "banana")
    for i in range(3):
        a = i * 2.1
        banana_skewer((x0 - 0.95 - 0.5 * math.cos(a), -0.5 * math.sin(a), 3.92), (x0 - 0.95 + 0.6 * math.cos(a), 0.6 * math.sin(a), 3.96))
    add(f"{P}_WoodLt", box("rack", (1.3, 0.5, 0.35), (x0 + 1.3, 0.2, 3.32), 0.04), "woodlt")
    for i in range(6):
        bx = x0 + 0.8 + i * 0.2
        lean = (i - 2.5) * 0.06
        banana_skewer((bx, 0.2, 3.45), (bx + lean, 0.2 + lean * 0.4, 4.6))
    add(f"{P}_Cup", cyl("plates", 0.35, 0.25, (x0 + 1.3, -0.7, 3.27), 16), "cup")
    # nipa thatch gable roof on four bamboo posts
    for sx in (-1, 1):
        for sy in (-1, 1):
            add(f"{P}_BambooDk", rod("post", (x0 + sx * (W / 2 - 0.15), sy * (D / 2 - 0.1), 3.1), (x0 + sx * (W / 2 - 0.15), sy * (D / 2 - 0.1), 6.2), 0.08, 8), "bamboodk")
    ridge, eave, half = 7.4, 6.15, 2.0
    a = math.atan2(ridge - eave, half)
    L = math.hypot(ridge - eave, half)
    for side in (-1, 1):
        for k, t in enumerate((0.45, 1.25, 2.05)):
            slab = box("thatch", (W + 1.0, 0.95, 0.2), (0, 0, 0), 0.06)
            rot(slab, rx=side * -a)
            slab.location = (x0, side * t * math.cos(a), ridge - t * math.sin(a) - 0.04 * k)
            add(f"{P}_Thatch", slab, "thatch")
    add(f"{P}_BambooDk", rot(cyl("ridge", 0.12, W + 1.1, (0, 0, 0), 10), ry=math.pi / 2), "bamboodk").location = (x0, 0, ridge + 0.05)


def build_barbecue(x0):
    P = "Barbecue"
    GW, GD = 4.2, 1.5
    gx = x0 + 0.6
    # skirt with the sign, then the grill trough on angle-iron legs
    add(f"{P}_Wood", box("skirt", (GW, 0.12, 1.7), (gx, -GD / 2, 1.35), 0.03), "wood")
    sign_board(P, 3.4, 0.8, (gx, -GD / 2 - 0.1, 1.45), "signteal", "Trim", "gold")
    for sx in (-1, 1):
        for sy in (-1, 1):
            add(f"{P}_Iron", box("leg", (0.12, 0.12, 2.6), (gx + sx * (GW / 2 - 0.1), sy * (GD / 2 - 0.1), 1.3)), "iron")
    add(f"{P}_Iron", box("trough", (GW, GD, 0.7), (gx, 0, 2.85), 0.04), "iron")
    add(f"{P}_Coal", box("coalbed", (GW - 0.3, GD - 0.3, 0.1), (gx, 0, 3.12)), "coal")
    for i in range(22):
        add(f"{P}_Coal", c.sphere("lump", random.uniform(0.1, 0.16), (gx + random.uniform(-1.9, 1.9), random.uniform(-0.55, 0.55), 3.2), segments=6, rings=4), "coal")
    for i in range(9):
        add(f"{P}_Glow", c.sphere("ember", random.uniform(0.08, 0.12), (gx + random.uniform(-1.8, 1.8), random.uniform(-0.5, 0.5), 3.24), segments=6, rings=4), "ember")
    for k in range(16):  # grate bars
        add(f"{P}_Steel", rod("bar", (gx - GW / 2 + 0.15 + k * (GW - 0.3) / 15, -GD / 2 + 0.05, 3.32), (gx - GW / 2 + 0.15 + k * (GW - 0.3) / 15, GD / 2 - 0.05, 3.32), 0.025, 4), "steel")
    # skewers across the grill: pork barbecue and curly isaw
    for i in range(9):
        sxp = gx - 1.75 + i * 0.42
        add(f"{P}_Bamboo", rod("stick", (sxp, -1.0, 3.42), (sxp, 0.75, 3.42), 0.02, 4), "bamboo")
        if i % 3 == 2:
            pts = [(sxp + 0.08 * math.sin(t * 2.5), -0.5 + t * 0.25, 3.45) for t in range(5)]
            add(f"{P}_Isaw", c.tube("isaw", pts, [1, 1, 1, 1, 1], 0.07, 8), "isaw")
        else:
            for k in range(4):
                m = box("meat", (0.2, 0.2, 0.16), (sxp, -0.55 + k * 0.28, 3.45), 0.05)
                rot(m, rz=random.uniform(-0.3, 0.3))
                m.location = (sxp, -0.55 + k * 0.28, 3.45)
                add(f"{P}_Meat", m, "meat")
    # prep table on the -X side with a basin, raw skewers and a woven fan
    tx = x0 - 2.3
    add(f"{P}_Wood", box("table", (1.3, 1.5, 0.12), (tx, 0, 2.6), 0.03), "wood")
    for sx in (-1, 1):
        for sy in (-1, 1):
            add(f"{P}_Wood", box("tleg", (0.1, 0.1, 2.55), (tx + sx * 0.55, sy * 0.65, 1.28)), "wood")
    basin = [(0, 0), (0.35, 0), (0.48, 0.25), (0.5, 0.28), (0, 0.1)]
    add(f"{P}_Basin", lathe("basin", basin, (tx, 0.2, 2.66), 18), "basin")
    for k in range(4):
        add(f"{P}_Meat", box("raw", (0.5, 0.12, 0.08), (tx, 0.15 + k * 0.05, 2.85 + k * 0.02), 0.03), "meat")
    fan = solid(c.sphere("fan", 0.35, (0, 0, 0), scale=(1, 1, 0.04), segments=14, rings=4), 0.02)
    rot(fan, rx=0.2)
    fan.location = (tx + 0.1, -0.45, 2.72)
    add(f"{P}_Woven", fan, "woven")
    add(f"{P}_Bamboo", rod("fanH", (tx + 0.1, -0.1, 2.7), (tx + 0.45, 0.3, 2.68), 0.03, 4), "bamboo")
    # corrugated tin roof on two back posts + two front posts
    for px in (x0 - 2.9, x0 + 2.6):
        add(f"{P}_Iron", rod("rpostB", (px, 0.85, 0), (px, 0.85, 6.55), 0.07, 8), "iron")
        add(f"{P}_Iron", rod("rpostF", (px, -0.85, 0), (px, -0.85, 6.05), 0.07, 8), "iron")
    nx = 64
    x_a, x_b = x0 - 3.3, x0 + 3.0
    y_a, y_b = -1.7, 1.4
    verts, faces = [], []
    for i in range(nx + 1):
        x = x_a + (x_b - x_a) * i / nx
        wave = 0.07 * math.sin(i * math.pi / 2)
        verts.append((x, y_a, 5.95 + wave))
        verts.append((x, y_b, 6.65 + wave))
    for i in range(nx):
        a, b = 2 * i, 2 * i + 2
        faces.append((a, b, b + 1, a + 1))
    add(f"{P}_Tin", solid(mesh_from("tin", verts, faces), 0.04), "tin")


def build_pandesal(x0):
    P = "Pandesal"
    bx = x0 - 1.0  # bread box centre; the bike front is at +X
    BW, BD = 3.4, 2.2
    add(f"{P}_Wood", box("box", (BW, BD, 1.7), (bx, 0, 2.35), 0.06), "wood")
    add(f"{P}_WoodLt", box("trimTop", (BW + 0.12, BD + 0.12, 0.12), (bx, 0, 3.2), 0.04), "woodlt")
    add(f"{P}_WoodLt", box("trimBot", (BW + 0.12, BD + 0.12, 0.12), (bx, 0, 1.5), 0.04), "woodlt")
    for sx in (-1, 1):
        add(f"{P}_WoodLt", box("corner", (0.14, 0.14, 1.7), (bx + sx * BW / 2, -BD / 2, 2.35), 0.03), "woodlt")
    sign_board(P, 3.0, 0.85, (bx, -BD / 2 - 0.08, 2.35), "sign", "Trim", "gold")
    # glass lid, slightly open, pandesal rows inside
    add(f"{P}_Kraft", box("tray", (BW - 0.3, BD - 0.3, 0.05), (bx, 0, 3.05)), "kraft")
    for i in range(7):
        for k in range(4):
            add(f"{P}_Bread", c.sphere("pan", 0.2, (bx - 1.3 + i * 0.43, -0.7 + k * 0.45, 3.17), scale=(1, 0.85, 0.6), segments=8, rings=5), "bread")
    lid = box("lid", (BW, BD, 0.06), (0, 0, 0), 0.01)
    rot(lid, rx=math.radians(-12))
    lid.location = (bx, 0.05, 3.5)
    add(f"{P}_Glass", lid, "glass")
    add(f"{P}_WoodLt", rod("lidStay", (bx + BW / 2 - 0.1, BD / 2 - 0.1, 3.25), (bx + BW / 2 - 0.1, BD / 2 - 0.1, 3.72), 0.03, 4), "woodlt")
    # paper bags (supot) stacked on a little side shelf at -X
    add(f"{P}_WoodLt", box("bagShelf", (0.7, 1.4, 0.08), (bx - BW / 2 - 0.35, 0, 2.6), 0.02), "woodlt")
    for k in range(3):
        add(f"{P}_Kraft", box("bag", (0.45, 0.32, 0.75), (bx - BW / 2 - 0.35, -0.4 + k * 0.4, 3.02), 0.03), "kraft")
    # rear wheels under the box (axle along Y), bike frame and front wheel at +X
    for sy in (-1, 1):
        wheel(P, (bx - 0.6, sy * (BD / 2 + 0.2), 0.72), 0.72, "y", 10)
    fx = x0 + 2.1
    wheel(P, (fx, 0, 1.0), 1.0, "y", 12)
    add(f"{P}_Paint", rod("down", (bx + BW / 2, 0, 1.7), (fx - 0.55, 0, 2.9), 0.07, 8), "red")
    add(f"{P}_Paint", rod("fork", (fx - 0.55, 0, 3.1), (fx, 0, 1.0), 0.06, 8), "red")
    add(f"{P}_Paint", rod("seatTube", (bx + BW / 2 + 0.15, 0, 1.6), (bx + BW / 2 + 0.05, 0, 3.15), 0.06, 8), "red")
    add(f"{P}_Rubber", box("saddle", (0.55, 0.28, 0.12), (bx + BW / 2 + 0.05, 0, 3.25), 0.05), "rubber")
    add(f"{P}_Steel", rod("bars", (fx - 0.65, -0.55, 3.35), (fx - 0.65, 0.55, 3.35), 0.04, 6), "steel")
    add(f"{P}_Steel", rod("stem", (fx - 0.55, 0, 3.1), (fx - 0.65, 0, 3.35), 0.04, 6), "steel")
    for sy in (-1, 1):
        add(f"{P}_Rubber", rod("grip", (fx - 0.65, sy * 0.4, 3.35), (fx - 0.65, sy * 0.58, 3.35), 0.06, 8), "rubber")
    add(f"{P}_Iron", c.torus("crank", 0.18, 0.04, (bx + BW / 2 + 0.25, 0, 1.0), (math.pi / 2, 0, 0), 12, 4), "iron")
    # the pandesal horn (bulb + brass flare) and a bell
    add(f"{P}_Rubber", c.sphere("bulb", 0.14, (fx - 0.65, -0.62, 3.5), segments=8, rings=6), "rubber")
    horn = rod("horn", (fx - 0.62, -0.62, 3.5), (fx - 0.1, -0.62, 3.62), 0.04, 12, 0.18)
    add(f"{P}_Brass", horn, "brass")
    add(f"{P}_Brass", c.sphere("bell", 0.1, (fx - 0.65, 0.45, 3.45), scale=(1, 1, 0.7), segments=10, rings=6), "brass")
    # front basket of turon
    add(f"{P}_Woven", box("basket", (0.75, 0.9, 0.45), (fx - 0.15, 0, 3.0), 0.05), "woven")
    for k in range(5):
        t = rot(cyl("turon", 0.08, 0.6, (0, 0, 0), 8), ry=math.pi / 2 - 0.2)
        t.location = (fx - 0.15, -0.32 + k * 0.16, 3.27 + (k % 2) * 0.05)
        add(f"{P}_Turon", t, "turon")


OFFSETS = [
    ("Fishball", build_fishball, 0),
    ("Taho", build_taho, 12),
    ("HaloHalo", build_halohalo, 24),
    ("BananaCue", build_bananacue, 36),
    ("Barbecue", build_barbecue, 48),
    ("Pandesal", build_pandesal, 60),
]
for piece, builder, x in OFFSETS:
    if want(piece):
        builder(x)

# ------------------------------------------------------------------------------------------------ join, colour, export
final = []
for group, objs in GROUPS.items():
    for o in objs:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        if o.type == "CURVE":
            bpy.ops.object.convert(target="MESH")
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
        o.select_set(False)
    obj = c.join(objs, group) if len(objs) > 1 else objs[0]
    smooth = not group.endswith(("_Sign",))
    c.finish(obj, group, COLOURS[group], smooth=smooth)
    if smooth and hasattr(obj.data, "set_sharp_from_angle"):
        obj.data.set_sharp_from_angle(angle=math.radians(40))
    final.append(obj)

print("TRIANGLES", c.triangle_count(final))
per_piece = {}
for o in final:
    per_piece.setdefault(o.name.split("_")[0], 0)
    per_piece[o.name.split("_")[0]] += c.triangle_count([o])
for k, v in per_piece.items():
    print(f"  {k:12s} {v:6d}")
for o in final:
    n = c.triangle_count([o])
    if n > 20000:
        print("  OVER 20k:", o.name, n)

os.makedirs(c.OUT_MODELS, exist_ok=True)
os.makedirs(c.OUT_PREVIEWS, exist_ok=True)
if not ONLY:
    c.export_glb(os.path.join(c.OUT_MODELS, "FoodCarts.glb"), final)
    print("EXPORTED", os.path.join(c.OUT_MODELS, "FoodCarts.glb"))

if os.environ.get("DF_NO_RENDER") != "1":
    def bounds(objs):
        lo = Vector((1e9, 1e9, 1e9))
        hi = -lo
        for o in objs:
            for corner in o.bound_box:
                w = o.matrix_world @ Vector(corner)
                lo = Vector(map(min, lo, w))
                hi = Vector(map(max, hi, w))
        return lo, hi

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_shadows = True
    scene.display.shading.show_cavity = True
    scene.render.resolution_x, scene.render.resolution_y = 700, 620
    world = bpy.data.worlds.new("W")
    world.color = (0.80, 0.86, 0.92)
    scene.world = world
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    for piece, _, _ in OFFSETS:
        if not want(piece):
            continue
        objs = [o for o in final if o.name.startswith(piece + "_")]
        for o in final:
            o.hide_render = o not in objs
        lo, hi = bounds(objs)
        ctr = (lo + hi) / 2
        size = max((hi - lo).length, 1.0)
        cam.location = ctr + Vector((size * 0.5, -size * 1.0, size * 0.35))
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(c.OUT_PREVIEWS, f"FoodCarts_{piece}.png")
        bpy.ops.render.render(write_still=True)
    print("PREVIEWS", c.OUT_PREVIEWS)
