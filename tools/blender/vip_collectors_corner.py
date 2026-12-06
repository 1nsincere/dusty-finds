"""Dusty Finds: the VIP "Collector's Corner" booth in the Warehouse entrance hall (Blender 5.x, headless).

Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/vip_collectors_corner.py
Writes assets/models/VIPCollectorsCorner.glb, assets/models/VIPCollectorsCorner_points.json (spots the Studio setup needs:
lantern cores, sign faces, the shopkeeper's spot, collision boxes) and assets/previews/VIPCollectorsCorner_*.png (git-ignored).

Made from Sean's reference picture (assets/models/collectors corner.png), 2026-12-05: mahogany booth with a burgundy velvet
gabled canopy, scalloped "Collector's Corner" sign with a gold VIP crown, swag drapes with gold fringe, tied-back curtains,
a gold-panel counter with a cash register, a 3-bay back bookcase (trophies, clocks, books), two velvet pedestals, brass
rope posts framing the walk-up lane and four hanging lanterns.

Studs, Z up, ground z = 0, centred on x = 0, y = 0, the booth's FRONT faces -Y (the glTF export turns that into +Z in Studio).
Footprint 16 x 10 (platform) plus a front step and the rope posts; canopy ridge 13.7, crown top ~14.6.
Objects are "VIPBooth_<Piece>_<Colour>": one MeshPart each, one colour each, so Studio sets Color / Material by the last word
(Glow -> Neon). The sign and crown faces are left flat for SurfaceGui text (crisper than mesh letters, no triangles).
"""

import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, os.path.dirname(__file__))
import common as c  # noqa: E402

c.reset_scene()

COL = {
    "Mahogany": "4A2511",       # structural wood, counter, shelves, sign backing
    "MahoganyLight": "6B3A1E",  # floorboards
    "Velvet": "6E1423",         # canopy, curtains, cushions
    "Gold": "E5B43B",           # trims, crown, inlays, posts, trophies
    "Glow": "FFCA5C",           # lantern glass cores (Neon in Studio)
    "Cream": "F5E6C8",          # clock faces, book pages
    "Leather": "7A4A2A",        # book covers
    "Bronze": "2E2420",         # the cash register
    "Rope": "9E1B2C",           # stanchion ropes (a brighter red than the velvet, as in the picture)
}
G = {}


def bm_for(key):
    if key not in G:
        G[key] = bmesh.new()
    return G[key]


def B(key, size, loc, rot=(0, 0, 0)):
    m = Matrix.Translation(Vector(loc)) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1))
    bmesh.ops.create_cube(bm_for(key), size=1.0, matrix=m)


def C(key, r, h, loc, rot=(0, 0, 0), seg=10, r2=None):
    m = Matrix.Translation(Vector(loc)) @ Euler(rot).to_matrix().to_4x4()
    bmesh.ops.create_cone(bm_for(key), cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h, matrix=m)


def S(key, r, loc, scale=(1, 1, 1), seg=8, rings=5):
    m = Matrix.Translation(Vector(loc)) @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1))
    bmesh.ops.create_uvsphere(bm_for(key), u_segments=seg, v_segments=rings, radius=r, matrix=m)


def PRISM(key, pts, y0, y1):
    """Flat shape drawn in x-z (pts), extruded along y from y0 to y1."""
    bm = bm_for(key)
    a = [bm.verts.new((x, y0, z)) for x, z in pts]
    b = [bm.verts.new((x, y1, z)) for x, z in pts]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((a[i], a[j], b[j], b[i]))


def PRISM_X(key, pts, x0, x1):
    """Flat shape drawn in y-z (pts), extruded along x from x0 to x1."""
    bm = bm_for(key)
    a = [bm.verts.new((x0, y, z)) for y, z in pts]
    b = [bm.verts.new((x1, y, z)) for y, z in pts]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((a[i], a[j], b[j], b[i]))


def LOFT(key, loops):
    """Skin a list of closed loops (same point count) into one solid, capping both ends."""
    bm = bm_for(key)
    rings = [[bm.verts.new(p) for p in loop] for loop in loops]
    n = len(loops[0])
    for r0, r1 in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))


def TUBE(key, pts, r, seg=6):
    """A round tube through 3D points (ropes)."""
    loops = []
    for i, p in enumerate(pts):
        p = Vector(p)
        a = Vector(pts[max(i - 1, 0)])
        b = Vector(pts[min(i + 1, len(pts) - 1)])
        t = (b - a).normalized()
        u = t.cross(Vector((0, 0, 1)))
        if u.length < 1e-3:
            u = Vector((1, 0, 0))
        u.normalize()
        v = t.cross(u).normalized()
        loops.append([tuple(p + (u * math.cos(k * math.tau / seg) + v * math.sin(k * math.tau / seg)) * r) for k in range(seg)])
    LOFT(key, loops)


