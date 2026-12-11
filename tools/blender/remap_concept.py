"""Dusty Finds: REMAP CONCEPT v2 render (not a game asset; nothing is exported to Roblox).

Purpose: let the team SEE the proposed map remodel before any Studio change (docs/20, docs/29, docs/30). Shows: the real
canal/river/bridge network (measured), plaza "Terrace", "Grand Loop" jeepney road with 8 stops, east Overpass, pocket plazas
with a landmark per plot, district looks, interaction points, and prints walk-time numbers per plot.
Owner: Dev 1 (Ace) + Claude. Depends on: Blender 5.x only.

Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/remap_concept.py
Env:  DF_SHOTS=aerial,aerial_nw,top,plaza_air,street,bridge,overpass,deck   DF_RES=1500   DF_SAMPLES=48   DF_NO_RENDER=1
Out:  assets/previews/remap_<shot>.png (git-ignored) and the metrics table on stdout.

Coordinates: 1 unit = 1 stud. Blender X = Roblox X, Blender Y = -Roblox Z (north is +Y, picture not mirrored), Z = height
above street. MEASURED in Studio 2026-12-10/11: plot boxes, plaza drum, canal centre line (CurrentZone parts), 8 bridge decks,
west canal (X -272), basin, TownPoints vendors, jeepney terminal. EVERYTHING ELSE IS A PROPOSAL (houses, stops, avenues).
"""

import math
import os
import random

import bpy
import mathutils

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "previews")
os.makedirs(OUT, exist_ok=True)
random.seed(11)
bpy.ops.wm.read_factory_settings(use_empty=True)  # must run BEFORE materials are created

# ------------------------------------------------------------------ helpers
_mats = {}


def mat(hexcol, rough=0.85, emit=0.0):
    key = (hexcol, rough, emit)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new("m" + hexcol)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    r, g, bl = (int(hexcol[i : i + 2], 16) / 255 for i in (0, 2, 4))
    lin = lambda c: c ** 2.2
    b.inputs["Base Color"].default_value = (lin(r), lin(g), lin(bl), 1)
    b.inputs["Roughness"].default_value = rough
    if emit > 0:
        b.inputs["Emission Color"].default_value = (lin(r), lin(g), lin(bl), 1)
        b.inputs["Emission Strength"].default_value = emit
    _mats[key] = m
    return m


def _fin(o, m, name):
    o.name = name
    o.data.materials.append(m)
    return o


def box(name, size, loc, m, rotz=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.active_object
    o.scale = size
    o.rotation_euler = (0, 0, rotz)
    return _fin(o, m, name)


def cyl(name, r, h, loc, m, verts=24):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=h, vertices=verts, location=loc)
    return _fin(bpy.context.active_object, m, name)


def sph(name, r, loc, m, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=14, ring_count=8, location=loc)
    o = bpy.context.active_object
    o.scale = scale
    return _fin(o, m, name)


def pyramid(name, w, d, h, loc, m, rotz=0.0):
    # bake the 45 deg turn into the mesh first so the square base lines up with the axes, then scale
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.7071, radius2=0, depth=1, location=loc, rotation=(0, 0, math.pi / 4))
    o = bpy.context.active_object
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    o.scale = (w, d, h)
    o.rotation_euler = (0, 0, rotz)
    return _fin(o, m, name)


def tilted_box(name, size, loc, m, rotz, tilt):
    """Box whose long X axis runs along heading rotz and slopes DOWN along +X by `tilt` radians."""
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.active_object
    o.matrix_world = (
        mathutils.Matrix.Translation(loc)
        @ mathutils.Matrix.Rotation(rotz, 4, "Z")
        @ mathutils.Matrix.Rotation(tilt, 4, "Y")
        @ mathutils.Matrix.Diagonal((size[0], size[1], size[2], 1))
    )
    return _fin(o, m, name)


def R(x, z):  # Roblox (x, z) -> Blender (x, y)
    return (x, -z)


def strip(name, p0, p1, width, z, h, m, along_extra=0.0):
    """Flat box along the line p0->p1 (Blender x,y)."""
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    ln = math.hypot(dx, dy) + along_extra
    return box(name, (ln, width, h), ((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, z), m, math.atan2(dy, dx))


def path(name, pts, width, z, h, m):
    for a, b in zip(pts[:-1], pts[1:]):
        strip(name, a, b, width, z, h, m, along_extra=width * 0.5)


def dist_seg(px, py, a, b):
    ax, ay, bx, by = a[0], a[1], b[0], b[1]
    dx, dy = bx - ax, by - ay
    t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy + 1e-9)))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def dist_poly(px, py, pts):
    return min(dist_seg(px, py, a, b) for a, b in zip(pts[:-1], pts[1:]))


# ------------------------------------------------------------------ palette
C_SLAB = mat("E2C99B", 0.95)
C_WATER = mat("2FA3AE", 0.1)
C_WATER_D = mat("1F7F8C", 0.1)
C_CREAM = mat("F2E6CC")
C_STONE = mat("D2B88C", 0.95)
C_DARK = mat("3A2A22")
C_ROOF_A = mat("B5452E")
C_ROOF_B = mat("8A3324")
C_TEAL = mat("1F9E92")
C_CORAL = mat("FF6A4D")
C_YELLOW = mat("F2B93B")
C_GREEN = mat("5C8A3A")
C_PINK = mat("E86A92")
C_LANTERN = mat("FFC766", 0.4, emit=6.0)
C_ASPHALT = mat("45474D", 0.9)
C_WALK = mat("C4B8A0", 0.9)
C_CONCRETE = mat("CFCBC2", 0.9)
C_WOOD = mat("8A5A36")
C_GRASS = mat("86A85A", 0.95)
AWN = [C_TEAL, C_CORAL, C_YELLOW, C_PINK]
DIST = {  # district look: (wall colours, roof colours)
    "north": ([mat(h) for h in ("EAF2F5", "CFE6EE", "F3EBD8")], [mat("2D78A8"), mat("3F95B8"), mat("1F5F86")]),  # fishing village: blue
    "east": ([mat(h) for h in ("F4D9B8", "EFC9A0", "F6E7D0", "E9B98F")], [mat("5B6770"), mat("7A4A2E"), mat("A33C2A")]),  # city side
    "west": ([mat(h) for h in ("EAF1D8", "F3E4B8", "DDEBC8")], [mat("4E8A4B"), mat("6B9B3C"), mat("2F7F7A")]),  # gardens
    "south": ([mat(h) for h in ("EBD5A8", "E2C28A", "D9B98C")], [mat("8A5A36"), mat("A8602F"), mat("5A4A3E")]),  # salvage yard
    "mid": ([mat(h) for h in ("F2E6CC", "F3C9A5", "BFD9B5", "E9C46A")], [C_ROOF_A, C_ROOF_B, mat("2F7F7A")]),  # fiesta plaza
}

