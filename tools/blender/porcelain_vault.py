"""Porcelain & Silk Vault crate, all 6 items in one batch (docs/item-specs.md, section "Porcelain & Silk Vault").
CeladonIncenseCenser (Epic 6/10, Replace Lid), LacqueredKotoZither (Epic 6/10, Reassemble String),
KintsugiMoonJar (Legendary 8/10, Reassemble Shard), VaseOfAThousandKoi (Mythic 9/10, Reassemble Koi),
ImperialJadeCicada (Secret 9.5/10, Replace Wing), CelestialDragonClepsydra (Relic 10/10, Reassemble Valve).
Reuses the kit + batch runner from clockwork_crate.py. Writes assets/models/porcelain_vault_wrap_configs.lua.
Run all:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/porcelain_vault.py
Run one:  ... --python tools/blender/porcelain_vault.py -- KintsugiMoonJar
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from clockwork_crate import *  # noqa: E402,F401,F403
from clockwork_crate import PALETTE, PI, BR, CH, DB, EN, PA, WD, main  # noqa: E402

PALETTE.update({"celadon": "8DB5A0", "porcelain": "EEF0EA", "cobalt": "23468C", "jade": "5E9E7A",
                "lacquer": "1B1F2A", "vermilion": "C8452C", "silk": "A8505F"})
GL = (0.1, 0.08)
PO = (0.05, 0.12)  # glazed porcelain
JD = (0.1, 0.18)   # polished jade


def build_censer():
    """Celadon Incense Censer, Epic 6/10. Celadon tripod bowl with brass feet and handles, pierced-look Lid (Replace)
    with a jade lion finial, on a walnut stand. ~2.0 wide."""
    P = []
    P.append(part(box("a", (2.0, 2.0, 0.16), (0, 0, 0.08)), "Plinth", "walnut", WD, bevel=0.04, subsurf=1))
    body = lathe("b", [(0, 0), (0.45, 0), (0.75, 0.12), (0.88, 0.35), (0.85, 0.6), (0.72, 0.72), (0.0, 0.72)], steps=56)
    body.location = (0, 0, 0.48)
    P.append(part(body, "Body", "celadon", PO))
    feet = []
    for i in range(3):
        a = i * 2 * PI / 3 + PI / 2
        feet.append(cone(0.11, 0.05, 0.35, (0.55 * math.cos(a), 0.55 * math.sin(a), 0.33), verts=14))
    P.append(part(feet, "Feet", "brass", BR))
    hd = [torus("h", 0.16, 0.035, (sx * 0.88, 0, 1.0), (PI / 2, 0, 0), 24, 8) for sx in (-1, 1)]
    P.append(part(hd, "Handles", "brass", BR))
    P.append(part(torus("r", 0.78, 0.04, (0, 0, 1.2), major_seg=32, minor_seg=6), "Rim", "brass", BR))
    lid = lathe("l", [(0, 0), (0.78, 0), (0.78, 0.08), (0.6, 0.2), (0.35, 0.34), (0.1, 0.42), (0, 0.42)], steps=48)
    lid.location = (0, 0, 1.2)
    holes = [sphere("p", 0.05, (0.45 * math.cos(a), 0.45 * math.sin(a), 1.35), (1, 1, 0.5), 10, 6) for a in [i * PI / 4 for i in range(8)]]
    P.append(part([lid] + holes, "Lid", "celadon", PO))
    fin = [sphere("f", 0.15, (0, 0, 1.78), (1, 1, 1.1), 12, 8), sphere("m", 0.08, (0.13, 0, 1.92), (1, 1, 1), 8, 6), cone(0.1, 0.0, 0.2, (0, 0, 1.6), verts=8)]
    P.append(part(fin, "Finial", "jade", JD))
    return P


def build_koto():
    """Lacquered Koto Zither, Epic 6/10. Long black-lacquer koto lying along X on a walnut stand, brass inlay band, ivory
    bridges, a row of silk String (Reassemble) across the top. ~2.1 long."""
    P = []
    P.append(part(box("a", (2.2, 0.85, 0.16), (0, 0, 0.08)), "Plinth", "walnut", WD, bevel=0.04, subsurf=1))
    P.append(part([box("l", (0.14, 0.5, 0.2), (x, 0, 0.26)) for x in (-0.75, 0.75)], "Legs", "walnut", WD, bevel=0.02))
    body = box("b", (2.05, 0.5, 0.2), (0, 0, 0.5))
    P.append(part(body, "Body", "lacquer", EN, bevel=0.05, subsurf=1))
    P.append(part([box("e", (0.12, 0.54, 0.08), (x, 0, 0.62)) for x in (-0.95, 0.95)], "Ends", "brass", BR, bevel=0.01))
    P.append(part([box("i", (1.6, 0.03, 0.02), (0, -0.2, 0.612)), box("i2", (1.6, 0.03, 0.02), (0, 0.2, 0.612))], "Inlay", "deepbrass", DB))
    br = [box("br", (0.05, 0.1, 0.1), (-0.65 + 0.12 * k + 0.02 * k, 0, 0.67)) for k in range(0, 10)]
    for k, b in enumerate(br):
        b.location.x = -0.6 + 0.135 * k
    P.append(part(br, "Bridges", "ivory", (0.0, 0.3), bevel=0.012))
    st = [tube("s%d" % k, [(-0.9, -0.18 + 0.06 * k, 0.725), (0.9, -0.18 + 0.06 * k, 0.725)], [1, 1], bevel=0.009, resolution=8) for k in range(7)]
    P.append(part(st, "String", "silk", PA))
    P.append(part([cyl(0.04, 0.05, (-0.98, y, 0.62), (0, 0, 0), 8) for y in (-0.15, -0.05, 0.05, 0.15)], "Pegs", "brass", BR))
    return P


def bool_op(obj, cutter, op, keep=False):
    """Boolean on a copy of obj (original kept when keep=True) so one jar mesh can give both the notched jar and its Shard."""
    tgt = obj.copy()
    tgt.data = obj.data.copy()
    bpy.context.collection.objects.link(tgt)
    m = tgt.modifiers.new("B", "BOOLEAN")
    m.operation, m.object, m.solver = op, cutter, "EXACT"
    bpy.context.view_layer.objects.active = tgt
    bpy.ops.object.modifier_apply(modifier="B")
    bpy.data.objects.remove(cutter, do_unlink=True)
    if not keep:
        bpy.data.objects.remove(obj, do_unlink=True)
    return tgt


def build_jar():
    """Kintsugi Moon Jar, Legendary 8/10. Round porcelain moon jar with gold-repair veins, a missing Shard (Reassemble)
    wedge on the front, brass collar, on a cobalt velvet cushion. ~2.4 wide."""
    P = []
    cu = lathe("cu", [(0, 0), (1.1, 0), (1.2, 0.08), (1.1, 0.2), (0.8, 0.28), (0, 0.28)], steps=32)
    P.append(part(cu, "Plinth", "cobalt", (0.0, 0.8)))
    P.append(part(torus("t", 1.14, 0.03, (0, 0, 0.1), major_seg=32, minor_seg=5), "Trim", "brass", BR))
    prof = [(0, 0), (0.45, 0), (0.62, 0.05), (0.92, 0.35), (1.08, 0.85), (1.1, 1.35), (0.98, 1.85), (0.75, 2.15), (0.6, 2.3), (0.58, 2.42), (0.64, 2.5),
            (0.6, 2.52), (0.5, 2.4), (0.52, 2.3), (0.66, 2.1), (0.86, 1.78), (0.0, 1.5)]
    jar = lathe("j", prof, steps=52)
    jar.location = (0, 0, 0.28)
    zr = 0.28 + 2.38
    shard = bool_op(jar, box("sc", (0.30, 0.34, 0.26), (0, -0.56, zr)), "INTERSECT", keep=True)
    jar = bool_op(jar, box("nc", (0.34, 0.38, 0.30), (0, -0.56, zr)), "DIFFERENCE", keep=True)
    collar = torus("c", 0.62, 0.05, (0, 0, 0.28 + 2.5), major_seg=32, minor_seg=6)
    collar = bool_op(collar, box("cc", (0.34, 0.38, 0.30), (0, -0.56, zr)), "DIFFERENCE", keep=True)
    P.append(part(jar, "Jar", "porcelain", PO))
    P.append(part(collar, "Collar", "deepbrass", DB))
    veins = []
    cx, cz = 0.0, 0.28 + 1.35
    for a0, ln in ((0.3, 1.1), (1.2, 0.9), (2.5, 1.2), (4.0, 0.8), (5.2, 1.0)):
        pts = []
        for i in range(6):
            t = i / 5.0
            ang = a0 + t * 0.9
            z = cz - 0.5 + t * ln * 0.9 + 0.08 * math.sin(i * 2.1)
            r = 1.1 * math.sqrt(max(0.0, 1.0 - ((z - cz) / 1.2) ** 2)) + 0.015
            pts.append((r * math.cos(ang), r * math.sin(ang), z))
        veins.append(tube("v", pts, [1] * 6, bevel=0.02, resolution=4))
    P.append(part(veins, "Veins", "deepbrass", DB))
    P.append(part(shard, "Shard", "porcelain", PO, smooth=False))
    P.append(part([gem(0.06, (x, -1.0, 0.28 + 0.55), (1, 1, 1)) for x in (-0.35, 0.0, 0.35)], "Jewels", "ice", GL, smooth=False))
    return P


def build_koi_vase():
    """Vase of a Thousand Koi, Mythic 9/10. Tall porcelain vase with cobalt wave bands and lotus leaves, vermilion Koi
    (Reassemble) swimming around the belly, cobalt foot, tiered walnut stand, brass rims. ~2.6 wide, 3.6 tall."""
    P = []
    pl = lathe("p", [(0, 0), (1.5, 0), (1.55, 0.06), (1.5, 0.14), (1.2, 0.22), (1.15, 0.36), (0, 0.36)], steps=40)
    P.append(part(pl, "Plinth", "walnut", WD))
    P.append(part(torus("pt", 1.38, 0.03, (0, 0, 0.18), major_seg=40, minor_seg=6), "Trim", "brass", BR))
    z0 = 0.36
    prof = [(0, 0), (0.5, 0), (0.62, 0.1), (0.9, 0.5), (1.1, 1.0), (1.12, 1.5), (0.95, 2.0), (0.62, 2.45), (0.42, 2.8), (0.4, 3.0), (0.52, 3.15),
            (0.5, 3.2), (0.36, 3.05), (0.36, 2.8), (0.55, 2.4), (0.85, 1.95), (0.0, 1.6)]
    vase = lathe("v", prof, steps=40)
    vase.location = (0, 0, z0)
    P.append(part(vase, "Vase", "porcelain", PO))
    waves = [torus("w%d" % i, r, 0.04, (0, 0, z0 + z), major_seg=40, minor_seg=6) for i, (r, z) in enumerate(((0.95, 0.5), (1.12, 1.0), (1.12, 1.5), (0.95, 2.0), (0.5, 2.7)))]
    P.append(part(waves, "Waves", "cobalt", EN))
    lf = [sphere("lf%d" % i, 0.2, (1.0 * math.cos(a), 1.0 * math.sin(a), z0 + 0.95), (1.0, 1.0, 0.1), 10, 6) for i, a in enumerate([k * PI / 3 + 0.3 for k in range(6)])]
    for i, l in enumerate(lf):
        rot(l, 0.4 * math.cos(i), 0.4 * math.sin(i), 0)
    P.append(part(lf, "Leaves", "jade", JD))
    koi = []
    for i in range(5):
        a = 3 * PI / 2 + (i - 2) * 0.42  # all five across the front (-Y) hemisphere
        r = 1.13
        z = z0 + 1.2 + 0.22 * math.sin(i * 2.3)
        c = (r * math.cos(a), r * math.sin(a), z)
        body = sphere("kb", 0.2, c, (1.6, 0.5, 0.7), 10, 6)
        tail = cone(0.16, 0.01, 0.4, (c[0], c[1], c[2]), verts=6)
        tail.scale = (0.4, 1.0, 1.0)
        tx, ty = -math.sin(a), math.cos(a)
        tail.location = (c[0] + tx * 0.32, c[1] + ty * 0.32, z)
        body.rotation_euler = (0, 0, a + PI / 2)
        tail.rotation_euler = (0, PI / 2, a + PI / 2)
        koi += [body, tail]
    P.append(part(koi, "Koi", "vermilion", EN))
    P.append(part([torus("r1", 0.52, 0.04, (0, 0, z0 + 3.17), major_seg=36, minor_seg=6), torus("r2", 0.55, 0.035, (0, 0, z0 + 0.04), major_seg=36, minor_seg=6)], "Rims", "brass", BR))
    P.append(part([gem(0.08, (0.82 * math.cos(a), 0.82 * math.sin(a), z0 + 0.25), (1, 1, 1.2)) for a in [k * PI / 3 for k in range(6)]], "Gems", "ice", GL, smooth=False))
    return P


def build_cicada():
    """Imperial Jade Cicada, Secret 9.5/10. Giant carved jade cicada on a black-lacquer stand, translucent Wing pair
    (Replace; Glass/Neon in Studio), steel claws, an arcane Halo ring with floating shards. ~3.0 wide."""
    P = []
    ob = lathe("ob", [(0, 0), (1.5, 0), (1.55, 0.06), (1.45, 0.2), (0.9, 0.3), (0, 0.3)], steps=48)
    P.append(part(ob, "Plinth", "lacquer", EN))
    P.append(part(torus("t", 1.38, 0.04, (0, 0, 0.12), major_seg=44, minor_seg=6), "Trim", "steel", EN))
    z = 0.3
    body = sphere("b", 0.55, (0, 0, z + 0.85), (0.8, 1.7, 0.75), 24, 14)
    head = sphere("h", 0.42, (0, -0.95, z + 0.85), (1.3, 0.7, 0.8), 18, 10)
    abd = lathe("ab", [(0, 0), (0.3, 0.05), (0.38, 0.4), (0.3, 0.85), (0.1, 1.1), (0, 1.15)], steps=14)
    abd.rotation_euler = (-PI / 2 - 0.2, 0, 0)
    abd.location = (0, 0.5, z + 0.8)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = abd
    abd.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    P.append(part([body, head, abd], "Body", "jade", JD))
    P.append(part([torus("sg%d" % i, 0.34 - 0.02 * i, 0.025, (0, 0.55 + 0.17 * i, z + 0.8 - 0.05 * i), (PI / 2 - 0.2, 0, 0), 14, 5) for i in range(4)], "Segments", "celadon", JD))
    P.append(part([sphere("e", 0.14, (x, -1.12, z + 1.05), segments=10, rings=6) for x in (-0.3, 0.3)], "Eyes", "vermilion", EN))
    wings = []
    for sx in (-1, 1):
        w = sphere("w", 1.0, (sx * 0.7, 0.35, z + 1.3), (0.4, 1.25, 0.06), 18, 10)
        rot(w, 0.05, sx * -0.18, sx * 0.1)
        wings.append(w)
    P.append(part(wings, "Wing", "glass", (0.0, 0.1)))
    veins = []
    for sx in (-1, 1):
        for k in range(3):
            veins.append(tube("wv", [(sx * 0.4, 0.1, z + 1.34), (sx * (0.7 + 0.12 * k), 0.4 + 0.1 * k, z + 1.38 - 0.03 * k), (sx * (0.85 + 0.1 * k), 0.95, z + 1.4 - 0.08 * k)], [1, 1, 1], bevel=0.018, resolution=4))
    P.append(part(veins, "Veins", "verdigris", JD))
    legs = []
    for sx in (-1, 1):
        for yy in (-0.5, 0.0, 0.5):
            legs.append(tube("lg", [(sx * 0.4, yy, z + 0.7), (sx * 0.85, yy, z + 0.5), (sx * 0.95, yy, z + 0.02)], [1, 1, 1], bevel=0.04, resolution=6))
    P.append(part(legs, "Claws", "chrome", CH))
    halo = torus("hl", 1.3, 0.03, (0, 0, z + 1.4), (0.3, 0.15, 0), 56, 6)
    P.append(part(halo, "Halo", "verdigris", (0.3, 0.2)))
    sh = [gem(0.09, (1.3 * math.cos(a), 1.3 * math.sin(a), z + 1.4 + 0.5 * math.sin(a * 2)), (0.7, 0.7, 1.4)) for a in [i * PI / 5 for i in range(10)]]
    P.append(part(sh, "Shards", "verdigris", (0.3, 0.2), smooth=False))
    return P


def build_clepsydra():
    """Celestial Dragon Clepsydra, Relic 10/10. Tiered water clock: oxblood-lacquer pagoda frame on a stepped walnut
    plinth, three descending glass Basins, a coiling jade dragon, a chrome Valve (Reassemble) spigot on the front, a
    dial with brass hand, and cloud scrolls. ~3.0 wide, 3.9 tall."""
    P = []
    pl = lathe("p", [(0, 0), (1.55, 0), (1.6, 0.06), (1.6, 0.16), (1.35, 0.24), (1.3, 0.38), (0, 0.38)], steps=40)
    P.append(part(pl, "Plinth", "walnut", WD))
    P.append(part(torus("pt", 1.45, 0.03, (0, 0, 0.19), major_seg=40, minor_seg=6), "Trim", "brass", BR))
    z0 = 0.38
    pil = [cyl(0.09, 3.0, (1.0 * math.cos(a), 0.7 * math.sin(a), z0 + 1.5), verts=18) for a in (PI / 4, 3 * PI / 4, 5 * PI / 4, 7 * PI / 4)]
    P.append(part(pil, "Frame", "oxblood", EN))
    P.append(part([box("b1", (2.3, 1.7, 0.1), (0, 0, z0 + 3.0)), box("b2", (2.7, 2.0, 0.08), (0, 0, z0 + 3.1))], "Roof", "oxblood", EN, bevel=0.02))
    peak = cone(1.2, 0.1, 0.55, (0, 0, z0 + 3.45), verts=4)
    rot(peak, 0, 0, PI / 4)
    P.append(part([peak, sphere("fin", 0.1, (0, 0, z0 + 3.8), segments=10, rings=6)], "Crest", "deepbrass", DB))
    bas = []
    for i, (zc, r) in enumerate(((2.35, 0.62), (1.55, 0.7), (0.78, 0.78))):
        b = lathe("bs%d" % i, [(0, 0), (r * 0.7, 0), (r, 0.12), (r, 0.5), (r * 0.9, 0.55), (0, 0.5)], steps=48)
        b.location = (0, 0, z0 + zc - 0.1)
        bas.append(b)
    P.append(part(bas, "Basins", "glass", (0.0, 0.1)))
    P.append(part([torus("sh%d" % i, r, 0.04, (0, 0, z0 + zc + 0.45), major_seg=28, minor_seg=6) for i, (zc, r) in enumerate(((2.25, 0.64), (1.45, 0.72), (0.68, 0.8)))], "Shelves", "brass", BR))
    pts = []
    for i in range(14):
        t = i / 13.0
        ang = -PI / 2 + t * 4.5
        r = 0.92 - 0.12 * math.sin(t * PI)
        pts.append((r * math.cos(ang) * 1.05, r * math.sin(ang) * 0.75, z0 + 0.6 + t * 2.3))
    drag = tube("d", pts, [0.9, 1.0, 1.1, 1.1, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.1, 1.2, 1.1], bevel=0.075, resolution=16)
    head = sphere("hd", 0.17, (pts[-1][0], pts[-1][1], pts[-1][2] + 0.1), (1.3, 1.0, 1.0), 12, 8)
    horns = [cone(0.04, 0.0, 0.22, (pts[-1][0] + sx * 0.1, pts[-1][1], pts[-1][2] + 0.28), verts=6) for sx in (-1, 1)]
    P.append(part([drag, head] + horns, "Dragon", "jade", JD))
    P.append(part([sphere("pe", 0.1, (pts[-1][0] + 0.2, pts[-1][1] - 0.05, pts[-1][2] + 0.05), segments=10, rings=6)], "Pearl", "ice", GL))
    P.append(part([cyl(0.12, 0.3, (0.0, -0.9, z0 + 0.55), (PI / 2, 0, 0), 12), torus("vh", 0.1, 0.025, (0.0, -1.1, z0 + 0.7), (0, PI / 2, 0), 12, 5), cyl(0.04, 0.2, (0.0, -1.1, z0 + 0.8), (0, 0, 0), 8)], "Valve", "chrome", CH))
    P.append(part(cyl(0.28, 0.06, (0, -1.0, z0 + 1.25), (PI / 2, 0, 0), 24), "Dial", "ivory", (0.0, 0.3)))
    P.append(part([box("hd1", (0.03, 0.03, 0.2), (0.0, -1.05, z0 + 1.32)), box("hd2", (0.14, 0.03, 0.03), (0.07, -1.05, z0 + 1.25))], "Hands", "deepbrass", DB))
    cl = [sphere("cl%d" % k, 0.22, (sx * 1.15, 0.0, z0 + 0.3 + 0.1 * k), (1.4, 0.8, 0.6), 10, 6) for sx in (-1, 1) for k in range(2)]
    P.append(part(cl, "Clouds", "porcelain", PO))
    P.append(part([gem(0.07, (1.3 * math.cos(a), 1.3 * math.sin(a), z0 + 0.15), (1, 1, 1.2)) for a in [k * PI / 4 for k in range(8)]], "Gems", "ice", GL, smooth=False))
    return P


ITEMS = {
    "CeladonIncenseCenser": (build_censer, "Epic 6/10", ["Body", "Plinth", "Rim", "Feet"], [(-0.3, -0.75), (0.2, -0.8), (0.6, -0.6)], [(0.7, 0.4), (-0.7, 0.3)], ["Lid"], True, (4.8, 2.0, 0.9)),
    "LacqueredKotoZither": (build_koto, "Epic 6/10", ["Body", "Plinth", "Ends", "Bridges"], [(-0.7, -0.23), (0.0, -0.3), (0.7, -0.23)], [(-0.4, 0.28), (0.5, 0.26)], ["String"], False, (4.8, 2.0, 0.5)),
    "KintsugiMoonJar": (build_jar, "Legendary 8/10", ["Jar", "Plinth", "Collar", "Veins"], [(-0.5, -1.0), (0.0, -1.1), (0.5, -1.0)], [(0.9, 0.5), (-0.9, 0.5)], ["Shard"], False, (8.5, 3.4, 1.4)),
    "VaseOfAThousandKoi": (build_koi_vase, "Mythic 9/10", ["Vase", "Plinth", "Rims", "Waves"], [(-0.6, -1.0), (0.0, -1.1), (0.6, -1.0)], [(1.0, 0.4), (-1.0, 0.4)], ["Koi"], False, (10.0, 3.8, 1.8)),
    "ImperialJadeCicada": (build_cicada, "Secret 9.5/10", ["Body", "Plinth", "Claws", "Segments"], [(-0.6, -0.9), (0.0, -1.1), (0.6, -0.9)], [(0.9, 0.3), (-0.9, 0.3)], ["Wing"], True, (9.0, 3.4, 1.2)),
    "CelestialDragonClepsydra": (build_clepsydra, "Relic 10/10", ["Frame", "Plinth", "Roof", "Shelves"], [(-0.7, -1.0), (0.0, -1.2), (0.7, -1.0)], [(1.1, 0.4), (-1.1, 0.5)], ["Valve"], False, (11.0, 4.4, 2.0)),
}

if __name__ == "__main__":
    main(ITEMS, "porcelain_vault_wrap_configs.lua")