def FRAME_Y(key, xc, y, zc, w, h, t=0.1, d=0.06):
    """A thin gold rectangle frame on a face that looks along -Y (front faces)."""
    B(key, (w, d, t), (xc, y, zc + h / 2 - t / 2))
    B(key, (w, d, t), (xc, y, zc - h / 2 + t / 2))
    B(key, (t, d, h), (xc - w / 2 + t / 2, y, zc))
    B(key, (t, d, h), (xc + w / 2 - t / 2, y, zc))


def FRAME_X(key, x, yc, zc, w, h, t=0.1, d=0.06):
    """The same frame on a face that looks along +-X (side faces)."""
    B(key, (d, w, t), (x, yc, zc + h / 2 - t / 2))
    B(key, (d, w, t), (x, yc, zc - h / 2 + t / 2))
    B(key, (d, t, h), (x, yc - w / 2 + t / 2, zc))
    B(key, (d, t, h), (x, yc + w / 2 - t / 2, zc))


POINTS = {"lanterns": [], "collision": []}


def COLLIDE(name, size, loc):
    POINTS["collision"].append({"name": name, "size": list(size), "center": list(loc)})


# ------------------------------------------------------------------ dimensions
W, D = 16.0, 10.0          # platform
P = 0.5                    # platform top
PX, PY = 7.4, 4.3          # corner post centres (+-)
FASCIA0, FASCIA1 = 9.0, 10.2
EAVE_Y, EAVE_Z, RIDGE_Z = 5.6, 10.2, 13.3

# ============================================================ 1. BASE PLATFORM
B("VIPBooth_Base_MahoganyLight", (W - 0.6, D - 0.6, P), (0, 0, P / 2))
for s in (-1, 1):                                                                       # chamfered-look trim border
    B("VIPBooth_Base_Mahogany", (W, 0.4, P + 0.06), (0, s * (D / 2 - 0.2), (P + 0.06) / 2))
    B("VIPBooth_Base_Mahogany", (0.4, D - 0.8, P + 0.06), (s * (W / 2 - 0.2), 0, (P + 0.06) / 2))
k = -D / 2 + 1.2
while k < D / 2 - 0.6:                                                                  # plank seams
    B("VIPBooth_Base_Mahogany", (W - 0.8, 0.06, 0.03), (0, k, P + 0.005))
    k += 0.9
B("VIPBooth_Base_Mahogany", (W + 0.4, 1.0, 0.25), (0, -D / 2 - 0.5, 0.125))             # front step
B("VIPBooth_Base_Gold", (W + 0.4, 0.08, 0.06), (0, -D / 2 - 1.0, 0.25))                 # brass nosing
B("VIPBooth_Base_Gold", (W + 0.1, 0.08, 0.06), (0, -D / 2 - 0.02, P + 0.06))
COLLIDE("Platform", (W, P, D), (0, 0, P / 2))
COLLIDE("Step", (W + 0.4, 0.25, 1.0), (0, -D / 2 - 0.5, 0.125))

# ============================================================ 2. PILLARS, HALF-WALLS, FASCIA, GABLED CANOPY
FR = "VIPBooth_Frame_Mahogany"
FG = "VIPBooth_Frame_Gold"
for sx in (-1, 1):
    for sy in (-1, 1):
        x, y = sx * PX, sy * PY
        B(FR, (1.4, 1.4, 0.7), (x, y, P + 0.35))                                          # stepped plinth
        B(FR, (1.15, 1.15, 0.3), (x, y, P + 0.85))
        B(FR, (0.9, 0.9, FASCIA0 - P), (x, y, (FASCIA0 + P) / 2))
        B(FG, (1.0, 1.0, 0.14), (x, y, P + 1.1))
        B(FG, (1.0, 1.0, 0.14), (x, y, 3.6))
        B(FG, (1.0, 1.0, 0.14), (x, y, 8.4))
        B(FR, (1.2, 1.2, 0.4), (x, y, 8.75))                                              # capital
        COLLIDE("Post", (1.0, FASCIA0 - P, 1.0), (x, y, (FASCIA0 + P) / 2))
    # side half-walls with gold panel frames, a top rail
    x = sx * PX
    B(FR, (0.35, 2 * PY - 0.9, 3.0), (x, 0, P + 1.5))
    B(FR, (0.6, 2 * PY - 0.9, 0.2), (x, 0, P + 3.1))
    B(FG, (0.64, 2 * PY - 0.9, 0.06), (x, 0, P + 2.97))
    for yc in (-1.95, 1.95):
        FRAME_X(FG, x + sx * 0.2, yc, P + 1.45, 3.2, 2.0)
    COLLIDE("HalfWall", (0.4, 3.2, 2 * PY - 0.9), (x, 0, P + 1.6))
