"""Bayan Life park kit: the permanent park pieces + the Pasko season pack (Blender 5.x, headless). docs/21_NPC_Life_v2.md section 2.

Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/pasko_park.py
Writes assets/models/PaskoPark.glb and previews assets/previews/PaskoPark_<Piece>.png + PaskoPark_All.png (git-ignored).
Env: DF_NO_RENDER=1 skips the previews. DF_PIECES=Tree,Parol builds only those pieces (quick iteration; don't export that).

Scale: 1 unit = 1 stud, Z up, fronts face -Y, every piece stands on z = 0 centred at its own X offset (OFFSETS) so Studio can
split them. Every object is named <Piece>_<Group> (Tree_Needles, Kiosk_Roof...). One object per material. Studio groups by the
prefix into templates and sets Color/Material by the group name (tools/studio/BuildPaskoPark.luau). Groups ending in Glow become
Neon. Nothing here has textures on purpose: Roblox materials (Wood, Metal, Fabric, Grass...) tile on the box UVs, so there is
no texture memory cost on phones (docs/21 section 8).

Pieces
  BASE (all year): Bench, Kiosk, Arch, Board, Lamp, ShadeTree
  PASKO pack:      Tree, Parol, ParolSmall, Wreath, TreeLights, GiftS1, GiftS2, GiftS3, Poinsettia,
                   Bibingka, PutoBumbong, Tsokolate, Pamasko
"""

import math
import os
import random
import sys

import bmesh
import bpy
import mathutils

sys.path.insert(0, os.path.dirname(__file__))
import common as c  # noqa: E402

c.PALETTE.update({
    "needle": "1F5A3A", "needle2": "2C7048", "bark": "6B4A2E", "gold": "E3B23C", "red": "C8323C", "white": "FBF7EC",
    "stone": "E6DCC6", "wood": "8A5A36", "woodlt": "C99A62", "iron": "2A2E35", "roof": "B5523B", "cream": "F4EBD6",
    "glow": "FFE3A0", "leaf": "3F7F3A", "leaf2": "5E9C46", "berry": "D23A3A", "clay": "A85A3A", "banana": "4E8A3A",
    "cake": "E8C27A", "purple": "6B3A8A", "bamboo": "B89A5A", "brass": "C89A3C", "choco": "5A3322", "green": "2E7D4F",
    "paperred": "C8323C", "papergreen": "2E7D4F", "papergold": "E3B23C", "paperwhite": "F4F0E8", "paperblue": "3A6EA5",
    "bract": "D0283A", "pot": "8A3A2A", "sign": "F4EBD6",
})

ONLY = set(filter(None, os.environ.get("DF_PIECES", "").split(",")))
c.reset_scene()
random.seed(11)
GROUPS: dict[str, list] = {}
COLOURS: dict[str, str] = {}


def want(piece: str) -> bool:
    return not ONLY or piece in ONLY


def add(group: str, obj, colour: str):
    """Collect an object into <Piece>_<Group>; joined into one mesh at the end."""
    GROUPS.setdefault(group, []).append(obj)
    if COLOURS.get(group, colour) != colour:
        print("WARN colour clash in", group, COLOURS[group], "vs", colour)
    COLOURS.setdefault(group, colour)
    return obj


def rot(obj, rx=0.0, ry=0.0, rz=0.0):
    obj.rotation_euler = (rx, ry, rz)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    obj.select_set(False)
    return obj


def bevel_mod(obj, width=0.06, segments=2):
    m = obj.modifiers.new("Bevel", "BEVEL")
    m.width = width
    m.segments = segments
    m.limit_method = "ANGLE"
    return obj


def cyl(name, r, h, loc, verts=16, r2=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r if r2 is None else r2, depth=h, location=loc)
    o = bpy.context.active_object
    o.name = name
    return o


def mesh_from(name, verts, faces):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def polytube(name, points, bevel):
    """A tube through points with sharp corners (POLY spline): star outlines, frames."""
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = bevel
    curve.bevel_resolution = 1
    curve.use_fill_caps = True
    sp = curve.splines.new("POLY")
    sp.points.add(len(points) - 1)
    for i, p in enumerate(points):
        sp.points[i].co = (p[0], p[1], p[2], 1)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    obj = bpy.context.active_object
    obj.select_set(False)
    return obj


def star_prism(name, r_out, r_in, depth, points=5, loc=(0, 0, 0)):
    """A star standing up in the XZ plane (faces -Y), extruded along Y."""
    pts = []
    for i in range(points * 2):
        a = math.pi / 2 + i * math.pi / points
        r = r_out if i % 2 == 0 else r_in
        pts.append((math.cos(a) * r, math.sin(a) * r))
    n = len(pts)
    verts = [(x, -depth / 2, z) for x, z in pts] + [(x, depth / 2, z) for x, z in pts] + [(0, -depth / 2, 0), (0, depth / 2, 0)]
    faces = []
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, n + j, n + i))
        faces.append((2 * n, j, i))
        faces.append((2 * n + 1, n + i, n + j))
    o = mesh_from(name, verts, faces)
    o.location = loc
    return o