PC = mathutils.Vector((-80.0, 0.0))  # plaza centre (measured)
PR = 75.0  # drum radius (measured ~73-80)
PH = 9.5  # drum height above street (measured 18 - 8.5)


def polar(r, a, c=PC):
    return (c.x + r * math.cos(a), c.y + r * math.sin(a))


def district(x, y):
    if math.hypot(x - PC.x, y - PC.y) < 190:
        return "mid"
    if y > 150:
        return "north"
    if x > 110:
        return "east"
    if x < -170:
        return "west"
    if y < -150:
        return "south"
    return "mid"


# ------------------------------------------------------------------ measured water network
RIVER_R = [(332, 16), (254, 15), (174, 15), (144, 14), (111, 11), (80, 6), (57, -3), (42, -14), (31, -32), (21, -56), (16, -85),
           (14, -107), (14, -131), (15, -159), (16, -175), (14, -194), (6, -216), (-3, -233), (-35, -225), (-79, -196),
           (-120, -171), (-160, -156), (-211, -149), (-269, -147)]
RIVER = [R(*p) for p in RIVER_R]
WESTC = [R(-272, -342), R(-272, 288)]
BRANCH = [R(254, 8), R(254, 93)]
BASIN = (R(-10, -251), 36, 26)
# bridge decks (Roblox x, z, long axis): X means the 15-wide deck runs along X, Z means the 19-long deck runs along Z
BRIDGES = [(38, -20, "X"), (20, -59, "X"), (16, -171, "X"), (-137, -163, "Z"), (-67, -204, "Z"), (-272, 100, "X"), (-272, -39, "X"), (-272, -204, "X")]
CANALS = [RIVER, WESTC, BRANCH]
CW = 13.0  # canal water width

# ------------------------------------------------------------------ ground + sea + seawall
box("Water", (4000, 4000, 1), (0, 50, -8), C_WATER)
box("Slab", (660, 700, 6), (0, 50, -3), C_SLAB)
# seawall promenade around the whole island with piers (the slab edge is no longer a hard cut)
for nm, size, loc in (("SeawallN", (660, 8, 1.4), (0, 395, 0.7)), ("SeawallS", (660, 8, 1.4), (0, -295, 0.7)),
                      ("SeawallW", (8, 700, 1.4), (-326, 50, 0.7)), ("SeawallE", (8, 700, 1.4), (326, 50, 0.7))):
    box(nm, size, loc, C_CONCRETE)
PIERS = [(-120, 399, 90), (40, 399, 90), (160, 399, 90), (326, -120, 0), (-326, 180, 180), (-200, -299, 270), (120, -299, 270)]
for px, py, ang in PIERS:
    a = math.radians(ang)
    ex, ey = px + math.cos(a) * 26, py + math.sin(a) * 26
    box("Pier", (52 if ang in (0, 180) else 7, 52 if ang in (90, 270) else 7, 0.8), (ex, ey, 0.6), C_WOOD)
    sph("PierLamp", 0.7, (ex + math.cos(a) * 24, ey + math.sin(a) * 24, 4.2), C_LANTERN)
    box("PierBoat", (6, 14, 2.2), (ex + math.sin(a) * 6, ey - math.cos(a) * 6, 0.8), AWN[int(px) % 4], a)

# ------------------------------------------------------------------ canals + banks + bridges
for pts in CANALS:
    w = 14.0 if pts is WESTC else (12.0 if pts is BRANCH else CW)
    for a, b in zip(pts[:-1], pts[1:]):
        strip("CanalWater", a, b, w, 0.12, 0.3, C_WATER_D, along_extra=w * 0.6)
        dx, dy = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dy)
        nx, ny = -dy / ln, dx / ln
        for s in (-1, 1):
            o0 = (a[0] + nx * s * (w / 2 + 1.4), a[1] + ny * s * (w / 2 + 1.4))
            o1 = (b[0] + nx * s * (w / 2 + 1.4), b[1] + ny * s * (w / 2 + 1.4))
            strip("CanalBank", o0, o1, 2.6, 0.55, 1.1, C_CREAM, along_extra=1.5)
bx_, by_ = BASIN[0]
box("BasinWater", (BASIN[1], BASIN[2], 0.3), (bx_, by_, 0.12), C_WATER_D)
for s in (-1, 1):
    box("BasinBank", (BASIN[1] + 6, 2.6, 1.1), (bx_, by_ + s * (BASIN[2] / 2 + 1.5), 0.55), C_CREAM)
    box("BasinBank", (2.6, BASIN[2] + 6, 1.1), (bx_ + s * (BASIN[1] / 2 + 1.5), by_, 0.55), C_CREAM)
for pts in (RIVER, WESTC):  # canal boats
    total = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(pts[:-1], pts[1:]))
    t, k = 40.0, 0
    while t < total - 30:
        acc = 0.0
        for a, b in zip(pts[:-1], pts[1:]):
            seg_l = math.hypot(b[0] - a[0], b[1] - a[1])
            if acc + seg_l >= t:
                f = (t - acc) / seg_l
                bxx, byy = a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f
                ang = math.atan2(b[1] - a[1], b[0] - a[0])
                box("Boat", (11, 3.6, 1.6), (bxx, byy, 0.9), AWN[k % 4], ang)
                box("BoatCabin", (4, 3.2, 2.2), (bxx, byy, 2.4), C_CREAM, ang)
                sph("BoatLamp", 0.5, (bxx, byy, 3.9), C_LANTERN)
                break
            acc += seg_l
        t += 95.0
        k += 1
for bx0, bz0, ax in BRIDGES:
    x, y = R(bx0, bz0)
    size = (15, 9, 1.0) if ax == "X" else (9, 19, 1.0)
    box("BridgeDeck", size, (x, y, 3.2), C_WALK)
    for s in (-1, 1):
        if ax == "X":
            box("BridgeRail", (15, 0.5, 1.4), (x, y + s * 4.2, 4.4), C_CREAM)
        else:
            box("BridgeRail", (0.5, 19, 1.4), (x + s * 4.2, y, 4.4), C_CREAM)
    sph("BridgeLantern", 0.7, (x + (7 if ax == "X" else 4.2), y + (4.2 if ax == "X" else 8), 5.8), C_LANTERN)
    sph("BridgeLantern", 0.7, (x - (7 if ax == "X" else 4.2), y - (4.2 if ax == "X" else 8), 5.8), C_LANTERN)