# fascia beams all round, gold strips on the front one
for sy in (-1, 1):
    B(FR, (2 * PX + 1.2, 0.7, FASCIA1 - FASCIA0), (0, sy * PY, (FASCIA0 + FASCIA1) / 2))
for sx in (-1, 1):
    B(FR, (0.7, 2 * PY, FASCIA1 - FASCIA0), (sx * PX, 0, (FASCIA0 + FASCIA1) / 2))
B(FG, (2 * PX + 1.2, 0.08, 0.1), (0, -PY - 0.37, FASCIA0 + 0.12))
B(FG, (2 * PX + 1.2, 0.08, 0.1), (0, -PY - 0.37, FASCIA1 - 0.12))
# velvet canopy: two slopes, ridge along x
slope = math.atan2(RIDGE_Z - EAVE_Z, EAVE_Y)
L = math.hypot(EAVE_Y, RIDGE_Z - EAVE_Z)
for sy in (-1, 1):
    B("VIPBooth_Canopy_Velvet", (2 * PX + 3.0, L + 0.3, 0.3), (0, sy * EAVE_Y / 2, (EAVE_Z + RIDGE_Z) / 2 + 0.15), rot=(-sy * slope, 0, 0))
    # gold edge along each eave
    B(FG, (2 * PX + 3.0, 0.12, 0.14), (0, sy * (EAVE_Y + 0.12), EAVE_Z + 0.02))
gx = PX + 1.35
for sx in (-1, 1):
    # gable: a wooden triangle under the canopy end, gold inner trim, thick bargeboards on top
    PRISM_X(FR, [(-EAVE_Y + 0.4, FASCIA1), (EAVE_Y - 0.4, FASCIA1), (0, RIDGE_Z - 0.1)], sx * gx - 0.2, sx * gx + 0.2)
    for sy in (-1, 1):
        B(FR, (0.45, L + 0.4, 0.5), (sx * (gx + 0.15), sy * EAVE_Y / 2, (EAVE_Z + RIDGE_Z) / 2 + 0.45), rot=(-sy * slope, 0, 0))
        B(FG, (0.5, L + 0.2, 0.08), (sx * (gx + 0.15), sy * EAVE_Y / 2, (EAVE_Z + RIDGE_Z) / 2 + 0.72), rot=(-sy * slope, 0, 0))
        B(FG, (0.08, L * 0.62, 0.1), (sx * (gx + 0.22), sy * EAVE_Y * 0.42, (EAVE_Z + RIDGE_Z) / 2 - 0.2), rot=(-sy * slope, 0, 0))
    B(FG, (0.08, 2 * EAVE_Y - 1.6, 0.1), (sx * (gx + 0.22), 0, FASCIA1 + 0.3))
B(FR, (2 * PX + 3.3, 0.5, 0.5), (0, 0, RIDGE_Z + 0.4))                                   # ridge beam
B(FG, (2 * PX + 3.4, 0.54, 0.08), (0, 0, RIDGE_Z + 0.66))

# ============================================================ 3. SIGNBOARD + VIP CROWN
SIGN_W, SIGN_H, SIGN_Z0 = 9.2, 2.9, 9.55
SY0, SY1 = -EAVE_Y - 0.6, -EAVE_Y - 0.25                                                 # board sits just in front of the eave


def scalloped(w, h, r, z0, grow=0.0):
    """Board outline with concave (scooped) corners, like a carved plaque."""
    w, h, r = w + 2 * grow, h + 2 * grow, r
    z0 -= grow
    pts = []
    # walked anticlockwise: bottom edge -> right -> top -> left; each corner is a scoop centred ON the corner
    corners = [(w / 2, z0, math.pi, math.pi / 2), (w / 2, z0 + h, 1.5 * math.pi, math.pi),
               (-w / 2, z0 + h, 2 * math.pi, 1.5 * math.pi), (-w / 2, z0, math.pi / 2, 0)]
    for cx, cz, a0, a1 in corners:
        for k in range(5):
            a = a0 + (a1 - a0) * k / 4
            pts.append((cx + math.cos(a) * r, cz + math.sin(a) * r))
    return pts


PRISM("VIPBooth_Sign_Gold", scalloped(SIGN_W, SIGN_H, 0.55, SIGN_Z0, grow=0.16), SY0 + 0.1, SY1)
PRISM("VIPBooth_Sign_Mahogany", scalloped(SIGN_W, SIGN_H, 0.55, SIGN_Z0), SY0, SY1 - 0.05)
for sx in (-1, 1):                                                                       # brackets back to the canopy
    B("VIPBooth_Sign_Gold", (0.18, 1.1, 0.18), (sx * 3.2, SY1 + 0.45, SIGN_Z0 + 0.5))