# ------------------------------------------------------------------------------------------------ BASE pieces
def build_bench(x0):
    """A park bench: wooden slats on curly cast-iron ends (front -Y). 6.4 long, seat top at z 1.75."""
    L = 6.4
    for i, (y, z, w) in enumerate([(-0.55, 1.62, 0.5), (-0.0, 1.66, 0.5), (0.55, 1.70, 0.5)]):
        add("Bench_Wood", bevel_mod(c.box(f"s{i}", (L, w, 0.16), (x0, y, z)), 0.04), "woodlt")
    for i, z in enumerate([2.35, 2.85, 3.3]):
        b = c.box(f"b{i}", (L, 0.14, 0.42), (x0, 0.98 + (z - 2.35) * 0.18, z))
        rot(b, rx=math.radians(-12))
        add("Bench_Wood", bevel_mod(b, 0.04), "woodlt")
    for sx in (-L / 2 + 0.45, L / 2 - 0.45):
        # an S-scroll side frame: front leg, seat rail, back rest, all one tapered iron tube
        pts = [(x0 + sx, -0.85, 0.0), (x0 + sx, -0.75, 0.8), (x0 + sx, -0.85, 1.5), (x0 + sx, 0.2, 1.52), (x0 + sx, 0.85, 1.5),
               (x0 + sx, 0.95, 2.4), (x0 + sx, 1.15, 3.5), (x0 + sx, 1.0, 3.75)]
        add("Bench_Iron", c.tube("fr", pts, [1, 1, 1, 1, 1, 1, 0.9, 0.7], bevel=0.11), "iron")
        add("Bench_Iron", c.tube("bl", [(x0 + sx, 0.85, 0.0), (x0 + sx, 0.7, 0.8), (x0 + sx, 0.55, 1.5)], [1, 1, 1], bevel=0.11), "iron")
        add("Bench_Iron", c.torus("sc", 0.32, 0.07, (x0 + sx, -0.55, 0.95), (0, math.pi / 2, 0), 14, 6), "iron")
        add("Bench_Iron", c.torus("sc2", 0.26, 0.06, (x0 + sx, 1.12, 3.45), (0, math.pi / 2, 0), 14, 6), "iron")
        add("Bench_Iron", cyl("ft", 0.2, 0.1, (x0 + sx, -0.85, 0.05), 10), "iron")
        add("Bench_Iron", cyl("ft", 0.2, 0.1, (x0 + sx, 0.85, 0.05), 10), "iron")


def build_kiosk(x0):
    """A market kiosk for the park islands: turned wood posts, a red clay roof with flared eaves, a scalloped cream valance,
    a front counter and a sign board (Studio puts a SurfaceGui on Kiosk_Sign). Footprint 7 x 5, ridge at z 9.2."""
    W, D = 7.0, 5.0
    for sx in (-W / 2 + 0.35, W / 2 - 0.35):
        for sy in (-D / 2 + 0.35, D / 2 - 0.35):
            prof = [(0.0, 0), (0.32, 0), (0.32, 0.3), (0.2, 0.45), (0.17, 2.6), (0.24, 2.8), (0.17, 3.0), (0.16, 6.0), (0.26, 6.2),
                    (0.22, 6.4), (0.0, 6.4)]
            p = c.lathe("post", prof, steps=12)
            p.location = (x0 + sx, sy, 0)
            add("Kiosk_Wood", p, "wood")
    # roof: a hipped pyramid with flared (curved) eaves
    rows, segs = 7, 4
    verts, faces = [], []
    ridge = 9.2
    eave_z = 6.4
    ov = 0.9  # overhang
    hw, hd = W / 2 + ov, D / 2 + ov
    ring = []
    for r in range(rows + 1):
        t = r / rows  # 0 = ridge, 1 = eave
        s = t ** 0.85
        z = ridge - (ridge - eave_z) * t ** 0.7 + 0.25 * max(0.0, t - 0.8) / 0.2  # flare up at the very edge
        x = 0.4 + (hw - 0.4) * s
        y = 0.2 + (hd - 0.2) * s
        ring.append([(x0 - x, -y, z), (x0 + x, -y, z), (x0 + x, y, z), (x0 - x, y, z)])
    # subdivide each ring edge into segs pieces for a smooth curve
    for r, corners in enumerate(ring):
        for k in range(4):
            a, b = mathutils.Vector(corners[k]), mathutils.Vector(corners[(k + 1) % 4])
            for s in range(segs):
                verts.append(tuple(a.lerp(b, s / segs)))
    per = 4 * segs
    for r in range(rows):
        for i in range(per):
            a = r * per + i
            b = r * per + (i + 1) % per
            faces.append((a, b, b + per, a + per))
    top = len(verts)
    verts.append((x0, 0, ridge + 0.05))
    for i in range(per):
        faces.append((top, (i + 1) % per, i))
    roof = mesh_from("roof", verts, faces)
    sol = roof.modifiers.new("Solid", "SOLIDIFY")
    sol.thickness = 0.25
    add("Kiosk_Roof", roof, "roof")
    add("Kiosk_Wood", cyl("finial", 0.16, 1.0, (x0, 0, ridge + 0.5), 8, 0.04), "wood")
    add("Kiosk_Trim", c.sphere("knob", 0.22, (x0, 0, ridge + 1.05), segments=10, rings=6), "gold")
    # scalloped valance under the eaves, all four sides
    for side in range(4):
        L = W if side % 2 == 0 else D
        n = int(L / 0.7)
        for i in range(n):
            u = -L / 2 + (i + 0.5) * (L / n)
            d = c.sphere("sc", 0.36, (0, 0, 0), scale=(1, 0.25, 0.7), segments=10, rings=6)
            if side == 0:
                d.location = (x0 + u, -D / 2 - 0.05, eave_z - 0.15)
            elif side == 2:
                d.location = (x0 + u, D / 2 + 0.05, eave_z - 0.15)
            else:
                rot(d, rz=math.pi / 2)
                d.location = (x0 + (W / 2 + 0.05) * (1 if side == 1 else -1), u, eave_z - 0.15)
            add("Kiosk_Valance", d, "cream")
        bar = c.box("vb", (L + 0.2, 0.16, 0.35), (0, 0, 0))
        if side % 2 == 1:
            rot(bar, rz=math.pi / 2)
        bar.location = (x0, (-1 if side == 0 else 1) * (D / 2 + 0.05), eave_z + 0.05) if side % 2 == 0 else (
            x0 + (W / 2 + 0.05) * (1 if side == 1 else -1), 0, eave_z + 0.05)
        add("Kiosk_Valance", bevel_mod(bar, 0.04), "cream")
    # counter (front, -Y) + side wings
    add("Kiosk_Counter", bevel_mod(c.box("cf", (W - 0.6, 0.35, 3.0), (x0, -D / 2 + 0.6, 1.5)), 0.05), "wood")
    for k in range(5):  # vertical board lines on the counter front
        add("Kiosk_Top", c.box("cl", (0.08, 0.06, 2.6), (x0 - W / 2 + 0.3 + (k + 1) * (W - 0.6) / 6, -D / 2 + 0.4, 1.5)), "woodlt")
    add("Kiosk_Top", bevel_mod(c.box("ct", (W - 0.2, 1.3, 0.2), (x0, -D / 2 + 0.75, 3.1)), 0.05), "woodlt")
    for sx in (-1, 1):
        add("Kiosk_Counter", bevel_mod(c.box("cw", (0.35, D - 1.6, 1.4), (x0 + sx * (W / 2 - 0.6), 0, 0.7)), 0.05), "wood")
    add("Kiosk_Counter", bevel_mod(c.box("back", (W - 0.6, 0.3, 2.4), (x0, D / 2 - 0.5, 1.2)), 0.05), "wood")
    # sign board hanging on the front eave
    add("Kiosk_Sign", bevel_mod(c.box("sign", (4.2, 0.18, 1.1), (x0, -D / 2 - 0.95, eave_z + 0.75)), 0.06), "sign")
    add("Kiosk_Trim", bevel_mod(c.box("signframe", (4.5, 0.14, 1.4), (x0, -D / 2 - 0.88, eave_z + 0.75)), 0.04), "gold")