# ------------------------------------------------------------------ Plaza drum + Terrace
cyl("PlazaDrum", PR, PH, (PC.x, PC.y, PH / 2), C_CREAM, 96)
cyl("PlazaTop", PR - 1.5, 0.3, (PC.x, PC.y, PH + 0.1), C_STONE, 96)
cyl("FountainBase", 14, 2.2, (PC.x, PC.y, PH + 1.1), C_CREAM, 48)
cyl("FountainWater", 12.5, 0.6, (PC.x, PC.y, PH + 2.2), C_WATER, 48)
cyl("FountainColumn", 2.2, 9, (PC.x, PC.y, PH + 6), C_CREAM, 24)
cyl("FountainBowl", 6, 1.2, (PC.x, PC.y, PH + 10), C_CREAM, 32)
cyl("Tree", 1.3, 12, (PC.x + 34, PC.y + 8, PH + 6), C_WOOD, 12)
for k, (rr, hh) in enumerate(((9, 7), (7, 9), (5, 11))):
    bpy.ops.mesh.primitive_cone_add(radius1=rr, radius2=0.5, depth=hh, location=(PC.x + 34, PC.y + 8, PH + 10 + k * 5))
    _fin(bpy.context.active_object, C_GREEN, "TreeCone")
box("DomedHall", (46, 22, 16), (PC.x, PC.y + 48, PH + 8), C_CREAM)
sph("Dome", 11, (PC.x, PC.y + 48, PH + 16), mat("3E8E6A", 0.5), (1, 1, 0.8))
for k in range(10):  # the market comes UP onto the terrace: carts + umbrellas
    a = 2 * math.pi * k / 10 + 0.3
    cx, cy = polar(48, a)
    box("PlazaCart", (5, 3, 3), (cx, cy, PH + 1.8), AWN[k % 4], a)
    cyl("CartUmbrella", 3.2, 0.3, (cx, cy, PH + 5.2), AWN[(k + 1) % 4], 12)

STAIRS = [math.radians(a) for a in (20, 80, 150, 225, 280, 335)]
RAMPS = [0.0, math.pi]
GAP = math.radians(11)


def near(a, lst, tol):
    for b in lst:
        if abs((a - b + math.pi) % (2 * math.pi) - math.pi) < tol:
            return True
    return False


NSEG = 30
seg = 2 * math.pi * PR / NSEG
for i in range(NSEG):
    a = 2 * math.pi * (i + 0.5) / NSEG
    if near(a, STAIRS, GAP) or near(a, RAMPS, math.radians(8)):
        continue
    rz = a + math.pi / 2
    box("ArcadePier", (seg * 0.28, 3.0, PH), (*polar(PR + 1.5, a), PH / 2), C_CREAM, rz)
    box("ArchOpening", (seg * 0.55, 3.2, 6.2), (*polar(PR + 1.0, a), 3.3), C_DARK, rz)
    box("ArchLintel", (seg * 0.62, 3.6, 0.9), (*polar(PR + 1.7, a), 6.9), C_STONE, rz)
    box("ShopGlow", (seg * 0.4, 0.5, 3.2), (*polar(PR + 0.4, a), 3.2), mat("FFD38A", 0.5, emit=2.0), rz)
    ax_, ay_ = polar(PR + 3.4, a)
    bpy.ops.mesh.primitive_cube_add(size=1)
    aw = bpy.context.active_object
    aw.matrix_world = (
        mathutils.Matrix.Translation((ax_, ay_, 6.1))
        @ mathutils.Matrix.Rotation(rz, 4, "Z")
        @ mathutils.Matrix.Rotation(math.radians(18), 4, "X")
        @ mathutils.Matrix.Diagonal((seg * 0.58, 2.6, 0.35, 1))
    )
    _fin(aw, AWN[i % 4], "Awning")
    sph("Lantern", 0.7, (*polar(PR + 3.3, a + math.pi / NSEG), 7.6), C_LANTERN)
    sph("RimBush", 1.9, (*polar(PR - 1.2, a), PH + 1.6), C_GREEN, (1.6, 1.0, 1.0))
    if i % 3 == 0:
        sph("RimFlower", 1.0, (*polar(PR - 2.6, a), PH + 1.0), C_PINK)
bpy.ops.mesh.primitive_torus_add(major_radius=PR - 0.4, minor_radius=0.35, major_segments=96, minor_segments=8, location=(PC.x, PC.y, PH + 1.1))
_fin(bpy.context.active_object, C_CREAM, "Balustrade")
for si, a in enumerate(STAIRS):
    steps, wid = 10, 17.0
    for j in range(steps):
        h = PH - j * (PH / steps)
        box("Step", (2.0, wid, h), (*polar(PR + 1.2 + j * 2.0, a), h / 2), C_STONE if j % 2 == 0 else C_CREAM, a)
    for sgn in (-1, 1):
        for j in range(steps):
            h = PH - j * (PH / steps) + 0.9
            x, y = polar(PR + 1.2 + j * 2.0, a)
            box("Cheek", (2.0, 1.6, h), (x - math.sin(a) * sgn * (wid / 2 + 1.0), y + math.cos(a) * sgn * (wid / 2 + 1.0), h / 2), C_CREAM, a)
        px, py = polar(PR + 1.2 + steps * 2.0 + 1.5, a)
        sph("StairBush", 2.4, (px + math.cos(a + math.pi / 2) * sgn * 7, py + math.sin(a + math.pi / 2) * sgn * 7, 2.0), C_GREEN)
        sph("StairFlower", 1.5, (px + math.cos(a + math.pi / 2) * sgn * 11, py + math.sin(a + math.pi / 2) * sgn * 11, 1.4), C_PINK)
    if si % 2 == 0:
        for j in range(steps):
            h = PH - j * (PH / steps) + 0.12
            box("Cascade", (2.0, 3.0, h), (*polar(PR + 1.2 + j * 2.0, a), h / 2 + 0.01), mat("5BD0D6", 0.1, emit=0.6), a)
for a in RAMPS:
    L, rise = 72.0, PH
    slope, length = math.atan2(rise, L), math.hypot(L, rise)
    x, y = polar(PR + L / 2, a)
    tilted_box("RampDeck", (length, 10, 0.8), (x, y, rise / 2 - 0.4), C_WALK, a, slope)
    for sgn in (-1, 1):
        tilted_box("RampWall", (length, 0.8, 1.6), (x - math.sin(a) * sgn * 5.2, y + math.cos(a) * sgn * 5.2, rise / 2 + 0.4), C_CREAM, a, slope)