# crown: gold band (VIP goes on its face) with five points and balls
CR_W, CR_Z0, CR_H = 3.2, SIGN_Z0 + SIGN_H + 0.05, 0.85
B("VIPBooth_Sign_Gold", (CR_W, 0.4, CR_H), (0, (SY0 + SY1) / 2, CR_Z0 + CR_H / 2))
B("VIPBooth_Sign_Gold", (CR_W + 0.2, 0.46, 0.12), (0, (SY0 + SY1) / 2, CR_Z0 + 0.06))
for i, (xk, hk) in enumerate(((-1.4, 0.55), (-0.7, 0.75), (0.0, 1.0), (0.7, 0.75), (1.4, 0.55))):
    zt = CR_Z0 + CR_H
    PRISM("VIPBooth_Sign_Gold", [(xk - 0.36, zt), (xk + 0.36, zt), (xk, zt + hk)], SY0 + 0.05, SY1 - 0.05)
    S("VIPBooth_Sign_Gold", 0.13, (xk, (SY0 + SY1) / 2, zt + hk + 0.08), seg=8, rings=4)
POINTS["sign"] = {"center": [0, SY0 - 0.02, SIGN_Z0 + SIGN_H / 2], "size": [SIGN_W - 0.6, SIGN_H - 0.4]}
POINTS["crown"] = {"center": [0, SY0 - 0.02, CR_Z0 + CR_H / 2 + 0.03], "size": [CR_W - 0.3, CR_H - 0.15]}

# ============================================================ 4. VELVET DRAPES (swags with gold fringe, tied-back curtains)
DV, DG = "VIPBooth_Drapes_Velvet", "VIPBooth_Drapes_Gold"


def swag(a, b, along_x, fixed, outward, top=9.45, sag=1.15, n=9):
    """One sagging valance between a and b (along x or y), hung on the fascia face at `fixed`, bulging `outward` (+-1)."""
    vel, frg = [], []
    for k in range(n + 1):
        t = k / n
        u = a + (b - a) * t
        dip = math.sin(math.pi * t)
        zb = top - 0.55 - sag * dip
        f0 = fixed + outward * 0.02
        f1 = fixed + outward * (0.22 + 0.18 * dip)
        if along_x:
            vel.append([(u, f0, top), (u, f1, top), (u, f1, zb), (u, f0, zb)])
            frg.append([(u, f0 + outward * 0.08, zb + 0.02), (u, f1 + outward * 0.02, zb + 0.02), (u, f1 + outward * 0.02, zb - 0.32), (u, f0 + outward * 0.08, zb - 0.32)])
        else:
            vel.append([(f0, u, top), (f1, u, top), (f1, u, zb), (f0, u, zb)])
            frg.append([(f0 + outward * 0.08, u, zb + 0.02), (f1 + outward * 0.02, u, zb + 0.02), (f1 + outward * 0.02, u, zb - 0.32), (f0 + outward * 0.08, u, zb - 0.32)])
    LOFT(DV, vel)
    LOFT(DG, frg)


front_face = -PY - 0.35
for i in range(3):
    a = -PX + i * (2 * PX / 3)
    swag(a, a + 2 * PX / 3, True, front_face, -1)
for sx in (-1, 1):
    for i in range(2):
        a = -PY + i * PY
        swag(a, a + PY, False, sx * (PX + 0.35), sx, sag=0.9)


def curtain(anchor, spread, depth_axis):
    """A tall curtain gathered by a gold sash: anchor = top corner by the post, spread = unit (x, y) away from the post."""
    ax, ay = anchor
    sx, sy = spread
    dx, dy = depth_axis
    secs = [(9.0, 1.9, 0.3), (7.4, 1.6, 0.4), (5.6, 1.05, 0.45), (4.35, 0.5, 0.42), (3.85, 0.62, 0.45),
            (2.4, 1.0, 0.5), (P + 0.05, 1.3, 0.5)]
    loops = []
    for z, w, d in secs:
        cx, cy = ax + sx * w / 2, ay + sy * w / 2
        loop = []
        for k in range(8):
            a = k * math.tau / 8
            u, v = math.cos(a) * w / 2, math.sin(a) * d / 2
            loop.append((cx + sx * u + dx * v, cy + sy * u + dy * v, z))
        loops.append(loop)
    LOFT(DV, loops)
    # the sash: a short gold band around the gather, and a tassel
    sash = []
    for z in (4.0, 4.3):
        w, d = 0.62, 0.52
        cx, cy = ax + sx * w / 2, ay + sy * w / 2
        sash.append([(cx + sx * math.cos(k * math.tau / 8) * w / 2 + dx * math.sin(k * math.tau / 8) * d / 2,
                      cy + sy * math.cos(k * math.tau / 8) * w / 2 + dy * math.sin(k * math.tau / 8) * d / 2, z) for k in range(8)])
    LOFT(DG, sash)
    tx, ty = ax + sx * 0.62 + dx * 0.0, ay + sy * 0.62
    C(DG, 0.06, 0.5, (tx, ty, 3.9), seg=6)
    C(DG, 0.16, 0.45, (tx, ty, 3.45), seg=8, r2=0.05)