def build_arch(x0):
    """A bridge gateway: two stone pillars and a cast-iron arch with scrolls and a hook in the middle for a parol (Arch_Hook
    marks the spot). Opening 10.6 wide (bridges are 10), apex z 12.5. Arch spans X, people walk through along Y."""
    span = 11.6
    for sx in (-1, 1):
        px = x0 + sx * span / 2
        add("Arch_Stone", bevel_mod(c.box("pb", (1.6, 1.6, 0.7), (px, 0, 0.35)), 0.08), "stone")
        add("Arch_Stone", bevel_mod(c.box("ps", (1.2, 1.2, 6.2), (px, 0, 3.8)), 0.08), "stone")
        add("Arch_Stone", bevel_mod(c.box("pc", (1.7, 1.7, 0.45), (px, 0, 7.1)), 0.08), "stone")
        add("Arch_Iron", c.sphere("ball", 0.45, (px, 0, 7.7), segments=12, rings=8), "iron")
        add("Arch_Gold", cyl("ring", 0.62, 0.12, (px, 0, 7.4), 16), "gold")
    pts, radii = [], []
    for i in range(17):
        a = math.pi * i / 16
        pts.append((x0 - math.cos(a) * span / 2, 0, 7.6 + math.sin(a) * 4.6))
        radii.append(1.0)
    add("Arch_Iron", c.tube("arch", pts, radii, bevel=0.16), "iron")
    pts2 = [(x0 - math.cos(math.pi * i / 16) * (span / 2 - 0.45), 0, 7.35 + math.sin(math.pi * i / 16) * 3.75) for i in range(17)]
    add("Arch_Iron", c.tube("arch2", pts2, [0.8] * 17, bevel=0.1), "iron")
    for i in (1, 2, 3, 5, 6, 7):  # little scrolls between the two arcs (the middle stays free for the hook)
        a = math.pi * i / 8
        cx, cz = x0 - math.cos(a) * (span / 2 - 0.45), 7.6 + math.sin(a) * 4.05
        add("Arch_Iron", c.torus("s", 0.32, 0.06, (cx, 0, cz), (math.pi / 2, 0, 0), 14, 6), "iron")
    add("Arch_Gold", c.sphere("top", 0.4, (x0, 0, 12.55), segments=12, rings=8), "gold")
    add("Arch_Iron", cyl("hook", 0.06, 0.6, (x0, 0, 10.8), 8), "iron")
    add("Arch_Hook", c.box("hook", (0.2, 0.2, 0.2), (x0, 0, 10.45)), "gold")