# stone promenade ring (pedestrian: carts, benches) instead of the asphalt jeepney ring of the first concept
bpy.ops.mesh.primitive_torus_add(major_radius=112, minor_radius=7, major_segments=120, minor_segments=8, location=(PC.x, PC.y, 0.05))
ring = bpy.context.active_object
ring.scale = (1, 1, 0.04)
_fin(ring, C_WALK, "PromenadeRing")
for k in range(12):
    a = 2 * math.pi * (k + 0.5) / 12
    if near(a, STAIRS, math.radians(14)) or near(a, RAMPS, math.radians(10)):
        continue
    x, y = polar(112, a)
    box("RingCart", (5, 3, 3), (x, y, 1.8), AWN[k % 4], a + math.pi / 2)
    cyl("RingUmbrella", 3.0, 0.3, (x, y, 5.0), AWN[(k + 2) % 4], 12)
    sph("RingLamp", 0.6, (*polar(119, a), 5.0), C_LANTERN)

# ------------------------------------------------------------------ plots (measured), pocket plazas + landmarks
PLOTS = {1: (17, 145, 33, 96), 2: (45, 174, -106, -44), 3: (27, 156, 155, 217), 4: (-217, -155, -309, -180), 5: (-63, -1, -195, -66), 6: (-259, -130, -116, -54)}
plot_rects, DOORS, LABELS, POINTS = [], {}, [], []  # POINTS: (kind, x, y)


def landmark(n, x, y):
    if n == 1:  # giant parol
        cyl("ParolPole", 0.5, 16, (x, y, 8), C_DARK, 8)
        sph("Parol", 4.2, (x, y, 17.5), mat("FFD24A", 0.4, emit=5.0), (1, 1, 1.1))
        for ang in range(8):
            a = ang * math.pi / 4
            box("ParolRay", (1.2, 6, 0.6), (x + math.cos(a) * 6.5, y + math.sin(a) * 6.5, 17.5), mat("FFD24A", 0.4, emit=3.0), a + math.pi / 2)
    elif n == 2:  # mural wall
        for k, col in enumerate((C_TEAL, C_CORAL, C_YELLOW, C_PINK, C_TEAL)):
            box("MuralPanel", (4.2, 1.0, 12), (x - 8.4 + k * 4.2, y, 6), col)
    elif n == 3:  # crate tower
        for k in range(4):
            box("CrateTower", (7 - k, 7 - k, 4), (x, y, 2 + k * 4), C_WOOD)
        box("CrateFlag", (0.3, 0.3, 6), (x, y, 19), C_DARK)
    elif n == 4:  # mini lighthouse
        cyl("MiniLighthouse", 2.2, 18, (x, y, 9), C_CREAM, 16)
        cyl("MiniLighthouseBand", 2.3, 4, (x, y, 7), C_CORAL, 16)
        sph("MiniLighthouseLamp", 2.0, (x, y, 19.5), C_LANTERN)
    elif n == 5:  # banyan tree
        cyl("BanyanTrunk", 2.2, 9, (x, y, 4.5), C_WOOD, 12)
        sph("BanyanCrown", 9, (x, y, 14), C_GREEN, (1.2, 1.2, 0.8))
        sph("BanyanCrown", 6, (x + 6, y + 2, 12), mat("6E9B45"), (1, 1, 0.8))
    elif n == 6:  # lantern arch
        for sx in (-6, 6):
            cyl("ArchPost", 0.6, 14, (x + sx, y, 7), C_WOOD, 8)
        box("ArchBeam", (13.5, 0.8, 0.8), (x, y, 14), C_WOOD)
        for k in range(5):
            sph("ArchLantern", 0.9, (x - 5 + k * 2.5, y, 12.6), C_LANTERN)


for n, (x0, x1, z0, z1) in PLOTS.items():
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    w, d = x1 - x0, z1 - z0
    bx, by = R(cx, cz)
    walls, roofs = DIST[district(bx, by)]
    sw, sd = w * 0.62, d * 0.62
    box(f"Plot{n}Yard", (w, d, 0.3), (bx, by, 0.15), C_GRASS)
    box(f"Plot{n}", (sw, sd, 20), (bx, by, 10), walls[n % len(walls)])
    pyramid(f"Plot{n}Roof", sw * 1.06, sd * 1.08, 9, (bx, by, 24.5), roofs[n % len(roofs)])
    box(f"Plot{n}Sign", (14, 1.2, 5), (bx, by - sd / 2 - 1.0, 14), AWN[n % 4])
    for wx in (-0.3, 0.0, 0.3):
        box(f"Plot{n}Win", (sw * 0.14, 0.5, 5), (bx + wx * sw, by - sd / 2 - 0.2, 8), mat("BFE3F0", 0.1))
    box(f"Plot{n}Door", (6, 0.6, 8), (bx, by - sd / 2 - 0.3, 4), C_DARK)
    plot_rects.append((bx - w / 2 - 12, bx + w / 2 + 12, by - d / 2 - 12, by + d / 2 + 12))
    door = (bx, by - sd / 2 - 3)
    DOORS[n] = door
    px, py = door[0], door[1] - 16  # pocket plaza ("commons") in front of the door
    box(f"Plot{n}Commons", (30, 24, 0.35), (px, py, 0.2), C_WALK)
    box("CommonsBench", (6, 1.4, 1.2), (px - 9, py - 4, 0.9), C_WOOD)
    box("CommonsBench", (6, 1.4, 1.2), (px + 9, py - 4, 0.9), C_WOOD)
    landmark(n, px, py + 2)
    POINTS.append(("favor", px + 11, py + 6))
    POINTS.append(("bench", px, py - 8))
    # a food cart + a photo spot at every commons, so each shop door has something to do within a short walk
    box("CommonsCart", (5, 3, 3), (px - 12, py + 6, 1.8), AWN[n % 4])
    cyl("CommonsUmbrella", 3.0, 0.3, (px - 12, py + 6, 5.0), AWN[(n + 1) % 4], 12)
    POINTS.append(("vendor", px - 12, py + 6))
    POINTS.append(("photo", px, py + 2))
    LABELS.append((f"PLOT {n}", (bx, by, 62), 8))

# ------------------------------------------------------------------ Grand Loop (jeepney) road + stops
LOOP_N, LOOP_S, LOOP_W, LOOP_E = 345.0, -226.0, -305.0, 197.0
LOOP = [(LOOP_W, LOOP_S), (LOOP_W, LOOP_N), (LOOP_E, LOOP_N), (LOOP_E, LOOP_S), (LOOP_W, LOOP_S)]
for a, b in zip(LOOP[:-1], LOOP[1:]):
    strip("LoopRoad", a, b, 12, 0.1, 0.2, C_ASPHALT, along_extra=12)
    strip("LoopLine", a, b, 0.4, 0.22, 0.05, C_YELLOW, along_extra=12)
STOPS = [("North Pier", (15, 334), "S"), ("Fishing Village", (-186, 338), "S"), ("West Gardens", (-305, 85), "E"), ("Depot", (-305, -121), "E"),
         ("Warehouse", (-120, -226), "N"), ("South Yard", (100, -226), "N")]