for s in (-1, 1):
    curtain((s * (PX - 0.48), -PY - 0.15), (-s, 0), (0, 1))          # front, beside each front post, toward the middle
    curtain((s * (PX - 0.15), -PY + 0.48), (0, 1), (1, 0))           # side, just behind each front post

# ============================================================ 5. COUNTER + CASH REGISTER
CO, CG = "VIPBooth_Counter_Mahogany", "VIPBooth_Counter_Gold"
CY = -1.4
B(CO, (7.6, 2.6, 0.3), (0, CY, P + 0.15))
B(CO, (7.3, 2.3, 2.6), (0, CY, P + 1.6))
B(CO, (7.7, 2.7, 0.3), (0, CY, P + 3.05))
B(CG, (7.42, 2.42, 0.12), (0, CY, P + 2.84))
front = CY - 1.15 - 0.03
for xc in (-2.4, 0.0, 2.4):
    FRAME_Y(CG, xc, front, P + 1.5, 2.0, 1.8, t=0.12)
    FRAME_Y(CG, xc, front, P + 1.5, 1.5, 1.3, t=0.06)
    B(CG, (0.3, 0.06, 0.3), (xc, front, P + 1.5), rot=(0, math.pi / 4, 0))              # centre lozenge
B(CG, (7.2, 0.06, 0.16), (0, front, P + 2.62))
for sx in (-1, 1):
    B(CG, (0.1, 2.36, 2.6), (sx * 3.66, CY, P + 1.6))                                   # gold corner strips
COLLIDE("Counter", (7.7, 3.2, 2.7), (0, CY, P + 1.6))
TOP = P + 3.2
RG, RK = "VIPBooth_Counter_Bronze", CG
B(RG, (1.7, 1.2, 0.55), (2.1, CY + 0.15, TOP + 0.275))
B(RG, (1.5, 0.7, 0.35), (2.1, CY + 0.35, TOP + 0.72), rot=(-0.35, 0, 0))
B(RG, (0.9, 0.18, 0.45), (2.1, CY + 0.62, TOP + 1.12))                                 # display
B(RK, (0.92, 0.2, 0.08), (2.1, CY + 0.62, TOP + 1.36))
for i in range(3):
    for j in range(2):
        B(RK, (0.22, 0.18, 0.08), (1.75 + i * 0.35, CY + 0.2 + j * 0.24, TOP + 0.62 + j * 0.1), rot=(-0.35, 0, 0))
B(RK, (1.72, 0.06, 0.1), (2.1, CY - 0.46, TOP + 0.2))                                  # drawer line

# ============================================================ 6. BACK SHELVING (3 bays, trophies, clocks, books)
SH, SG, SC, SB = "VIPBooth_Shelving_Mahogany", "VIPBooth_Shelving_Gold", "VIPBooth_Shelving_Cream", "VIPBooth_Shelving_Leather"
SV = "VIPBooth_Shelving_Velvet"
BY, BW, BD, BH = 3.95, 14.0, 2.0, 8.5
BF = BY - BD / 2                                                                          # front face y
B(SH, (BW, 0.2, BH), (0, BY + BD / 2 - 0.1, P + BH / 2))
B(SH, (BW, BD, 0.5), (0, BY, P + 0.25))
B(SH, (BW + 0.4, BD + 0.2, 0.4), (0, BY, P + BH - 0.2))
B(SG, (BW + 0.42, 0.06, 0.08), (0, BF - 0.1, P + BH - 0.36))
for xs in (-BW / 2 + 0.15, -BW / 6, BW / 6, BW / 2 - 0.15):
    B(SH, (0.3, BD, BH), (xs, BY, P + BH / 2))
    B(SG, (0.08, 0.06, BH - 0.9), (xs, BF - 0.02, P + BH / 2 - 0.1))