def build_board(x0):
    """The Chismis Board: a roofed wooden notice board (Board_Face gets the SurfaceGui, facing -Y). 7 wide, 7.6 tall."""
    for sx in (-3.2, 3.2):
        add("Board_Wood", bevel_mod(c.box("post", (0.45, 0.45, 7.3), (x0 + sx, 0, 3.65)), 0.05), "wood")
    add("Board_Wood", bevel_mod(c.box("back", (6.4, 0.3, 4.0), (x0, 0.05, 4.2)), 0.05), "wood")
    add("Board_Face", c.box("face", (5.8, 0.1, 3.5), (x0, -0.15, 4.2)), "cream")
    add("Board_Trim", bevel_mod(c.box("t1", (6.6, 0.3, 0.25), (x0, -0.1, 6.3)), 0.04), "gold")
    add("Board_Trim", bevel_mod(c.box("t2", (6.6, 0.3, 0.25), (x0, -0.1, 2.1)), 0.04), "gold")
    roof = c.box("roof", (7.8, 1.9, 0.22), (x0, -0.25, 7.3))
    rot(roof, rx=math.radians(-14))
    add("Board_Roof", bevel_mod(roof, 0.05), "roof")
    add("Board_Ledge", bevel_mod(c.box("shelf", (5.4, 0.7, 0.15), (x0, -0.35, 2.25)), 0.03), "woodlt")


def build_lamp(x0):
    """A cast-iron park lamp with two glass globes (Lamp_Glow -> Neon; one PointLight per lamp at most, see docs/21 s8)."""
    prof = [(0, 0), (0.6, 0), (0.6, 0.25), (0.42, 0.4), (0.3, 1.0), (0.22, 1.2), (0.16, 1.4), (0.14, 6.8), (0.22, 7.0), (0.12, 7.2),
            (0.0, 7.2)]
    add("Lamp_Iron", c.lathe("post", prof, steps=14), "iron")
    for sx in (-1, 1):
        pts = [(x0 + 0, 0, 6.6), (x0 + sx * 0.6, 0, 7.4), (x0 + sx * 1.3, 0, 7.5), (x0 + sx * 1.5, 0, 7.2)]
        add("Lamp_Iron", c.tube("arm", pts, [1, 1, 1, 1], bevel=0.07), "iron")
        add("Lamp_Glow", c.sphere("globe", 0.45, (x0 + sx * 1.5, 0, 6.75), segments=14, rings=10), "glow")
        add("Lamp_Iron", cyl("cap", 0.28, 0.18, (x0 + sx * 1.5, 0, 7.2), 12, 0.12), "iron")
    add("Lamp_Iron", c.sphere("top", 0.2, (x0, 0, 7.35), segments=10, rings=6), "iron")
    for o in GROUPS["Lamp_Iron"][:1]:
        o.location.x += x0


def build_shade_tree(x0):
    """A rounded tropical shade tree (acacia / narra feel): a forked trunk under a cloud of leaf clumps. ~15 tall."""
    add("ShadeTree_Bark", c.tube("trunk", [(x0, 0, 0), (x0 + 0.2, 0.1, 3), (x0 - 0.1, 0, 6), (x0, 0, 8)], [1.6, 1.15, 0.9, 0.7], bevel=0.55), "bark")
    for ang, lift in ((0.3, 8.6), (2.4, 9.2), (4.3, 8.8)):
        ex, ey = math.cos(ang) * 3.2, math.sin(ang) * 3.2
        add("ShadeTree_Bark", c.tube("br", [(x0, 0, 6), (x0 + ex * 0.5, ey * 0.5, lift - 1), (x0 + ex, ey, lift + 0.6)], [0.7, 0.5, 0.3], bevel=0.5), "bark")
    # an umbrella canopy: a wide flat ring of clumps on the branch tips, a second ring higher and inward, one cap on top
    rng = random.Random(9)
    blobs = []
    for k in range(9):
        a = k * 2 * math.pi / 9 + rng.uniform(-0.15, 0.15)
        blobs.append((math.cos(a) * 4.4, math.sin(a) * 4.4, 10.2 + rng.uniform(-0.3, 0.4), rng.uniform(1.8, 2.3)))
    for k in range(6):
        a = k * 2 * math.pi / 6 + 0.4
        blobs.append((math.cos(a) * 2.4, math.sin(a) * 2.4, 11.6 + rng.uniform(-0.2, 0.3), rng.uniform(2.0, 2.4)))
    blobs.append((0, 0, 12.6, 2.6))
    for i, (bx, by, bz, r) in enumerate(blobs):
        o = c.sphere("leaf", r, (x0 + bx, by, bz), scale=(1.15, 1.15, 0.62), segments=12, rings=8)
        me = o.data
        for v in me.vertices:  # lumpy, not a perfect ball
            n = v.co.normalized()
            v.co += n * (0.25 * math.sin(n.x * 7 + i) * math.cos(n.y * 6 + i * 2) + random.uniform(-0.08, 0.08))
        add("ShadeTree_Leaf" if i % 3 else "ShadeTree_Leaf2", o, "leaf" if i % 3 else "leaf2")


# ------------------------------------------------------------------------------------------------ PASKO pieces
TREE_TIERS = [  # (z of the rim, rim radius, tier height): from the bottom up; the Studio builder uses the same table for the bulbs
    (3.2, 9.0, 6.0), (7.4, 7.9, 5.6), (11.3, 6.8, 5.2), (15.0, 5.7, 4.8), (18.5, 4.6, 4.4), (21.8, 3.5, 4.0), (24.8, 2.4, 3.6),
]
TIPS = 14  # scallops per tier


