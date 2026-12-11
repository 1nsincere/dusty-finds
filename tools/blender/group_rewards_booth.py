"""Dusty Finds: the "Group Rewards" booth in the Warehouse market hall, in front of the Skins Booth (Blender 5.x, headless).

Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/group_rewards_booth.py
Writes assets/models/GroupRewardsBooth.glb, assets/models/GroupRewardsBooth_points.json (spots the Studio setup needs:
lantern cores, the sign face, the steward's spot, the 4 reward showcase plinths + their plaques, collision boxes) and
assets/previews/GroupRewardsBooth_*.png (git-ignored).

Made from Sean's reference picture (assets/models/Group rewards.png), 2026-12-08: warm walnut booth with royal sapphire
scalloped awnings (gold fringe), an arched "Group Rewards" sign crowned with a golden gift box and a glowing star, tied-back
sapphire drapes, a gold-panel counter with a ledger, a gilded tome and a brass register, back shelves with books, two
hanging lanterns, a sapphire carpet runner with gold stars, six brass stanchions with sapphire ropes.
Sean's change (2026-12-08): the reference's two side pedestals (chest + crates) became FOUR reward showcase plinths flanking
the carpet. They are empty here: GroupRewardController puts the REAL rewards on them (the Shop Insider title nameplate,
the Insider pedestal skin, the reward crate, a $ cash pile) read from Config/GroupReward, so they always match the reward.

Studs, Z up, ground z = 0, centred on x = 0; the booth's FRONT faces -Y (the glTF export turns that into +Z in Studio).
Booth 15 x 9.5 (platform), sign top ~13.9; with the carpet + plinths the whole set is 15 x ~18.5.
Objects are "GroupBooth_<Piece>_<Colour>": one MeshPart each, one colour each, so Studio sets Color / Material by the last
word (Glow -> Neon). The sign face and plinth plaques are left flat for SurfaceGui text (crisper than mesh letters).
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
    "Walnut": "4E2D18",       # structure, counter, shelves, plinths, sign backing
    "WalnutLight": "6B4226",  # floorboards
    "Sapphire": "1E3C8E",     # awnings, drapes, carpet, plinth cloths
    "Gold": "E5B43B",         # trims, gift, fringe, posts, register
    "Glow": "FFD55A",         # star, lantern cores, glowing coins (Neon in Studio)
    "Cream": "F5E6C8",        # ledger pages
    "Leather": "7A3B22",      # book covers
    "Rope": "2A52B8",         # stanchion ropes (a brighter blue than the velvet)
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


def PRISM_Z(key, pts, z0, z1):
    """Flat shape drawn in x-y (pts), extruded up from z0 to z1 (carpet stars)."""
    bm = bm_for(key)
    a = [bm.verts.new((x, y, z0)) for x, y in pts]
    b = [bm.verts.new((x, y, z1)) for x, y in pts]
    bm.faces.new(list(reversed(a)))
    bm.faces.new(b)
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


def STAR(key, cx, cy, z, r, thick=0.03, points=4, inner=0.38):
    pts = []
    for k in range(points * 2):
        a = math.pi / 2 + k * math.pi / points
        rr = r if k % 2 == 0 else r * inner
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    PRISM_Z(key, pts, z, z + thick)


def STAR_Y(key, cx, y, cz, r, depth=0.08, points=4, inner=0.38):
    """A 4-point star on a front face (drawn in x-z)."""
    pts = []
    for k in range(points * 2):
        a = math.pi / 2 + k * math.pi / points
        rr = r if k % 2 == 0 else r * inner
        pts.append((cx + math.cos(a) * rr, cz + math.sin(a) * rr))
    PRISM(key, pts, y - depth, y)


POINTS = {"lanterns": [], "collision": [], "showcase": []}


def COLLIDE(name, size, loc):
    POINTS["collision"].append({"name": name, "size": list(size), "center": list(loc)})


# ------------------------------------------------------------------ dimensions
W, D = 15.0, 9.5           # platform
P = 0.4                    # platform top
PX, PY = 6.8, 4.0          # corner post centres (+-)
FASCIA0, FASCIA1 = 8.4, 9.4
ROOF_Z = 9.4               # flat roof deck under the awnings / sign

# ============================================================ 1. BASE PLATFORM (stepped walnut)
B("GroupBooth_Base_WalnutLight", (W - 0.6, D - 0.6, P), (0, 0, P / 2))
for s in (-1, 1):
    B("GroupBooth_Base_Walnut", (W, 0.4, P + 0.06), (0, s * (D / 2 - 0.2), (P + 0.06) / 2))
    B("GroupBooth_Base_Walnut", (0.4, D - 0.8, P + 0.06), (s * (W / 2 - 0.2), 0, (P + 0.06) / 2))
k = -D / 2 + 1.1
while k < D / 2 - 0.6:                                                                  # plank seams
    B("GroupBooth_Base_Walnut", (W - 0.8, 0.06, 0.03), (0, k, P + 0.005))
    k += 0.9
B("GroupBooth_Base_Walnut", (W + 0.3, 0.9, 0.2), (0, -D / 2 - 0.45, 0.1))                # front step
B("GroupBooth_Base_Gold", (W + 0.3, 0.08, 0.05), (0, -D / 2 - 0.9, 0.2))
B("GroupBooth_Base_Gold", (W + 0.05, 0.08, 0.05), (0, -D / 2 - 0.02, P + 0.06))
COLLIDE("Platform", (W, P, D), (0, 0, P / 2))
COLLIDE("Step", (W + 0.3, 0.2, 0.9), (0, -D / 2 - 0.45, 0.1))

# ============================================================ 2. POSTS (carved capitals), SIDE WALLS, FASCIA, ROOF
FR, FG = "GroupBooth_Structure_Walnut", "GroupBooth_Structure_Gold"
for sx in (-1, 1):
    for sy in (-1, 1):
        x, y = sx * PX, sy * PY
        B(FR, (1.3, 1.3, 0.6), (x, y, P + 0.3))                                          # stepped plinth
        B(FR, (1.05, 1.05, 0.25), (x, y, P + 0.72))
        B(FR, (0.85, 0.85, FASCIA0 - P), (x, y, (FASCIA0 + P) / 2))
        B(FG, (0.95, 0.95, 0.12), (x, y, P + 0.92))
        B(FG, (0.95, 0.95, 0.12), (x, y, 3.8))
        B(FR, (1.15, 1.15, 0.35), (x, y, FASCIA0 - 0.2))                                  # capital
        B(FG, (1.2, 1.2, 0.08), (x, y, FASCIA0 - 0.42))
        COLLIDE("Post", (0.9, FASCIA0 - P, 0.9), (x, y, (FASCIA0 + P) / 2))
    # closed side walls (the booth is a little shop) with a gold-framed panel each
    x = sx * PX
    B(FR, (0.3, 2 * PY - 0.8, FASCIA0 - P), (x, 0, (FASCIA0 + P) / 2))
    for yc in (-1.6, 1.6):
        B(FG, (0.06, 2.6, 0.08), (x + sx * 0.18, yc, P + 3.2))
        B(FG, (0.06, 2.6, 0.08), (x + sx * 0.18, yc, P + 0.9))
        B(FG, (0.06, 0.08, 2.3), (x + sx * 0.18, yc - 1.26, P + 2.05))
        B(FG, (0.06, 0.08, 2.3), (x + sx * 0.18, yc + 1.26, P + 2.05))
    COLLIDE("SideWall", (0.4, FASCIA0 - P, 2 * PY - 0.8), (x, 0, (FASCIA0 + P) / 2))
# fascia beams all round; the front one carries a carved band with gold scrollwork
for sy in (-1, 1):
    B(FR, (2 * PX + 1.1, 0.7, FASCIA1 - FASCIA0), (0, sy * PY, (FASCIA0 + FASCIA1) / 2))
for sx in (-1, 1):
    B(FR, (0.7, 2 * PY, FASCIA1 - FASCIA0), (sx * PX, 0, (FASCIA0 + FASCIA1) / 2))
B(FG, (2 * PX + 1.1, 0.08, 0.08), (0, -PY - 0.37, FASCIA0 + 0.1))
B(FG, (2 * PX + 1.1, 0.08, 0.08), (0, -PY - 0.37, FASCIA1 - 0.1))
B("GroupBooth_Structure_Walnut", (2 * PX + 1.6, 2 * PY + 1.6, 0.35), (0, 0, ROOF_Z + 0.17))  # roof deck
B(FG, (2 * PX + 1.65, 0.08, 0.08), (0, -PY - 0.82, ROOF_Z + 0.3))
COLLIDE("Roof", (2 * PX + 1.6, 0.4, 2 * PY + 1.6), (0, 0, ROOF_Z + 0.17))

# ============================================================ 3. SAPPHIRE AWNINGS (front + sides), scalloped with gold fringe
AV, AG = "GroupBooth_Awnings_Sapphire", "GroupBooth_Awnings_Gold"
A_TOP, A_LOW, A_OUT = FASCIA0 + 0.5, 7.2, 1.9                                            # hinge height, lip height, how far out
a_slope = math.atan2(A_TOP - A_LOW, A_OUT)
a_len = math.hypot(A_OUT, A_TOP - A_LOW)


def scallops_y(x0, x1, y, ztop, n, depth=0.55, thick=0.12):
    """A valance of n rounded scallops hanging below ztop on a front face (drawn in x-z), gold fringe under each."""
    w = (x1 - x0) / n
    for i in range(n):
        cx = x0 + w * (i + 0.5)
        pts = [(cx - w / 2, ztop)]
        for k in range(7):
            a = math.pi + k * math.pi / 6
            pts.append((cx + math.cos(a) * w / 2, ztop - 0.25 + math.sin(a) * depth))
        pts.append((cx + w / 2, ztop))
        PRISM(AV, pts, y - thick, y)
        rim = [(cx - w / 2, ztop)]
        for k in range(7):
            a = math.pi + k * math.pi / 6
            rim.append((cx + math.cos(a) * (w / 2 + 0.02), ztop - 0.25 + math.sin(a) * (depth + 0.14)))
        rim.append((cx + w / 2, ztop))
        PRISM(AG, rim, y - thick + 0.03, y + 0.05)                                         # gold rim peeks out under the curve
        jx = cx + w / 2
        C(AG, 0.04, 0.35, (jx, y - thick / 2, ztop - 0.45), seg=5)                         # tassel at the join
        S(AG, 0.1, (jx, y - thick / 2, ztop - 0.68), scale=(1, 1, 1.3), seg=6, rings=3)


def scallops_x(y0, y1, x, ztop, n, depth=0.5, thick=0.12, out=1):
    w = (y1 - y0) / n
    for i in range(n):
        cy = y0 + w * (i + 0.5)
        pts = [(cy - w / 2, ztop)]
        for k in range(7):
            a = math.pi + k * math.pi / 6
            pts.append((cy + math.cos(a) * w / 2, ztop - 0.25 + math.sin(a) * depth))
        pts.append((cy + w / 2, ztop))
        PRISM_X(AV, pts, x, x + out * thick)
        rim = [(cy - w / 2, ztop)]
        for k in range(7):
            a = math.pi + k * math.pi / 6
            rim.append((cy + math.cos(a) * (w / 2 + 0.02), ztop - 0.25 + math.sin(a) * (depth + 0.14)))
        rim.append((cy + w / 2, ztop))
        PRISM_X(AG, rim, x - out * 0.05, x + out * (thick - 0.03))
        jy = cy + w / 2
        C(AG, 0.04, 0.35, (x + out * thick / 2, jy, ztop - 0.45), seg=5)
        S(AG, 0.1, (x + out * thick / 2, jy, ztop - 0.68), scale=(1, 1, 1.3), seg=6, rings=3)


# front awning: two panels split by the sign brackets, like the reference (left, centre-wide, right)
FRONT_Y = -PY - 0.4
B(AV, (2 * PX + 1.0, a_len, 0.18), (0, FRONT_Y - A_OUT / 2, (A_TOP + A_LOW) / 2), rot=(-a_slope, 0, 0))
B(AG, (2 * PX + 1.0, 0.12, 0.12), (0, FRONT_Y - A_OUT - 0.02, A_LOW + 0.02))
scallops_y(-PX - 0.5, PX + 0.5, FRONT_Y - A_OUT + 0.06, A_LOW + 0.05, 9)
for sx in (-1, 1):
    # side awnings, shorter, angled outward
    xs = sx * (PX + 0.4)
    B(AV, (a_len, 2 * PY - 0.6, 0.18), (xs + sx * A_OUT / 2, 0.3, (A_TOP + A_LOW) / 2), rot=(0, sx * a_slope, 0))
    B(AG, (0.12, 2 * PY - 0.6, 0.12), (xs + sx * (A_OUT + 0.02), 0.3, A_LOW + 0.02))
    scallops_x(-PY + 0.6, PY, xs + sx * (A_OUT - 0.06), A_LOW + 0.05, 4, out=sx)
    # iron awning arms from the posts
    B(FG, (0.08, 0.08, 2.0), (sx * PX, -PY - 1.0, A_LOW + 0.55), rot=(-0.95, 0, 0))

# ============================================================ 4. ARCHED SIGN + GOLDEN GIFT + GLOWING STAR
SIGN_W, SIGN_H, SIGN_Z0 = 9.4, 1.9, ROOF_Z + 0.4
SY0, SY1 = -PY - 0.95, -PY - 0.6
ARCH = 1.15                                                                              # how much the middle rises


def arched(w, h, z0, grow=0.0):
    """Board outline: straight bottom, short sides with a scroll step, a raised arch in the middle of the top."""
    w, h = w + 2 * grow, h + 2 * grow
    z0 -= grow
    pts = [(-w / 2, z0), (w / 2, z0), (w / 2, z0 + h - 0.35), (w / 2 - 0.35, z0 + h)]
    n = 10
    for k in range(n + 1):                                                               # the arch, right -> left
        t = k / n
        x = (w / 2 - 0.35) - t * (w - 0.7)
        # flat shoulders, then a raised arch over the middle half (the gift sits on it)
        u = (t - 0.22) / 0.56
        z = z0 + h + (ARCH * math.sin(math.pi * u) ** 0.7 if 0 < u < 1 else 0)
        pts.append((x, z))
    pts.append((-w / 2, z0 + h - 0.35))
    # remove the duplicate first arch point (same as the corner)
    out = []
    for p in pts:
        if not out or (abs(out[-1][0] - p[0]) > 1e-4 or abs(out[-1][1] - p[1]) > 1e-4):
            out.append(p)
    return out


PRISM("GroupBooth_Sign_Gold", arched(SIGN_W, SIGN_H, SIGN_Z0, grow=0.16), SY0 + 0.1, SY1)
PRISM("GroupBooth_Sign_Walnut", arched(SIGN_W, SIGN_H, SIGN_Z0), SY0, SY1 - 0.05)
for sx in (-1, 1):                                                                       # carved scrolls each side of the gift
    for i in range(4):
        a = i * 0.6
        B("GroupBooth_Sign_Gold", (0.55, 0.06, 0.09), (sx * (2.05 + 0.35 * math.cos(a)), SY0 - 0.02, SIGN_Z0 + SIGN_H + 0.05 + 0.25 * math.sin(a)), rot=(0, sx * a, 0))
    B("GroupBooth_Sign_Gold", (0.16, 0.9, 0.16), (sx * 3.4, SY1 + 0.4, SIGN_Z0 + 0.4))   # brackets back to the roof
# the gift box: gold box, ribbon cross, a bow, and the glowing four-point star on its face
GX, GZ, GS = 0.0, SIGN_Z0 + SIGN_H + ARCH - 0.25, 1.75
GYC = (SY0 + SY1) / 2 - 0.05
B("GroupBooth_Gift_Gold", (GS, 1.2, GS * 0.85), (GX, GYC, GZ + GS * 0.425))
B("GroupBooth_Gift_Gold", (GS + 0.2, 1.32, 0.3), (GX, GYC, GZ + GS * 0.85 + 0.12))        # lid
B("GroupBooth_Gift_Walnut", (0.24, 1.36, GS * 0.85 + 0.4), (GX, GYC, GZ + GS * 0.47))    # ribbon (dark, reads on gold)
for sx in (-1, 1):
    S("GroupBooth_Gift_Gold", 0.36, (GX + sx * 0.38, GYC, GZ + GS * 0.85 + 0.5), scale=(1.25, 0.6, 0.85), seg=8, rings=4)  # bow loops
S("GroupBooth_Gift_Gold", 0.18, (GX, GYC, GZ + GS * 0.85 + 0.45), seg=8, rings=4)
STAR_Y("GroupBooth_Gift_Glow", GX, GYC - 0.62, GZ + GS * 0.4, 0.55, depth=0.06)
for sx, sz, r in ((-1.4, 0.55, 0.2), (1.35, 0.9, 0.16), (-0.9, 1.45, 0.12), (1.0, 1.6, 0.14)):  # little sparkle stars
    STAR_Y("GroupBooth_Gift_Glow", GX + sx, SY0 - 0.02, GZ + sz, r, depth=0.05)
POINTS["sign"] = {"center": [0, SY0 - 0.02, SIGN_Z0 + SIGN_H / 2 - 0.05], "size": [SIGN_W - 0.8, SIGN_H - 0.5]}
POINTS["beacon"] = [0, GYC, GZ + GS + 1.6]                                                  # the floating "FREE REWARD" sign

# ============================================================ 5. TIED-BACK SAPPHIRE DRAPES
DV, DG = "GroupBooth_Drapes_Sapphire", "GroupBooth_Drapes_Gold"


def curtain(anchor, spread, depth_axis):
    ax, ay = anchor
    sx, sy = spread
    dx, dy = depth_axis
    secs = [(FASCIA0, 1.7, 0.3), (6.6, 1.4, 0.38), (5.0, 0.95, 0.42), (4.0, 0.48, 0.4), (3.55, 0.58, 0.42),
            (2.2, 0.95, 0.46), (P + 0.05, 1.2, 0.46)]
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
    sash = []
    for z in (3.65, 3.95):
        w, d = 0.58, 0.48
        cx, cy = ax + sx * w / 2, ay + sy * w / 2
        sash.append([(cx + sx * math.cos(k * math.tau / 8) * w / 2 + dx * math.sin(k * math.tau / 8) * d / 2,
                      cy + sy * math.cos(k * math.tau / 8) * w / 2 + dy * math.sin(k * math.tau / 8) * d / 2, z) for k in range(8)])
    LOFT(DG, sash)
    tx, ty = ax + sx * 0.58, ay + sy * 0.58
    C(DG, 0.06, 0.45, (tx, ty, 3.55), seg=6)
    C(DG, 0.15, 0.42, (tx, ty, 3.12), seg=8, r2=0.05)


for s in (-1, 1):
    curtain((s * (PX - 0.45), -PY - 0.1), (-s, 0), (0, 1))

# ============================================================ 6. COUNTER (gold filigree panels) + LEDGER, TOME, REGISTER
CO, CG = "GroupBooth_Counter_Walnut", "GroupBooth_Counter_Gold"
CY = -1.6
CW = 10.5
B(CO, (CW, 2.8, 0.3), (0, CY, P + 0.15))
B(CO, (CW - 0.3, 2.5, 2.8), (0, CY, P + 1.7))
B(CO, (CW + 0.3, 3.0, 0.3), (0, CY, P + 3.25))
B(CG, (CW + 0.32, 3.02, 0.08), (0, CY, P + 3.06))
front = CY - 1.25 - 0.03
for xc in (-3.35, 0.0, 3.35):
    FRAME_Y(CG, xc, front, P + 1.65, 2.8, 2.0, t=0.12)
    FRAME_Y(CG, xc, front, P + 1.65, 2.2, 1.45, t=0.06)
    STAR_Y(CG, xc, front, P + 1.65, 0.32, depth=0.06)                                     # filigree centre
for sx in (-1, 1):
    B(CG, (0.1, 2.56, 2.8), (sx * (CW / 2 - 0.12), CY, P + 1.7))
COLLIDE("Counter", (CW + 0.3, 3.4, 3.0), (0, CY, P + 1.7))
TOP = P + 3.4
# open ledger (left of centre): two cream pages in a leather cover
B("GroupBooth_Counter_Leather", (1.9, 1.3, 0.08), (-1.6, CY - 0.2, TOP + 0.04), rot=(0, 0, 0.1))
for sx in (-1, 1):
    B("GroupBooth_Counter_Cream", (0.85, 1.15, 0.1), (-1.6 + sx * 0.47, CY - 0.2, TOP + 0.12), rot=(0, sx * 0.08, 0.1))
# gilded tome standing at the left end, leaning
B("GroupBooth_Counter_Leather", (1.1, 0.35, 1.4), (-4.1, CY + 0.2, TOP + 0.7), rot=(0, 0.15, 0))
FRAME_Y(CG, -4.1, CY + 0.02, TOP + 0.7, 0.95, 1.25, t=0.06, d=0.04)
STAR_Y(CG, -4.1, CY + 0.02, TOP + 0.7, 0.22, depth=0.04)
B("GroupBooth_Counter_Leather", (0.9, 0.7, 0.25), (-0.1, CY + 0.3, TOP + 0.13))          # a small closed book
B(CG, (0.92, 0.04, 0.05), (-0.1, CY - 0.06, TOP + 0.16))
# brass register (right)
RG = CG
B(RG, (1.6, 1.15, 0.55), (2.6, CY + 0.15, TOP + 0.275))
B(RG, (1.4, 0.65, 0.32), (2.6, CY + 0.32, TOP + 0.7), rot=(-0.35, 0, 0))
B(CO, (0.85, 0.16, 0.42), (2.6, CY + 0.6, TOP + 1.08))                                   # display window
B(RG, (0.95, 0.2, 0.08), (2.6, CY + 0.6, TOP + 1.33))
for i in range(3):
    for j in range(2):
        B(CO, (0.2, 0.16, 0.08), (2.27 + i * 0.33, CY + 0.18 + j * 0.22, TOP + 0.6 + j * 0.09), rot=(-0.35, 0, 0))
B(CO, (1.62, 0.06, 0.08), (2.6, CY - 0.44, TOP + 0.2))

# ============================================================ 7. BACK SHELVES with books
SH, SG, SB, SV = "GroupBooth_Shelving_Walnut", "GroupBooth_Shelving_Gold", "GroupBooth_Shelving_Leather", "GroupBooth_Shelving_Sapphire"
BY, BW, BD, BH = 3.5, 12.6, 1.4, 7.4
BF = BY - BD / 2
B(SH, (BW, 0.2, BH), (0, BY + BD / 2 - 0.1, P + BH / 2))
B(SH, (BW, BD, 0.4), (0, BY, P + 0.2))
B(SH, (BW + 0.3, BD + 0.2, 0.35), (0, BY, P + BH - 0.17))
B(SG, (BW + 0.32, 0.06, 0.07), (0, BF - 0.1, P + BH - 0.32))
for xs in (-BW / 2 + 0.15, -BW / 6, BW / 6, BW / 2 - 0.15):
    B(SH, (0.25, BD, BH), (xs, BY, P + BH / 2))
LEVELS = [P + 0.4]
for zs in (P + 2.6, P + 4.8):
    B(SH, (BW - 0.3, BD - 0.1, 0.14), (0, BY + 0.05, zs))
    B(SG, (BW - 0.3, 0.05, 0.06), (0, BF - 0.02, zs - 0.02))
    LEVELS.append(zs + 0.07)
COLLIDE("Shelving", (BW, BH, BD), (0, BY, P + BH / 2))


def books(x, z, n):
    w = 0.28
    x0 = x - n * w / 2
    for i in range(n):
        h = 1.05 + (i % 3) * 0.17
        key = SV if i % 3 == 0 else SB
        B(key, (w - 0.03, 0.85, h), (x0 + w / 2 + i * w, BY + 0.05, z + h / 2))
        B(SG, (w - 0.02, 0.02, 0.06), (x0 + w / 2 + i * w, BY - 0.38, z + h * 0.78))


for xb in (-BW / 3, 0.0, BW / 3):
    for lv in LEVELS:
        books(xb + (0.25 if lv == LEVELS[1] else -0.2), lv, 6 if lv != LEVELS[1] else 5)

# ============================================================ 8. LANTERNS (wrought gold, glowing cores) on the front posts
LG, LW = "GroupBooth_Lanterns_Gold", "GroupBooth_Lanterns_Glow"


def lantern(post, outward):
    px, py = post
    ox, oy = outward
    base = (px + ox * 0.43, py + oy * 0.43)
    B(LG, (0.28, 0.28, 0.65), (base[0], base[1], 6.85))
    end = (px + ox * 1.35, py + oy * 1.35)
    B(LG, (abs(ox) * 1.0 + 0.09, abs(oy) * 1.0 + 0.09, 0.09), ((base[0] + end[0]) / 2, (base[1] + end[1]) / 2, 7.12))
    x, y = end
    C(LG, 0.04, 0.28, (x, y, 6.95), seg=6)
    C(LG, 0.4, 0.33, (x, y, 6.62), seg=4, r2=0.06, rot=(0, 0, math.pi / 4))
    B(LG, (0.58, 0.58, 0.08), (x, y, 6.43))
    B(LW, (0.44, 0.44, 0.72), (x, y, 6.03))
    for cx in (-1, 1):
        for cy in (-1, 1):
            B(LG, (0.07, 0.07, 0.78), (x + cx * 0.24, y + cy * 0.24, 6.03))
    B(LG, (0.52, 0.52, 0.08), (x, y, 5.63))
    C(LG, 0.22, 0.2, (x, y, 5.5), seg=4, r2=0.05, rot=(0, 0, math.pi / 4))
    POINTS["lanterns"].append([x, y, 6.03])


for sx in (-1, 1):
    lantern((sx * PX, -PY), (0, -1))

# ============================================================ 9. CARPET RUNNER (sapphire, gold border, gold stars)
CV, CGD = "GroupBooth_Carpet_Sapphire", "GroupBooth_Carpet_Gold"
CW_, CL = 5.5, 8.0
CY0 = -D / 2 - 0.9                                                                       # starts at the step
CYC = CY0 - CL / 2
B(CV, (CW_, CL, 0.08), (0, CYC, 0.04))
for sx in (-1, 1):
    B(CGD, (0.14, CL, 0.1), (sx * (CW_ / 2 - 0.25), CYC, 0.05))
B(CGD, (CW_ - 0.5, 0.14, 0.1), (0, CY0 - CL + 0.25, 0.05))
for (x, y, r) in ((-1.2, CYC + 2.6, 0.22), (1.0, CYC + 1.2, 0.16), (-0.6, CYC - 0.6, 0.2), (1.3, CYC - 2.0, 0.24),
                  (-1.3, CYC - 3.2, 0.15), (0.2, CYC + 3.3, 0.14)):
    STAR(CGD, x, y, 0.08, r, thick=0.03)

# ============================================================ 10. STANCHIONS: 3 brass posts per side, sapphire ropes
STG, STR = "GroupBooth_Stanchions_Gold", "GroupBooth_Stanchions_Rope"
SXP = CW_ / 2 + 0.55
SYS = (CY0 - 0.6, CY0 - 0.6 - (CL - 1.2) / 2, CY0 - CL + 0.6)
for sx in (-1, 1):
    pts = [(sx * SXP, y) for y in SYS]
    for (x, y) in pts:
        C(STG, 0.42, 0.1, (x, y, 0.05), seg=6)
        C(STG, 0.38, 0.25, (x, y, 0.22), seg=6, r2=0.13)
        C(STG, 0.08, 2.7, (x, y, 1.7), seg=6)
        S(STG, 0.19, (x, y, 3.15), seg=6, rings=4)
        C(STG, 0.12, 0.2, (x, y, 2.8), seg=6)
        COLLIDE("Stanchion", (0.5, 3.4, 0.5), (x, y, 1.7))
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        rope = []
        for k in range(9):
            t = k / 8
            rope.append((x0, y0 + (y1 - y0) * t, 2.8 - 0.6 * math.sin(math.pi * t)))
        TUBE(STR, rope, 0.09, seg=6)

# ============================================================ 11. REWARD SHOWCASE: 4 plinths flanking the carpet
# They stand outside the ropes, plaques facing the walk-up lane's front (-Y). GroupRewardController puts the real rewards
# on top (models scaled to fit `fit`), and writes the plaque text, both from Config/GroupReward.
PW, PSAP, PGD = "GroupBooth_Showcase_Walnut", "GroupBooth_Showcase_Sapphire", "GroupBooth_Showcase_Gold"
PLX = SXP + 2.25                                                                         # plinth centre x (outside the ropes)
SHOW = [
    # name, x, y, plinth height, footprint, the fit box for the reward on top (w, h, d)
    ("Skin", -PLX, CY0 - 1.9, 0.7, 3.2, (2.9, 5.0, 2.9)),      # low velvet stage: the pedestal skin stands on it
    ("Title", -PLX, CY0 - 6.0, 2.8, 2.4, (3.6, 1.2, 0.2)),     # gold stand: the nameplate floats above it
    ("Crate", PLX, CY0 - 1.9, 2.8, 2.6, (2.2, 2.2, 2.2)),      # the real crate box
    ("Cash", PLX, CY0 - 6.0, 2.4, 2.4, (2.0, 1.4, 2.0)),       # coins + bills (modelled here) + the amount on the plaque
]
for name, x, y, h, f, fit in SHOW:
    B(PW, (f + 0.3, f + 0.3, 0.3), (x, y, 0.15))                                         # foot
    B(PW, (f, f, h - 0.5), (x, y, 0.3 + (h - 0.5) / 2))                                  # body
    B(PW, (f + 0.3, f + 0.3, 0.25), (x, y, h - 0.07))                                    # top slab
    B(PGD, (f + 0.32, f + 0.32, 0.06), (x, y, h - 0.22))
    B(PGD, (f + 0.32, f + 0.32, 0.05), (x, y, 0.32))
    # sapphire cloth draped over the top, gold tassels on the corners (as on the reference's pedestals)
    B(PSAP, (f + 0.4, f + 0.4, 0.12), (x, y, h + 0.1))
    for sx2 in (-1, 1):
        B(PSAP, (0.08, f + 0.4, 0.7), (x + sx2 * (f / 2 + 0.2), y, h - 0.25))
        B(PSAP, (f + 0.4, 0.08, 0.7), (x, y + sx2 * (f / 2 + 0.2), h - 0.25))
        for sy2 in (-1, 1):
            C(PGD, 0.09, 0.35, (x + sx2 * (f / 2 + 0.22), y + sy2 * (f / 2 + 0.22), h - 0.72), seg=5, r2=0.02)
    # the plaque: a gold frame on the front face, its walnut centre left flat for the SurfaceGui
    py = y - f / 2 - 0.02
    pz = 0.3 + (h - 0.5) / 2 if h > 1.2 else h * 0.5
    ph = min(1.0, h - 0.7) if h > 1.2 else 0.36
    FRAME_Y(PGD, x, py, pz, f - 0.25, ph + 0.14, t=0.08, d=0.05)
    POINTS["showcase"].append({
        "name": name,
        "top": [x, y, h + 0.16],
        "fit": list(fit),
        "plaque": {"center": [x, py - 0.03, pz], "size": [f - 0.45, ph]},
    })
    COLLIDE("Plinth" + name, (f + 0.4, h + 0.2, f + 0.4), (x, y, (h + 0.2) / 2))

# the cash pile on the Cash plinth: gold coin stacks + glowing loose coins + two bill bundles
cash = next(s for s in SHOW if s[0] == "Cash")
cx, cy, ch = cash[1], cash[2], cash[3] + 0.16
for (ox, oy, n) in ((-0.5, 0.2, 6), (0.15, -0.35, 4), (0.55, 0.35, 8), (-0.2, 0.55, 3)):
    hgt = n * 0.11                                                                        # one solid stack (cheap)
    C("GroupBooth_Showcase_Gold", 0.32, hgt, (cx + ox, cy + oy, ch + hgt / 2), seg=10)
for (ox, oy) in ((-0.75, -0.55), (0.75, -0.6), (0.0, -0.75)):
    C("GroupBooth_Showcase_Glow", 0.3, 0.08, (cx + ox, cy + oy, ch + 0.06), rot=(0.25, 0.1, 0), seg=10)
for i, (ox, oy, rz) in enumerate(((-0.1, 0.15, 0.3), (0.35, -0.05, -0.2))):
    B("GroupBooth_Showcase_Sage", (1.1, 0.55, 0.22), (cx + ox, cy + oy, ch + 0.95 + i * 0.22), rot=(0, 0, rz))
    B("GroupBooth_Showcase_Gold", (0.18, 0.57, 0.24), (cx + ox, cy + oy, ch + 0.95 + i * 0.22), rot=(0, 0, rz))
COL["Sage"] = "4F8A55"                                                                    # the bills

# ============================================================ the steward's spot (behind the counter, facing the front)
POINTS["steward"] = {"feet": [0.0, 0.6, P], "faces": [0, -1, 0]}
POINTS["counter"] = {"center": [0, CY, P + 1.7], "size": [CW + 0.3, 3.4, 3.0]}

# ============================================================ BUILD OBJECTS + MATERIALS
objs = []
for key, bm in G.items():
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
    bsdf.inputs["Roughness"].default_value = {"Sapphire": 0.82, "Rope": 0.82, "Cream": 0.65, "Gold": 0.28}.get(colname, 0.55)
    if colname == "Gold":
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
c.export_glb(os.path.join(c.OUT_MODELS, "GroupRewardsBooth.glb"), objs)
with open(os.path.join(c.OUT_MODELS, "GroupRewardsBooth_points.json"), "w") as f:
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


shot("GroupRewardsBooth_front.png", (14, -34, 11), (0, -4, 5.5), 35)
shot("GroupRewardsBooth_straight.png", (0, -36, 7), (0, -4, 6.5), 35)
print("done")