LEVELS = [P + 0.5]
for zs in (P + 2.5, P + 4.6, P + 6.7):
    B(SH, (BW - 0.4, BD - 0.1, 0.15), (0, BY + 0.05, zs))
    B(SG, (BW - 0.4, 0.05, 0.07), (0, BF - 0.02, zs - 0.02))
    LEVELS.append(zs + 0.075)
COLLIDE("Shelving", (BW, BH, BD), (0, BY, P + BH / 2))
IY = BY + 0.1


def trophy(x, z, s=1.0, key=SG):
    B(key, (0.5 * s, 0.5 * s, 0.16 * s), (x, IY, z + 0.08 * s))
    B(key, (0.36 * s, 0.36 * s, 0.12 * s), (x, IY, z + 0.22 * s))
    C(key, 0.06 * s, 0.35 * s, (x, IY, z + 0.45 * s), seg=6)
    C(key, 0.12 * s, 0.5 * s, (x, IY, z + 0.86 * s), seg=8, r2=0.32 * s)
    for sx in (-1, 1):
        B(key, (0.1 * s, 0.06 * s, 0.3 * s), (x + sx * 0.34 * s, IY, z + 0.9 * s))


def clock(x, z, s=1.0, y=IY, case=SH):
    B(case, (0.95 * s, 0.5 * s, 0.95 * s), (x, y, z + 0.475 * s))
    C(case, 0.48 * s, 0.5 * s, (x, y, z + 0.95 * s), rot=(math.pi / 2, 0, 0), seg=10)
    B(SG, (1.05 * s, 0.56 * s, 0.08 * s), (x, y, z + 0.04 * s))
    C(SG, 0.36 * s, 0.06 * s, (x, y - 0.26 * s, z + 0.72 * s), rot=(math.pi / 2, 0, 0), seg=12)
    C(SC, 0.31 * s, 0.07 * s, (x, y - 0.28 * s, z + 0.72 * s), rot=(math.pi / 2, 0, 0), seg=12)
    B(SH, (0.04 * s, 0.02, 0.22 * s), (x, y - 0.33 * s, z + 0.8 * s))
    B(SH, (0.16 * s, 0.02, 0.04 * s), (x + 0.07 * s, y - 0.33 * s, z + 0.72 * s))


def books(x, z, n, lean=False):
    w = 0.26
    x0 = x - n * w / 2
    for i in range(n):
        h = 1.0 + (i % 3) * 0.15
        key = SV if i % 2 == 0 else SB
        B(key, (w - 0.03, 0.85, h), (x0 + w / 2 + i * w, IY, z + h / 2))
        B(SG, (w - 0.02, 0.02, 0.06), (x0 + w / 2 + i * w, IY - 0.43, z + h * 0.78))
    if lean:
        B(SB, (0.26, 0.85, 1.1), (x0 + n * w + 0.35, IY, z + 0.52), rot=(0, -0.35, 0))


def stack(x, z):
    for i, (wx, key) in enumerate(((1.1, SV), (1.0, SB), (0.9, SV))):
        B(key, (wx, 0.8, 0.2), (x, IY, z + 0.1 + i * 0.2), rot=(0, 0, 0.12 * (i - 1)))
        B(SC, (wx - 0.08, 0.76, 0.16), (x + 0.05, IY - 0.03, z + 0.1 + i * 0.2), rot=(0, 0, 0.12 * (i - 1)))


bays = (-BW / 3, 0.0, BW / 3)
L0, L1, L2, L3 = LEVELS
clock(bays[0], L3)
trophy(bays[1] - 0.8, L3, 0.9)
trophy(bays[1] + 0.8, L3, 0.9)
clock(bays[2], L3)
books(bays[0], L2, 6, lean=True)
trophy(bays[1], L2, 1.15)
stack(bays[1] + 1.4, L2)
books(bays[2] + 0.2, L2, 5)
trophy(bays[0], L1, 1.2)
books(bays[1] - 0.7, L1, 4)
clock(bays[1] + 1.0, L1, 0.8)
trophy(bays[2] - 0.6, L1, 1.0)
stack(bays[2] + 1.0, L1)
books(bays[0], L0, 7)
stack(bays[1], L0)
books(bays[2], L0, 7)