def tier_mesh(name, z_rim, R, h, segs=56, rows=9, phase=0.0):
    """One drooping, scalloped branch tier: the top surface sweeps down from a small collar to a scalloped rim whose tips droop,
    then the underside tucks back in to the trunk."""
    top_r = R * 0.16
    verts, faces = [], []
    for r in range(rows + 1):
        v = r / rows
        for s in range(segs):
            th = 2 * math.pi * s / segs
            sc = math.cos(TIPS * th + phase)
            rad = top_r + (R - top_r) * v ** 0.85
            rad *= 1 + 0.15 * sc * v ** 2.5
            z = z_rim + h - h * v ** 0.8 - 0.9 * max(0.0, sc) * v ** 5 + 0.1 * math.sin(th * 5 + r) * v
            verts.append((math.cos(th) * rad, math.sin(th) * rad, z))
    under = [(0.9, 0.7), (0.62, 1.3), (0.3, 1.7)]  # (radius fraction, height above the rim)
    for k, (rf, dz) in enumerate(under):
        for s in range(segs):
            th = 2 * math.pi * s / segs
            sc = math.cos(TIPS * th + phase)
            rad = R * rf * (1 + 0.05 * sc)
            verts.append((math.cos(th) * rad, math.sin(th) * rad, z_rim - 0.3 + dz))
    total_rows = rows + 1 + len(under)
    for r in range(total_rows - 1):
        for s in range(segs):
            a = r * segs + s
            b = r * segs + (s + 1) % segs
            faces.append((a, a + segs, b + segs, b))
    top = len(verts)
    verts.append((0, 0, z_rim + h + 0.2))
    for s in range(segs):
        faces.append((top, s, (s + 1) % segs))
    return mesh_from(name, verts, faces)


def build_tree(x0):
    """The hero Christmas tree for the landmark (~28 tall + the parol). Planter, trunk, 7 tiers in two greens, a gold garland
    spiral, red / gold / white baubles on the scallop tips. The twinkle bulbs are Roblox Neon balls placed by the Studio builder."""
    prof = [(0, 0), (10.6, 0), (10.6, 0.5), (10.2, 0.7), (10.0, 1.9), (10.4, 2.1), (10.4, 2.4), (0, 2.4)]
    pl = c.lathe("planter", prof, steps=48)
    pl.location.x = x0
    add("Tree_Planter", pl, "stone")
    rim = c.torus("rim", 10.3, 0.22, (x0, 0, 2.3), major_seg=64, minor_seg=8)
    add("Tree_Gold", rim, "gold")
    add("Tree_Gold", c.torus("rim2", 10.5, 0.16, (x0, 0, 0.6), major_seg=64, minor_seg=6), "gold")
    add("Tree_Trunk", cyl("trunk", 1.3, 4.0, (x0, 0, 3.5), 14, 1.0), "bark")
    for i, (z, R, h) in enumerate(TREE_TIERS):
        t = tier_mesh("tier", z, R, h, phase=i * 0.7)
        t.location.x = x0
        add("Tree_Needles" if i % 2 == 0 else "Tree_Needles2", t, "needle" if i % 2 == 0 else "needle2")
    add("Tree_Needles2", c.lathe("tip", [(0, 27.5), (1.0, 27.5), (0.0, 31.0)], steps=16), "needle2")
    GROUPS["Tree_Needles2"][-1].location.x = x0
    # garland: a spiral that hugs the tiers, 3.5 turns
    pts, radii = [], []
    turns, n = 3.5, 70
    for i in range(n + 1):
        f = i / n
        z = 4.0 + f * 23.5
        # radius of the tree surface at height z (interpolate the tier rims), pushed a little outward
        R = 9.2 - f * 7.2
        a = f * turns * 2 * math.pi
        pts.append((x0 + math.cos(a) * R, math.sin(a) * R, z - 0.4 * math.sin(a * 2)))
        radii.append(1.0)
    add("Tree_Gold", c.tube("garland", pts, radii, bevel=0.22, resolution=8), "gold")
    # baubles on the scallop tips (alternating colours)
    cols = ["Tree_BaubleRed", "Tree_BaubleGold", "Tree_BaubleWhite"]
    hexes = ["red", "gold", "white"]
    k = 0
    for i, (z, R, h) in enumerate(TREE_TIERS):
        phase = i * 0.7
        for s in range(TIPS):
            if (s + i) % 2:
                continue
            th = (2 * math.pi * s - phase) / TIPS
            rr = R * 1.09 - 0.1
            size = 0.55 if R > 5 else 0.42
            b = c.sphere("b", size, (x0 + math.cos(th) * rr, math.sin(th) * rr, z - 0.75), segments=10, rings=7)
            add(cols[k % 3], b, hexes[k % 3])
            add("Tree_Gold", cyl("cap", size * 0.3, 0.25, (x0 + math.cos(th) * rr, math.sin(th) * rr, z - 0.75 + size), 6), "gold")
            k += 1