for nm, (sx, sy), side in STOPS:
    ox, oy = {"S": (0, -9), "E": (9, 0), "N": (0, 9)}[side]
    x, y = sx + ox, sy + oy
    rz = 0 if side in "NS" else math.pi / 2
    box("ShedSlab", (10, 5, 0.5), (x, y, 0.25), C_WALK, rz)
    for dx in (-4.2, 4.2):
        box("ShedPost", (0.5, 0.5, 6), (x + (dx if rz == 0 else 0), y + (0 if rz == 0 else dx), 3.2), C_DARK, 0)
    box("ShedRoof", (11.5, 6, 0.6), (x, y, 6.4), AWN[len(POINTS) % 4], rz)
    box("ShedBench", (5, 1.2, 1.0), (x, y, 1.0), C_WOOD, rz)
    sph("ShedLamp", 0.6, (x, y, 5.6), C_LANTERN)
    POINTS.append(("stop", sx, sy))
    POINTS.append(("favor", x + 5, y + 5))
    LABELS.append((nm.upper(), (x, y, 14), 4.2))
for jx, jy, col, rot in ((-305, 220, C_TEAL, math.pi / 2), (60, 345, C_CORAL, 0), (197, -160, C_YELLOW, math.pi / 2), (-200, -226, C_PINK, 0)):
    box("Jeep", (23, 10, 7.5), (jx, jy, 4.8), col, rot)
    box("JeepStripe", (23.2, 10.2, 1.2), (jx, jy, 3.6), C_CREAM, rot)

# ------------------------------------------------------------------ Overpass (east)
OX, W, DECK_Z = 197.0, 22.0, 18.0
Y_N, Y_S, RAMP_L = 130.0, -140.0, 90.0
box("DeckSlab", (W, Y_N - Y_S, 1.6), (OX, (Y_N + Y_S) / 2, DECK_Z - 0.8), C_CONCRETE)
box("DeckLane", (13, Y_N - Y_S, 0.12), (OX + 2.5, (Y_N + Y_S) / 2, DECK_Z + 0.06), C_ASPHALT)
box("DeckLaneLine", (0.4, Y_N - Y_S, 0.14), (OX + 2.5, (Y_N + Y_S) / 2, DECK_Z + 0.1), C_YELLOW)
box("DeckWalk", (6, Y_N - Y_S, 0.12), (OX - 7, (Y_N + Y_S) / 2, DECK_Z + 0.06), C_WALK)
for sx in (-W / 2 + 0.3, W / 2 - 0.3):
    box("DeckRail", (0.5, Y_N - Y_S, 1.4), (OX + sx, (Y_N + Y_S) / 2, DECK_Z + 0.7), mat("2F7F7A"))
for end_y, sign in ((Y_N, 1), (Y_S, -1)):
    slope, length = math.atan2(DECK_Z, RAMP_L), math.hypot(RAMP_L, DECK_Z)
    cy = end_y + sign * RAMP_L / 2
    heading = math.pi / 2 if sign > 0 else -math.pi / 2
    tilted_box("Ramp", (length, W, 1.6), (OX, cy, DECK_Z / 2 - 0.8), C_CONCRETE, heading, slope)
    for sx in (-W / 2 + 0.3, W / 2 - 0.3):
        tilted_box("RampRail", (length, 0.5, 1.4), (OX + sx, cy, DECK_Z / 2 + 0.2), mat("2F7F7A"), heading, slope)
y, k = Y_N - 14, 0
while y > Y_S + 10:
    if not (-40 < y < 0):
        for px in (OX - 6.5, OX + 6.5):
            cyl("Pillar", 2.0, DECK_Z - 1.6, (px, y, (DECK_Z - 1.6) / 2), C_CONCRETE, 20)
            for b, col in enumerate((C_TEAL, C_CORAL, C_YELLOW)):
                cyl("PillarMural", 2.15, 2.2, (px, y, 3.0 + b * 3.4), col, 20)
        box("PillarCap", (W, 4, 1.4), (OX, y, DECK_Z - 2.3), C_CONCRETE)
        if k % 2 == 0:
            box("StallBody", (7, 4, 3), (OX, y - 9, 1.5), AWN[k % 4])
            box("StallRoof", (8.5, 5.5, 0.4), (OX, y - 9, 3.4), C_CREAM)
            sph("StallLamp", 0.5, (OX, y - 9, 3.0), C_LANTERN)
            POINTS.append(("vendor", OX, y - 9))
        sph("UnderLamp", 0.6, (OX, y - 18, DECK_Z - 3.2), C_LANTERN)
    k += 1
    y -= 36
box("CanalBeam", (W, 40, 2.4), (OX, -18, DECK_Z - 2.6), C_CONCRETE)
box("ViewDeck", (16, 30, 1.6), (OX - W / 2 - 7, -18, DECK_Z - 0.8), C_CONCRETE)
box("ViewDeckFloor", (16, 30, 0.12), (OX - W / 2 - 7, -18, DECK_Z + 0.06), C_WALK)
for dy in (-12, 12):
    for dx in (-5, 5):
        box("GazeboPost", (0.6, 0.6, 7), (OX - W / 2 - 7 + dx, -18 + dy, DECK_Z + 3.5), C_CREAM)
pyramid("GazeboRoof", 14, 30, 5, (OX - W / 2 - 7, -18, DECK_Z + 9.5), C_ROOF_A)
box("PhotoFrame", (6, 0.5, 4.5), (OX - W / 2 - 12.5, -18, DECK_Z + 2.4), C_YELLOW)
POINTS.append(("photo", OX - W / 2 - 10, -18))
for dy in (-8, 0, 8):
    box("ViewBench", (3.4, 1.2, 1), (OX - W / 2 - 2.5, -18 + dy, DECK_Z + 0.6), C_WOOD)
for j in range(12):
    h = DECK_Z - j * (DECK_Z / 12)
    box("DeckStair", (1.9, 8, h), (OX - W / 2 - 1.5 - j * 1.9, -75, h / 2), C_CONCRETE if j % 2 else C_WALK)
for jy, col in ((70, C_TEAL), (-60, C_CORAL)):
    box("DeckJeep", (10, 23, 7.5), (OX + 2.5, jy, DECK_Z + 4.0), col)
    box("DeckJeepStripe", (10.2, 23.2, 1.2), (OX + 2.5, jy, DECK_Z + 2.4), C_CREAM)
    box("DeckJeepWin", (10.3, 14, 2.4), (OX + 2.5, jy + 1, DECK_Z + 5.2), mat("BFE3F0", 0.1))