# ============================================================ 7. DISPLAY PEDESTALS (x2) with velvet cushions + hero pieces
PM, PG, PV, PC = "VIPBooth_Pedestals_Mahogany", "VIPBooth_Pedestals_Gold", "VIPBooth_Pedestals_Velvet", "VIPBooth_Pedestals_Cream"
PEY = -3.6
for sx in (-1, 1):
    x = sx * 5.3
    B(PM, (3.0, 3.0, 0.4), (x, PEY, P + 0.2))
    B(PM, (2.6, 2.6, 3.4), (x, PEY, P + 2.1))
    B(PM, (3.0, 3.0, 0.4), (x, PEY, P + 4.0))
    B(PG, (2.7, 2.7, 0.1), (x, PEY, P + 3.75))
    B(PG, (3.04, 3.04, 0.06), (x, PEY, P + 0.42))
    FRAME_Y(PG, x, PEY - 1.33, P + 2.05, 1.8, 2.5, t=0.1)
    FRAME_Y(PG, x, PEY - 1.33, P + 2.05, 1.3, 2.0, t=0.05)
    FRAME_X(PG, x + sx * 1.33, PEY, P + 2.05, 1.8, 2.5, t=0.1)
    TOPZ = P + 4.2
    B(PV, (2.5, 2.5, 0.2), (x, PEY, TOPZ + 0.1))
    S(PV, 1.25, (x, PEY, TOPZ + 0.22), scale=(1, 1, 0.24), seg=10, rings=4)
    for cx in (-1, 1):
        for cy in (-1, 1):
            C(PG, 0.1, 0.3, (x + cx * 1.25, PEY + cy * 1.25, TOPZ - 0.05), seg=5, r2=0.02)  # tassel
    COLLIDE("Pedestal", (3.0, 4.2, 3.0), (x, PEY, P + 2.1))
HERO_Z = P + 4.2 + 0.42
clock(-5.3, HERO_Z, 1.25, y=PEY, case=PM)                      # mantel clock (left)
# big leather-bound book (right), lying at a slight angle with gold corners
bk = (5.3, PEY, HERO_Z + 0.2)
B("VIPBooth_Pedestals_Velvet", (1.5, 1.15, 0.4), bk, rot=(0, 0, 0.35))
B(PC, (1.42, 1.0, 0.3), (bk[0] + 0.05, bk[1] - 0.04, bk[2]), rot=(0, 0, 0.35))
B("VIPBooth_Pedestals_Velvet", (1.5, 1.15, 0.06), (bk[0], bk[1], bk[2] + 0.18), rot=(0, 0, 0.35))
for cx in (-1, 1):
    for cy in (-1, 1):
        ox = cx * 0.68 * math.cos(0.35) - cy * 0.5 * math.sin(0.35)
        oy = cx * 0.68 * math.sin(0.35) + cy * 0.5 * math.cos(0.35)
        B(PG, (0.18, 0.18, 0.44), (bk[0] + ox, bk[1] + oy, bk[2]), rot=(0, 0, 0.35))
B(PG, (0.4, 0.4, 0.04), (bk[0], bk[1], bk[2] + 0.22), rot=(0, 0, 0.35 + math.pi / 4))

# ============================================================ 8. STANCHIONS (brass posts, velvet ropes) framing the lane
STG, STR = "VIPBooth_Stanchions_Gold", "VIPBooth_Stanchions_Rope"
POSTS = []
for sx in (-1, 1):
    POSTS.append(((sx * 2.7, -D / 2 - 1.5), (sx * 4.4, -D / 2 - 3.9)))
for pair in POSTS:
    for (x, y) in pair:
        C(STG, 0.45, 0.12, (x, y, 0.06), seg=8)
        C(STG, 0.42, 0.28, (x, y, 0.26), seg=8, r2=0.14)
        C(STG, 0.09, 2.9, (x, y, 1.85), seg=6)
        S(STG, 0.2, (x, y, 3.38), seg=8, rings=4)
        COLLIDE("Stanchion", (0.5, 3.6, 0.5), (x, y, 1.8))
    (x0, y0), (x1, y1) = pair
    pts = []
    for k in range(9):
        t = k / 8
        pts.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 3.0 - 0.65 * math.sin(math.pi * t)))
    TUBE(STR, pts, 0.09, seg=6)
    for (x, y) in pair:
        C(STG, 0.13, 0.22, (x, y, 3.0), seg=6)

# ============================================================ 9. LANTERNS (wrought-gold brackets, glowing cores)
LG, LW = "VIPBooth_Lanterns_Gold", "VIPBooth_Lanterns_Glow"