def build_parol(x0, scale=1.0, prefix="Parol"):
    """A parol (Filipino star lantern): a 5-point star of capiz panels (Glow) in a gold frame, inside a ring, with three
    tasselled tails. Faces -Y, centre at z = 2.2*scale above its base point (the hanging hook is at the top)."""
    s = scale
    cz = 3.4 * s
    add(prefix + "_Glow", star_prism("star", 2.2 * s, 0.95 * s, 0.6 * s, loc=(x0, 0, cz)), "glow")
    outline = []
    for i in range(11):
        a = math.pi / 2 + i * math.pi / 5
        r = 2.3 * s if i % 2 == 0 else 1.0 * s
        outline.append((x0 + math.cos(a) * r, -0.32 * s, cz + math.sin(a) * r))
    for side in (-0.32, 0.32):
        add(prefix + "_Frame", polytube("fr", [(p[0], side * s, p[2]) for p in outline], 0.11 * s), "gold")
    add(prefix + "_Frame", c.torus("ring", 2.75 * s, 0.13 * s, (x0, 0, cz), (math.pi / 2, 0, 0), 48, 6), "gold")
    for i in range(10):  # little rays between the star and the ring
        a = math.pi / 2 + math.pi / 5 + i * math.pi / 5 * (1 if i % 2 == 0 else 1)
        if i % 2:
            continue
        a = math.pi / 2 + math.pi / 5 + (i // 2) * 2 * math.pi / 5
        add(prefix + "_Glow", star_prism("ray", 0.45 * s, 0.18 * s, 0.3 * s, points=4,
                                         loc=(x0 + math.cos(a) * 2.05 * s, 0, cz + math.sin(a) * 2.05 * s)), "glow")
    add(prefix + "_Core", star_prism("core", 0.9 * s, 0.4 * s, 0.75 * s, loc=(x0, 0, cz)), "red")
    for i, (dx, L) in enumerate(((-0.8, 2.2), (0.0, 3.0), (0.8, 2.2))):
        top = (x0 + dx * s, 0, cz - 2.0 * s)
        pts = [top, (x0 + dx * 1.1 * s, 0, cz - 2.0 * s - L * 0.5 * s), (x0 + dx * 1.2 * s, 0, cz - 2.0 * s - L * s)]
        add(prefix + "_Tail", c.tube("tail", pts, [1, 0.9, 0.6], bevel=0.12 * s), "red")
        add(prefix + "_Tassel", c.sphere("tas", 0.26 * s, pts[-1], scale=(1, 1, 1.4), segments=8, rings=6), "gold")
    add(prefix + "_Frame", cyl("hook", 0.05 * s, 0.8 * s, (x0, 0, cz + 2.9 * s), 6), "gold")


def build_wreath(x0):
    """A lamp-post / arch wreath: leafy ring, red berries, a red bow. Faces -Y, 2.4 across, centre at z 1.4."""
    cz = 1.4
    add("Wreath_Leaf", c.torus("ring", 0.95, 0.3, (x0, 0, cz), (math.pi / 2, 0, 0), 28, 8), "leaf")
    for i in range(22):
        a = 2 * math.pi * i / 22
        o = c.sphere("l", 0.26, (x0 + math.cos(a) * 0.95, -0.12, cz + math.sin(a) * 0.95), scale=(1.4, 0.7, 0.8), segments=8, rings=5)
        rot(o, ry=a)
        o.location = (x0 + math.cos(a) * 0.95 + random.uniform(-0.1, 0.1), -0.15, cz + math.sin(a) * 0.95 + random.uniform(-0.1, 0.1))
        add("Wreath_Leaf2", o, "leaf2")
    for i in range(9):
        a = 2 * math.pi * i / 9 + 0.3
        add("Wreath_Berry", c.sphere("b", 0.11, (x0 + math.cos(a) * 1.05, -0.35, cz + math.sin(a) * 1.05), segments=8, rings=5), "berry")
    for sx in (-1, 1):
        lp = c.torus("loop", 0.28, 0.08, (x0 + sx * 0.3, -0.4, cz - 0.95), (math.pi / 2, 0, 0), 14, 6)
        lp.scale = (1.3, 1, 0.8)
        add("Wreath_Bow", lp, "red")
        add("Wreath_Bow", c.tube("tl", [(x0 + sx * 0.1, -0.4, cz - 1.0), (x0 + sx * 0.3, -0.4, cz - 1.5), (x0 + sx * 0.4, -0.42, cz - 1.9)],
                                 [1, 1, 0.7], bevel=0.07), "red")
    add("Wreath_Bow", c.sphere("knot", 0.13, (x0, -0.45, cz - 0.95), segments=8, rings=6), "red")


def build_tree_lights(x0):
    """Warm fairy-light strands that drape over a ShadeTree canopy (same X as the ShadeTree when placed). Glow -> Neon, one mesh."""
    random.seed(5)
    for k in range(5):
        a0 = k * 2 * math.pi / 5
        pts = []
        for i in range(9):
            f = i / 8
            a = a0 + f * 1.4
            r = 3.4 + 0.6 * math.sin(f * math.pi)
            pts.append((x0 + math.cos(a) * r, math.sin(a) * r, 13.6 - f * 4.2))
        for j in range(len(pts) - 1):
            p = mathutils.Vector(pts[j]).lerp(mathutils.Vector(pts[j + 1]), 0.5)
            add("TreeLights_Glow", c.sphere("bulb", 0.14, tuple(p), segments=6, rings=4), "glow")
            add("TreeLights_Glow", c.sphere("bulb", 0.14, pts[j], segments=6, rings=4), "glow")
        add("TreeLights_Wire", c.tube("w", pts, [1] * len(pts), bevel=0.03, resolution=6), "iron")


def gift(prefix, x, y, w, d, h, paper, ribbon, rz=0.0, z0=0.0):
    b = c.box("p", (w, d, h), (0, 0, h / 2))
    bevel_mod(b, 0.05)
    rot(b, rz=rz)
    b.location = (x, y, z0 + h / 2)
    add(f"{prefix}_Paper{paper.capitalize()}", b, "paper" + paper)
    for k in range(2):
        rb = c.box("r", (w + 0.04 if k == 0 else 0.22, d + 0.04 if k == 1 else 0.22, h + 0.04), (0, 0, h / 2))
        rot(rb, rz=rz)
        rb.location = (x, y, z0 + h / 2)
        add(f"{prefix}_Ribbon{ribbon.capitalize()}", rb, ribbon)
    for sx in (-1, 1):
        lp = c.torus("bow", 0.26 * min(w, 1.6), 0.08, (0, 0, 0), (math.pi / 2, 0.5 * sx, rz), 12, 6)
        lp.location = (x + sx * 0.22 * math.cos(rz), y + sx * 0.22 * math.sin(rz), z0 + h + 0.18)
        add(f"{prefix}_Ribbon{ribbon.capitalize()}", lp, ribbon)


def build_gifts(x0):
    """The donation gift pile around the tree planter: three cumulative stages (S1 small, S2 adds, S3 adds). Placed by Studio in
    a ring round the planter; each stage is centred on its own X."""
    r = random.Random(3)
    papers = ["red", "green", "gold", "white", "blue"]
    for stage, (n, xo) in enumerate(((6, 0), (8, 14), (10, 28)), start=1):
        for i in range(n):
            w = r.uniform(1.0, 2.0)
            gift(f"GiftS{stage}", x0 + xo + r.uniform(-4, 4), r.uniform(-1.6, 1.6), w, r.uniform(1.0, 1.8), r.uniform(0.8, 1.8),
                 papers[(i + stage) % len(papers)], "gold" if i % 2 else "red", rz=r.uniform(-0.6, 0.6))


def build_poinsettia(x0):
    """A potted poinsettia (red star bracts over green leaves). ~2.2 tall."""
    add("Poinsettia_Pot", c.lathe("pot", [(0, 0), (0.55, 0), (0.75, 0.9), (0.82, 0.95), (0.82, 1.05), (0, 1.05)], steps=16), "pot")
    GROUPS["Poinsettia_Pot"][-1].location.x = x0
    for layer, (z, n, ln, col, grp) in enumerate(((1.25, 7, 0.75, "leaf", "Poinsettia_Leaf"), (1.5, 6, 0.6, "bract", "Poinsettia_Bract"),
                                                  (1.65, 5, 0.42, "bract", "Poinsettia_Bract"))):
        for i in range(n):
            a = 2 * math.pi * i / n + layer * 0.4
            o = c.sphere("lf", ln, (0, 0, 0), scale=(1, 0.38, 0.12), segments=8, rings=5)
            rot(o, ry=-0.35, rz=a)
            o.location = (x0 + math.cos(a) * ln * 0.8, math.sin(a) * ln * 0.8, z)
            add(grp, o, col)
    add("Poinsettia_Centre", c.sphere("c", 0.12, (x0, 0, 1.75), segments=8, rings=5), "gold")


def build_bibingka(x0):
    """Bibingka stall goods: a clay pot oven with glowing coals on a stand, banana-leaf lined rice cakes stacked beside it."""
    add("Bibingka_Clay", c.lathe("pot", [(0, 0), (0.6, 0), (0.8, 0.5), (0.85, 0.6), (0.7, 0.65), (0, 0.65)], steps=16), "clay")
    GROUPS["Bibingka_Clay"][-1].location = (x0 - 0.8, 0, 0)
    add("Bibingka_Glow", c.sphere("coal", 0.55, (x0 - 0.8, 0, 0.62), scale=(1, 1, 0.25), segments=10, rings=5), "glow")
    for i in range(4):
        z = 0.08 + i * 0.22
        add("Bibingka_Leaf", cyl("leaf", 0.55, 0.06, (x0 + 0.7, 0.1 * (i % 2), z), 14), "banana")
        add("Bibingka_Cake", cyl("cake", 0.47, 0.15, (x0 + 0.7, 0.1 * (i % 2), z + 0.1), 14), "cake")


def build_puto_bumbong(x0):
    """Puto bumbong goods: a brass steamer with bamboo tubes, and purple rice logs on banana leaves."""
    add("PutoBumbong_Brass", c.lathe("st", [(0, 0), (0.7, 0), (0.7, 0.8), (0.55, 0.9), (0, 0.9)], steps=16), "brass")
    GROUPS["PutoBumbong_Brass"][-1].location = (x0 - 0.7, 0, 0)
    for i in range(5):
        a = 2 * math.pi * i / 5
        add("PutoBumbong_Bamboo", cyl("tube", 0.1, 1.1, (x0 - 0.7 + math.cos(a) * 0.32, math.sin(a) * 0.32, 1.4), 8), "bamboo")
    add("PutoBumbong_Leaf", bevel_mod(c.box("leaf", (1.5, 1.0, 0.05), (x0 + 0.8, 0, 0.05)), 0.02), "banana")
    for i in range(4):
        o = cyl("log", 0.12, 1.1, (0, 0, 0), 8)
        rot(o, ry=math.pi / 2)
        o.location = (x0 + 0.8, -0.35 + i * 0.24, 0.18)
        add("PutoBumbong_Purple", o, "purple")


def build_tsokolate(x0):
    """Tsokolate goods: a brass chocolate pot (tsokolatera) with a wooden batidor whisk and a row of cups."""
    add("Tsokolate_Brass", c.lathe("pot", [(0, 0), (0.4, 0), (0.55, 0.5), (0.4, 1.0), (0.3, 1.05), (0, 1.05)], steps=16), "brass")
    GROUPS["Tsokolate_Brass"][-1].location = (x0 - 0.8, 0, 0)
    add("Tsokolate_Wood", cyl("batidor", 0.05, 1.4, (x0 - 0.8, 0, 1.5), 6), "wood")
    add("Tsokolate_Wood", c.sphere("bt", 0.14, (x0 - 0.8, 0, 2.2), segments=8, rings=5), "wood")
    for i in range(3):
        cx = x0 + 0.3 + i * 0.45
        add("Tsokolate_Cup", c.lathe("cup", [(0, 0), (0.15, 0), (0.19, 0.3), (0, 0.3)], steps=12), "white")
        GROUPS["Tsokolate_Cup"][-1].location = (cx, 0, 0)
        add("Tsokolate_Choco", cyl("ch", 0.17, 0.03, (cx, 0, 0.27), 12), "choco")


def build_pamasko(x0):
    """The Pamasko donation chest for the park booth: a wooden chest with gold bands, a slot on top, a red bow."""
    add("Pamasko_Wood", bevel_mod(c.box("chest", (2.2, 1.4, 1.3), (x0, 0, 0.65)), 0.08), "wood")
    lid = c.box("lid", (2.25, 1.45, 0.45), (x0, 0, 1.5))
    add("Pamasko_Wood", bevel_mod(lid, 0.15, 3), "wood")
    for sx in (-0.7, 0.7):
        add("Pamasko_Gold", c.box("band", (0.16, 1.5, 1.8), (x0 + sx, 0, 0.9)), "gold")
    add("Pamasko_Gold", bevel_mod(c.box("plate", (0.6, 0.05, 0.4), (x0, -0.73, 0.9)), 0.03), "gold")
    add("Pamasko_Slot", c.box("slot", (0.9, 0.18, 0.05), (x0, 0, 1.74)), "iron")
    for sx in (-1, 1):
        lp = c.torus("bow", 0.26, 0.08, (x0 + sx * 0.28, 0, 1.95), (math.pi / 2, 0, sx * 0.5), 12, 6)
        add("Pamasko_Bow", lp, "red")


OFFSETS = [  # (piece, builder, x offset)
    ("Bench", build_bench, 0), ("Kiosk", build_kiosk, 12), ("Arch", build_arch, 28), ("Board", build_board, 46), ("Lamp", build_lamp, 58),
    ("ShadeTree", build_shade_tree, 70), ("Tree", build_tree, 95), ("Parol", lambda x: build_parol(x, 1.0, "Parol"), 120),
    ("ParolSmall", lambda x: build_parol(x, 0.42, "ParolSmall"), 130), ("Wreath", build_wreath, 136),
    ("TreeLights", build_tree_lights, 145), ("Gifts", build_gifts, 160), ("Poinsettia", build_poinsettia, 205),
    ("Bibingka", build_bibingka, 212), ("PutoBumbong", build_puto_bumbong, 218), ("Tsokolate", build_tsokolate, 224),
    ("Pamasko", build_pamasko, 230),
]

for piece, fn, x in OFFSETS:
    if want(piece):
        fn(x)

# ------------------------------------------------------------------------------------------------ join, colour, export
final = []
for group, objs in GROUPS.items():
    for o in objs:  # bake every modifier / curve first
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            o.select_set(True)
            bpy.ops.object.modifier_apply(modifier=m.name)
            o.select_set(False)
    obj = c.join(objs, group) if len(objs) > 1 else objs[0]
    smooth = not group.endswith(("_Sign", "_Face", "_Slot"))
    c.finish(obj, group, COLOURS[group], smooth=smooth)
    if smooth:
        obj.data.set_sharp_from_angle(angle=math.radians(40)) if hasattr(obj.data, "set_sharp_from_angle") else None
    final.append(obj)

tris = c.triangle_count(final)
print("TRIANGLES", tris)
for o in sorted(final, key=lambda o: o.name):
    n = c.triangle_count([o])
    print(f"  {o.name:28s} {n:6d}" + ("   <-- OVER 20k" if n > 20000 else ""))

os.makedirs(c.OUT_MODELS, exist_ok=True)
os.makedirs(c.OUT_PREVIEWS, exist_ok=True)
if not ONLY:
    c.export_glb(os.path.join(c.OUT_MODELS, "PaskoPark.glb"), final)
    print("EXPORTED", os.path.join(c.OUT_MODELS, "PaskoPark.glb"))

if os.environ.get("DF_NO_RENDER") != "1":
    # one Workbench preview per piece (others hidden), framed on the piece's bounds
    def bounds(objs):
        lo = mathutils.Vector((1e9, 1e9, 1e9))
        hi = -lo
        for o in objs:
            for corner in o.bound_box:
                w = o.matrix_world @ mathutils.Vector(corner)
                lo = mathutils.Vector(map(min, lo, w))
                hi = mathutils.Vector(map(max, hi, w))
        return lo, hi

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_shadows = True
    scene.display.shading.show_cavity = True
    scene.render.resolution_x, scene.render.resolution_y = 900, 760
    world = bpy.data.worlds.new("W")
    world.color = (0.80, 0.86, 0.92)
    scene.world = world
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    for piece, _, _ in OFFSETS:
        if not want(piece):
            continue
        prefixes = ("GiftS",) if piece == "Gifts" else (piece + "_",)
        objs = [o for o in final if o.name.startswith(prefixes)]
        if not objs:
            continue
        for o in final:
            o.hide_render = o not in objs
        lo, hi = bounds(objs)
        ctr = (lo + hi) / 2
        size = max((hi - lo).length, 1.0)
        cam.location = ctr + mathutils.Vector((size * 0.55, -size * 1.05, size * 0.45))
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(c.OUT_PREVIEWS, f"PaskoPark_{piece}.png")
        bpy.ops.render.render(write_still=True)
    print("PREVIEWS", c.OUT_PREVIEWS)