for ly in range(int(Y_S) + 15, int(Y_N), 30):
    cyl("DeckLampPole", 0.25, 6, (OX - W / 2 + 0.6, ly, DECK_Z + 3), C_DARK, 8)
    sph("DeckLamp", 0.8, (OX - W / 2 + 0.6, ly, DECK_Z + 6.2), C_LANTERN)
STOPS += [("Overpass East City", (OX, 60), "deck"), ("Overpass Viewing", (OX, -75), "deck")]
POINTS += [("stop", OX, 60), ("stop", OX, -75), ("favor", OX - 9, 60)]

# ------------------------------------------------------------------ avenues (pedestrian boulevards) plaza -> loop
AVENUES = {
    "West": [polar(PR + 70, math.pi), (-250, 0), (-300, 0)],
    "East": [polar(PR + 70, 0), (38, 20), (120, 10), (190, 8)],
    "North": [polar(PR + 22, math.radians(80)), (-55, 150), (-30, 250), (-20, 340)],
    "South": [polar(PR + 22, math.radians(280)), (-80, -154), (-90, -190), (-100, -222)],
}
for nm, pts in AVENUES.items():
    path(f"Avenue{nm}", pts, 11, 0.18, 0.2, C_WALK)
    for p in pts[1:-1]:
        sph("AvenueTree", 3.0, (p[0] + 8, p[1] + 5, 6), C_GREEN)
        cyl("AvenueTreeTrunk", 0.5, 4, (p[0] + 8, p[1] + 5, 2), C_WOOD, 8)
        sph("AvenueLamp", 0.6, (p[0] - 7, p[1], 5.2), C_LANTERN)
for n, door in DOORS.items():  # coloured plot paths: nobody is stranded
    best = min(STAIRS, key=lambda a: math.hypot(polar(PR + 24, a)[0] - door[0], polar(PR + 24, a)[1] - door[1]))
    strip(f"Plot{n}Path", polar(PR + 24, best), (door[0], door[1] - 28), 6, 0.28, 0.15, AWN[n % 4], along_extra=6)

# ------------------------------------------------------------------ museum, warehouse, lighthouse
# ELEVATION PASS: museum on a 3-step plateau (+4.5) with a wide stair toward the plaza; two terraced hills in the west gardens
for k, (pw, pd) in enumerate(((84, 60), (76, 52), (70, 46))):
    box("MuseumPlateau", (pw, pd, 1.5), (-80, -124, 0.75 + k * 1.5), C_STONE if k % 2 == 0 else C_CREAM)
for j in range(6):
    box("MuseumStep", (26, 2.0, 4.5 - j * 0.75), (-80, -96 - j * 2.0 + 4, (4.5 - j * 0.75) / 2), C_CREAM if j % 2 else C_STONE)
box("Museum", (62, 40, 26), (-80, -124, 17.5), C_CREAM)
sph("MuseumDome", 14, (-80, -124, 30.5), mat("3E8E6A", 0.5), (1, 1, 0.7))
HILLS = [((-215, -45), 30, 14), ((-225, -118), 24, 10)]  # (centre, radius, height)
for (hx, hy), hr, hh in HILLS:
    tiers = 3
    for t_ in range(tiers):
        rr, th = hr * (1 - t_ * 0.24), hh / tiers
        cyl("HillTier", rr, th, (hx, hy, th / 2 + t_ * th), C_GRASS if t_ % 2 == 0 else mat("94B866", 0.95), 40)
        cyl("HillWall", rr + 0.5, th * 0.45, (hx, hy, th * 0.22 + t_ * th), C_STONE, 40)
        for a_ in range(0, 360, 40):
            ang = math.radians(a_ + t_ * 15)
            sph("HillBush", 1.6, (hx + math.cos(ang) * rr * 0.8, hy + math.sin(ang) * rr * 0.8, th * (t_ + 1) + 1.0), C_GREEN)
    for j in range(9):  # stair up the side facing the plaza (east)
        box("HillStair", (2.2, 7, hh * (j + 1) / 9), (hx + hr + 1 - j * (hr * 0.5 / 9) * 1.3, hy, hh * (j + 1) / 18), C_STONE if j % 2 else C_CREAM)
    cyl("WatchTower", 2.2, 12, (hx, hy, hh + 6), C_CREAM, 12)
    pyramid("WatchTowerRoof", 7, 7, 4, (hx, hy, hh + 14), C_ROOF_A)
    sph("WatchTowerLamp", 0.8, (hx, hy, hh + 11), C_LANTERN)
    POINTS.append(("photo", hx + 6, hy))
    POINTS.append(("favor", hx + hr + 6, hy + 6))