def lantern(post, outward):
    px, py = post
    ox, oy = outward
    base = (px + ox * 0.45, py + oy * 0.45)
    B(LG, (0.3, 0.3, 0.7), (base[0], base[1], 7.85))                                   # wall plate
    end = (px + ox * 1.45, py + oy * 1.45)
    B(LG, (abs(ox) * 1.1 + 0.1, abs(oy) * 1.1 + 0.1, 0.1), ((base[0] + end[0]) / 2, (base[1] + end[1]) / 2, 8.15))
    B(LG, (abs(ox) * 0.7 + 0.07, abs(oy) * 0.7 + 0.07, 0.07), ((base[0] + end[0]) / 2 - ox * 0.15, (base[1] + end[1]) / 2 - oy * 0.15, 7.75),
      rot=(oy * 0.6, -ox * 0.6, 0))                                                      # diagonal brace
    x, y = end
    C(LG, 0.04, 0.3, (x, y, 7.97), seg=6)
    C(LG, 0.42, 0.35, (x, y, 7.62), seg=4, r2=0.06, rot=(0, 0, math.pi / 4))            # pyramid cap
    B(LG, (0.62, 0.62, 0.08), (x, y, 7.42))
    B(LW, (0.46, 0.46, 0.75), (x, y, 7.0))                                              # glowing core
    for cx in (-1, 1):
        for cy in (-1, 1):
            B(LG, (0.07, 0.07, 0.82), (x + cx * 0.25, y + cy * 0.25, 7.0))
    B(LG, (0.56, 0.56, 0.08), (x, y, 6.58))
    C(LG, 0.24, 0.22, (x, y, 6.43), seg=4, r2=0.05, rot=(0, 0, math.pi / 4))
    POINTS["lanterns"].append([x, y, 7.0])


for sx in (-1, 1):
    lantern((sx * PX, -PY), (sx, 0))      # outer side of each front post
    lantern((sx * PX, -PY), (0, -1))      # front face of each front post

# ============================================================ the shopkeeper's spot (behind the counter, facing the front)
POINTS["shopkeeper"] = {"feet": [0.0, 0.7, P], "faces": [0, -1, 0]}
POINTS["counter"] = {"center": [0, CY, P + 1.6], "size": [7.7, 3.2, 2.7]}

# ============================================================ BUILD OBJECTS + MATERIALS
objs = []
for key, bm in G.items():
    # no remove_doubles: welding touching pieces (swag ends, curtain caps) made them non-manifold and flipped faces
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(key + "_mesh")
    bm.to_mesh(mesh)
    bm.free()
    if len(mesh.polygons) == 0:
        continue
    o = bpy.data.objects.new(key, mesh)
    bpy.context.collection.objects.link(o)
    colname = key.rsplit("_", 1)[1]
    mat = bpy.data.materials.new("Mat_" + colname + "_" + key)
    mat.diffuse_color = c.hex_to_rgba(COL[colname])
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = c.hex_to_rgba(COL[colname])
    bsdf.inputs["Roughness"].default_value = {"Velvet": 0.85, "Rope": 0.85, "Cream": 0.6, "Gold": 0.28}.get(colname, 0.55)
    if colname in ("Gold", "Bronze"):
        bsdf.inputs["Metallic"].default_value = 0.85
    if colname == "Glow":
        bsdf.inputs["Emission Color"].default_value = c.hex_to_rgba(COL[colname])
        bsdf.inputs["Emission Strength"].default_value = 3.5
    o.data.materials.append(mat)
    objs.append(o)

tris = 0
bounds = {}
for o in objs:
    o.data.calc_loop_triangles()
    tris += len(o.data.loop_triangles)
    vs = [v.co for v in o.data.vertices]
    mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    bounds[o.name] = {"center": list((mn + mx) / 2), "size": list(mx - mn), "tris": len(o.data.loop_triangles)}
print("TOTAL", tris, "tris,", len(objs), "objects")
for name, b in sorted(bounds.items()):
    print(f"  {name}: {b['tris']} tris")
POINTS["objects"] = bounds
os.makedirs(c.OUT_MODELS, exist_ok=True)
os.makedirs(c.OUT_PREVIEWS, exist_ok=True)
c.export_glb(os.path.join(c.OUT_MODELS, "VIPCollectorsCorner.glb"), objs)
with open(os.path.join(c.OUT_MODELS, "VIPCollectorsCorner_points.json"), "w") as f:
    json.dump(POINTS, f, indent=1)

# ============================================================ PREVIEWS
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "STUDIO"
sc.display.shading.color_type = "MATERIAL"
sc.display.shading.show_shadows = True
sc.display.shading.shadow_intensity = 0.3
sc.render.resolution_x, sc.render.resolution_y = 1400, 800
w = bpy.data.worlds.new("W")
w.color = (0.86, 0.88, 0.9)
sc.world = w
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
bpy.context.collection.objects.link(cam)
sc.camera = cam


def shot(name, loc, target, lens):
    cam.data.lens = lens
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(c.OUT_PREVIEWS, name)
    bpy.ops.render.render(write_still=True)


shot("VIPCollectorsCorner_front.png", (10, -30, 9), (0, 0, 6), 35)
shot("VIPCollectorsCorner_straight.png", (0, -28, 6), (0, 0, 6.5), 35)
print("done")