box("Warehouse", (84, 50, 24), (-50, -262, 12), mat("5A4A3E"))
pyramid("WarehouseRoof", 86, 52, 10, (-50, -262, 29), mat("3A2A22"))
for k in range(6):
    box("YardCrate", (6, 6, 5), (-130 + (k % 3) * 8, -245 + (k // 3) * 8, 2.5), C_WOOD)
LH = (346, -578)  # lighthouse island (position of the existing one), seen from the overpass deck
sph("LighthouseIsland", 60, (LH[0], LH[1], -10), mat("5C8A3A"), (1.3, 1.3, 0.9))
cyl("Lighthouse", 7, 56, (LH[0], LH[1], 36), C_CREAM, 20)
for k in (0, 1):
    cyl("LighthouseBand", 7.2, 8, (LH[0], LH[1], 24 + k * 18), C_CORAL, 20)
sph("LighthouseLamp", 6, (LH[0], LH[1], 68), C_LANTERN)

# ------------------------------------------------------------------ interaction points (vendors measured from Config/TownPoints)
VEND_R = [(-36, 44), (-24, 31), (-66, -59), (-142, 15), (-49, 55), (-68, 60), (-135, -37), (-127, -47), (-117, -55), (-43, -55), (-33, -47), (-25, -37),
          (-47, -268), (-117, -240), (-120, -314), (-42, -314)]
for vx, vz in VEND_R:
    POINTS.append(("vendor", *R(vx, vz)))
for bx0, bz0, ax in BRIDGES:
    POINTS.append(("photo", *R(bx0, bz0)))
for pts in (RIVER, WESTC):  # fishing spots on canal banks every ~110 studs
    total = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(pts[:-1], pts[1:]))
    t = 55.0
    while t < total - 20:
        acc = 0.0
        for a, b in zip(pts[:-1], pts[1:]):
            seg_l = math.hypot(b[0] - a[0], b[1] - a[1])
            if acc + seg_l >= t:
                f = (t - acc) / seg_l
                dx, dy = b[0] - a[0], b[1] - a[1]
                POINTS.append(("fishing", a[0] + dx * f - dy / seg_l * 11, a[1] + dy * f + dx / seg_l * 11))
                break
            acc += seg_l
        t += 110.0
POINTS += [("photo", PC.x, PC.y), ("photo", *LH)]
POINT_COL = {"vendor": "FF9A3C", "favor": "FFE04A", "photo": "FF5FA8", "fishing": "3FA7FF", "stop": "1FE0C4"}
for kind, x, y in POINTS:
    if kind == "bench" or (x, y) == LH:
        continue
    z0 = PH if math.hypot(x - PC.x, y - PC.y) < PR - 3 else 0
    cyl("PointPole", 0.25, 5, (x, y, z0 + 2.5), C_DARK, 6)
    sph("Point_" + kind, 0.9, (x, y, z0 + 5.4), mat(POINT_COL[kind], 0.4, emit=4.0))

# ------------------------------------------------------------------ houses (district looks, facing the nearest canal or the plaza)


def blocked(x, y):
    if math.hypot(x - PC.x, y - PC.y) < 150:
        return True
    if 150 < x < 245 and -235 < y < 230:  # overpass + east road corridor
        return True
    for pts in CANALS:
        if dist_poly(x, y, pts) < 26:
            return True
    if abs(x - LOOP_W) < 22 or abs(x - LOOP_E) < 22 or abs(y - LOOP_N) < 22 or abs(y - LOOP_S) < 22:
        return True
    if math.hypot(x - BASIN[0][0], y - BASIN[0][1]) < 34:
        return True
    for (hx, hy), hr, hh in HILLS:
        if math.hypot(x - hx, y - hy) < hr + 26:
            return True
    for x0, x1, y0, y1 in plot_rects + [(-115, -45, -160, -98), (-100, 0, -295, -225)]:
        if x0 - 14 < x < x1 + 14 and y0 - 30 < y < y1 + 14:
            return True
    for pts in AVENUES.values():
        if dist_poly(x, y, pts) < 16:
            return True
    for n, door in DOORS.items():
        if abs(x - door[0]) < 30 and door[1] - 48 < y < door[1] + 14:
            return True
    return False


houses, tries = [], 0
while len(houses) < 90 and tries < 14000:
    tries += 1
    x, y = random.uniform(-318, 318), random.uniform(-285, 388)
    if blocked(x, y) or any(math.hypot(x - hx, y - hy) < 30 for hx, hy in houses):
        continue
    houses.append((x, y))
    dk = district(x, y)
    walls, roofs = DIST[dk]
    w, d = random.uniform(19, 26), random.uniform(14, 19)
    h = random.uniform(15, 24) if dk != "east" else random.uniform(14, 20)  # east stays low so the deck keeps its view of the lighthouse
    face = math.atan2(PC.y - y, PC.x - x)
    best = None
    for pts in CANALS:
        for a, b in zip(pts[:-1], pts[1:]):
            dd = dist_seg(x, y, a, b)
            if best is None or dd < best[0]:
                t = max(0, min(1, ((x - a[0]) * (b[0] - a[0]) + (y - a[1]) * (b[1] - a[1])) / (((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2) + 1e-9)))
                best = (dd, a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1]))
    if best and best[0] < 70:
        face = math.atan2(best[2] - y, best[1] - x)
    rz = face + math.pi / 2
    box("House", (w, d, h), (x, y, h / 2), random.choice(walls), rz)
    if dk == "east":
        box("HouseSign", (w * 0.7, 0.5, 3), (x + math.cos(face) * (d / 2 + 0.3), y + math.sin(face) * (d / 2 + 0.3), h * 0.6), random.choice(AWN), rz)
        box("HouseFlatRoof", (w * 1.04, d * 1.04, 1.2), (x, y, h + 0.6), C_CONCRETE, rz)
    else:
        pyramid("HouseRoof", w * 1.06, d * 1.1, 8, (x, y, h + 4), random.choice(roofs), rz)
    fx, fy = x + math.cos(face) * (d / 2 + 0.4), y + math.sin(face) * (d / 2 + 0.4)
    box("HouseDoor", (3, 0.5, 6), (fx, fy, 3), C_DARK, rz)
    if len(houses) % 2 == 0:
        tx, ty = x + math.cos(face) * (d / 2 + 6), y + math.sin(face) * (d / 2 + 6)
        cyl("TreeTrunk", 0.6, 5, (tx, ty, 2.5), C_WOOD, 8)
        sph("TreeCrown", 3.6, (tx, ty, 7), C_GREEN)
    if dk == "north" and len(houses) % 3 == 0:  # drying nets for the fishing-village look
        box("Net", (9, 0.3, 5), (x + 12, y, 4), mat("7FB6D6"), rz)
    if dk == "south" and len(houses) % 3 == 0:  # tarps for the salvage-yard look
        box("Tarp", (8, 6, 4), (x + 12, y, 2), random.choice(AWN))

# ------------------------------------------------------------------ metrics: walk times (straight line x1.25 detour, 16 studs/s)
SPEED, DETOUR = 16.0, 1.25
stairs_pts = [polar(PR + 24, a) for a in STAIRS]
stop_pts = [p for nm, p, side in STOPS]
loop_len = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(LOOP[:-1], LOOP[1:]))
print("=" * 78)
print("GRAND LOOP length %.0f studs; lap at 14 studs/s = %.0f s moving + %d stops x 4 s = %.0f s" % (loop_len, loop_len / 14, len(STOPS), loop_len / 14 + len(STOPS) * 4))
print("%-7s %-12s %-12s %-12s %-10s %-10s" % ("PLOT", "->plaza (s)", "->jeep stop", "->vendor", "->photo", "points<=60"))
worst = 0
for n, door in DOORS.items():
    d_pl = min(math.hypot(door[0] - s[0], door[1] - s[1]) for s in stairs_pts) * DETOUR / SPEED
    d_st = min(math.hypot(door[0] - s[0], door[1] - s[1]) for s in stop_pts) * DETOUR / SPEED
    d_vn = min(math.hypot(door[0] - x, door[1] - y) for k, x, y in POINTS if k == "vendor") * DETOUR / SPEED
    d_ph = min(math.hypot(door[0] - x, door[1] - y) for k, x, y in POINTS if k == "photo") * DETOUR / SPEED
    cnt = sum(1 for k, x, y in POINTS if k != "bench" and math.hypot(door[0] - x, door[1] - y) <= 60)
    worst = max(worst, d_pl)
    print("Plot %-2d %-12.0f %-12.0f %-12.0f %-10.0f %-10d" % (n, d_pl, d_st, d_vn, d_ph, cnt))
kinds = {}
for k, x, y in POINTS:
    kinds[k] = kinds.get(k, 0) + 1
print("POINTS", kinds, "TOTAL", len(POINTS), "| houses", len(houses), "| worst plot->plaza %.0f s" % worst)
print("=" * 78)

# ------------------------------------------------------------------ sun, sky, cameras
sun = bpy.data.lights.new("Sun", "SUN")
sun.energy = 3.2
sun.color = (1.0, 0.9, 0.74)
sun.angle = math.radians(4)
so = bpy.data.objects.new("Sun", sun)
bpy.context.collection.objects.link(so)
so.rotation_euler = (math.radians(52), math.radians(8), math.radians(-35))
world = bpy.data.worlds.new("W")
world.use_nodes = True
bg = world.node_tree.nodes["Background"]
bg.inputs["Color"].default_value = (0.55, 0.72, 0.95, 1)
bg.inputs["Strength"].default_value = 1.0
bpy.context.scene.world = world
scene = bpy.context.scene
for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = eng
        break
    except TypeError:
        continue
res = int(os.environ.get("DF_RES", "1500"))
scene.render.resolution_x = res
scene.render.resolution_y = int(res * 0.56)
try:
    scene.eevee.taa_render_samples = int(os.environ.get("DF_SAMPLES", "48"))
except Exception:
    pass
try:
    scene.view_settings.view_transform = "Standard"
except Exception:
    pass

bridge_xy = R(BRIDGES[1][0], BRIDGES[1][1])
SHOTS = {
    "aerial": ((470, -560, 330), (20, 20, 8), 28, None),
    "aerial_nw": ((-470, 640, 330), (-30, 20, 8), 28, None),
    "top": ((0, 50, 950), (0, 50, 0), 50, 800),
    "plaza_air": ((-80, -250, 120), (-80, 10, 6), 32, None),
    "elev_map": ((0, 50, 950), (0, 50, 0), 50, 800),
    "hill": ((-120, 10, 12), (-215, -45, 14), 30, None),
    "museum": ((-10, -70, 34), (-80, -124, 8), 26, None),
    "street": ((*polar(150, math.radians(165)), 4.2), (*polar(80, math.radians(158)), 12), 30, None),
    "bridge": ((38, 14, 9.0), (16, 150, 3), 30, None),
    "overpass": ((150, -128, 6.5), (200, 10, 16), 26, None),
    "deck": ((OX - 5, -139, DECK_Z + 4.0), (OX + 30, -420, DECK_Z + 4), 22, None),
}
FLAT = {"aerial", "aerial_nw", "plaza_air"}
LABELS += [("PLAZA", (PC.x, PC.y - 8, 70), 10), ("MUSEUM", (-80, -124, 62), 7), ("WAREHOUSE", (-50, -262, 50), 8), ("OVERPASS", (OX, 30, 58), 7)]
label_objs = []
for text, loc, size in LABELS:
    bpy.ops.object.text_add(location=loc, rotation=(math.radians(70), 0, 0))
    t = bpy.context.active_object
    t.data.body, t.data.size, t.data.align_x, t.data.extrude = text, size, "CENTER", 0.4
    t.data.materials.append(mat("FFFFFF", 0.5, emit=1.5))
    label_objs.append(t)
# elevation map overlay (only visible in the "elev_map" shot): measured ground heights, Roblox Y
ELEV = []


def elev_rect(name, x0, x1, y0, y1, col, z):
    ELEV.append(box(name, (x1 - x0, y1 - y0, 0.5), ((x0 + x1) / 2, (y0 + y1) / 2, z), mat(col, 0.9)))


def elev_text(text, x, y, z, size, col="1A1A1A"):
    bpy.ops.object.text_add(location=(x, y, z), rotation=(0, 0, 0))
    t = bpy.context.active_object
    t.data.body, t.data.size, t.data.align_x, t.data.align_y = text, size, "CENTER", "CENTER"
    t.data.materials.append(mat(col, 0.9))
    ELEV.append(t)


elev_rect("ElevRim", -330, 330, -300, 400, "7FB7D9", 60)  # rim, Y 4
elev_rect("ElevTown", -250, 180, -265, 265, "9ACD7A", 60.6)  # town block, Y 8-10
elev_rect("ElevWestHill", -331, -295, -180, 60, "E0A458", 60.6)  # existing west hillside, Y 16-17
elev_rect("ElevEastHigh", 265, 330, -60, 140, "E0A458", 60.6)  # existing east high ground, Y 17-19
elev_rect("ElevMuseum", -111, -49, -144, -104, "E07A3C", 61.2)  # museum plateau, Y 20-26
cyl("ElevPlaza", PR, 0.5, (PC.x, PC.y, 61.2), mat("F2D14A", 0.9), 64)
ELEV.append(bpy.context.active_object)
for (hx, hy), hr, hh in HILLS:
    cyl("ElevHill", hr, 0.5, (hx, hy, 61.8), mat("D8663A", 0.9), 40)
    ELEV.append(bpy.context.active_object)
elev_text("RIM  Y 4", 0, 330, 62, 18)
elev_text("TOWN  Y 8-10", 60, 150, 62, 16)
elev_text("PLAZA  Y 18", PC.x, PC.y, 62.6, 14)
elev_text("MUSEUM  Y 20-26", -80, -124, 62.6, 7)
elev_text("WEST HILLSIDE  Y 16-17", -313, -60, 62.6, 5)
elev_text("EAST HIGH  Y 17-19", 298, 40, 62.6, 5)
elev_text("NEW HILLS  +10-14", -222, -80, 62.6, 5)
elev_text("RIM -> TOWN is a 4-5 stud step all round", 0, -280, 62, 11)
for o in ELEV:
    o.hide_render = True
if os.environ.get("DF_NO_RENDER"):
    raise SystemExit(0)
want = os.environ.get("DF_SHOTS", ",".join(SHOTS)).split(",")
cam_data = bpy.data.cameras.new("Cam")
cam = bpy.data.objects.new("Cam", cam_data)
bpy.context.collection.objects.link(cam)
scene.camera = cam
cam_data.clip_end = 6000
for name in want:
    pos, tgt, lens, ortho = SHOTS[name]
    for t in label_objs:
        t.hide_render = name not in FLAT
        t.rotation_euler[2] = math.pi if name == "aerial_nw" else 0.0  # keep text readable from the north
    for o in ELEV:
        o.hide_render = name != "elev_map"
    cam.location = pos
    cam.rotation_euler = (mathutils.Vector(tgt) - mathutils.Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    if ortho:
        cam_data.type, cam_data.ortho_scale = "ORTHO", ortho
    else:
        cam_data.type, cam_data.lens = "PERSP", lens
    scene.render.filepath = os.path.join(OUT, f"remap_{name}.png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scene.render.filepath)
print("OBJECTS", len(bpy.data.objects))
