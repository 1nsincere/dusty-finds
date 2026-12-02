"""Royal Auction crate, all 6 items in one batch (docs/item-specs.md, section "Royal Auction (crate RoyalAuction)").
CrownTopSwaggerCane (Epic 6/10, Replace Ferrule), RoyalHeraldsBugle (Epic 6/10, Reassemble Mouthpiece),
CoronationChalice (Legendary 8/10, Replace Gem), CrownOfTheFirstKing (Mythic 9/10, Reassemble Arch),
LostSignetOfTheUsurper (Secret 9.5/10, Replace Stone), ImperialFabergeCarriageEgg (Relic 10/10, Reassemble Door).
Reuses the kit + batch runner from clockwork_crate.py. Writes assets/models/royal_auction_wrap_configs.lua.
Run all:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/royal_auction.py
Run one:  ... --python tools/blender/royal_auction.py -- CoronationChalice
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from clockwork_crate import *  # noqa: E402,F401,F403
from clockwork_crate import PALETTE, PI, BR, CH, DB, EN, PA, WD, main  # noqa: E402

PALETTE.update({"ebony": "2A1F1A", "velvet": "2E4A7D", "ruby": "7A2630"})
GL = (0.1, 0.08)  # gem surface


def build_cane():
    """Crown-Top Swagger Cane, Epic 6/10. Ebony cane laid on a walnut display stand, brass crown handle at +X,
    chrome Ferrule at -X (Replace part). ~2.1 studs long."""
    P = []
    P.append(part(box("a", (2.0, 0.75, 0.2), (0, 0, 0.1)), "Plinth", "walnut", WD, bevel=0.04, subsurf=1))
    cr = [box("c", (0.14, 0.5, 0.26), (x, 0, 0.33)) for x in (-0.5, 0.45)]
    P.append(part(cr, "Cradle", "brass", BR, bevel=0.03))
    P.append(part(box("pl", (0.9, 0.04, 0.14), (0, -0.4, 0.16)), "Plaque", "brass", BR, bevel=0.01))
    P.append(part([gem(0.05, (x, -0.43, 0.16), (1, 0.6, 1)) for x in (-0.25, 0, 0.25)], "Jewels", "royal", GL, smooth=False))
    shaft = tube("s", [(-0.85, 0, 0.62), (0.75, 0, 0.62)], [1, 1], bevel=0.055, resolution=12)
    P.append(part(shaft, "Shaft", "ebony", (0.2, 0.3)))
    bands = [torus("b", 0.062, 0.016, (x, 0, 0.62), (0, PI / 2, 0), 16, 5) for x in [-0.75 + 0.2 * k for k in range(8)]]
    P.append(part(bands, "Bands", "brass", BR))
    P.append(part(cyl(0.075, 0.16, (-0.93, 0, 0.62), (0, PI / 2, 0), 14), "Ferrule", "chrome", CH))
    hnd = [cyl(0.11, 0.2, (0.82, 0, 0.62), (0, PI / 2, 0), 14), torus("r", 0.19, 0.03, (0.96, 0, 0.62), (0, PI / 2, 0), 28, 8)]
    for i in range(8):
        a = i * PI / 4
        hnd.append(cone(0.045, 0.0, 0.22, (1.03, 0.19 * math.cos(a), 0.62 + 0.19 * math.sin(a)), (0, PI / 2, 0), 6))
    hnd.append(sphere("orb", 0.12, (0.97, 0, 0.62), segments=16, rings=10))
    P.append(part(hnd, "Crown", "deepbrass", DB))
    P.append(part(gem(0.06, (1.1, 0, 0.62)), "Gems", "ice", GL, smooth=False))
    return P


def build_bugle():
    """Royal Herald's Bugle, Epic 6/10. Brass bugle with a coil and flared bell facing +X, royal-blue banner and
    brass tassels hanging under it, chrome Mouthpiece (Reassemble) at -X, on a walnut stand. ~2.0 long."""
    P = []
    P.append(part(box("a", (2.0, 0.8, 0.18), (0, 0, 0.09)), "Plinth", "walnut", WD, bevel=0.04, subsurf=1))
    P.append(part([box("p", (0.12, 0.12, 0.7), (x, 0, 0.53)) for x in (-0.55, 0.55)], "Stand", "brass", BR, bevel=0.02))
    pipe = tube("t", [(-0.8, 0, 0.9), (-0.4, 0, 0.9), (0.2, 0, 0.9)], [1, 1, 1], bevel=0.045, resolution=10)
    coil = torus("coil", 0.36, 0.045, (-0.2, 0, 0.9), (PI / 2, 0, 0), 32, 6)
    bellp = [(0.0, 0.0), (0.05, 0.0), (0.07, 0.25), (0.14, 0.5), (0.26, 0.75), (0.45, 0.92), (0.5, 0.95), (0.48, 0.97), (0.43, 0.94), (0.24, 0.77), (0.12, 0.52), (0.05, 0.27), (0.0, 0.02)]
    bell = lathe("bell", bellp, steps=32)
    bell.rotation_euler = (0, PI / 2, 0)
    bell.location = (0.15, 0, 0.9)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = bell
    bell.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    P.append(part([pipe, coil, bell], "Bugle", "deepbrass", DB))
    rims = [torus("lip", 0.5, 0.03, (1.08, 0, 0.9), (0, PI / 2, 0), 32, 6)] + [torus("rb", 0.07 + 0.12 * k + 0.02, 0.018, (0.16 + 0.22 * k + 0.1, 0, 0.9), (0, PI / 2, 0), 24, 6) for k in range(1, 4)]
    P.append(part(rims, "Rim", "brass", BR))
    mouth = [cyl(0.07, 0.14, (-0.88, 0, 0.9), (0, PI / 2, 0), 14), cyl(0.045, 0.1, (-0.8, 0, 0.9), (0, PI / 2, 0), 12)]
    P.append(part(mouth, "Mouthpiece", "chrome", CH))
    cord = tube("cd", [(-0.5, 0, 0.9), (-0.45, 0.0, 0.62), (0.0, 0, 0.52), (0.4, 0, 0.7), (0.6, 0, 0.9)], [1] * 5, bevel=0.015, resolution=8)
    tas = [sphere("ts", 0.06, (x, 0, 0.42), (1, 1, 1.4), 8, 6) for x in (-0.05, 0.05)] + [cone(0.07, 0.01, 0.2, (0.0, 0, 0.3), (PI, 0, 0), 8)]
    P.append(part([cord] + tas, "Cord", "brass", BR))
    ban = box("ban", (0.62, 0.03, 0.5), (-0.5, -0.08, 0.5))
    P.append(part(ban, "Banner", "royal", (0.0, 0.8), bevel=0.01))
    P.append(part([box("f", (0.62, 0.035, 0.05), (-0.5, -0.08, 0.27)), box("f2", (0.62, 0.035, 0.04), (-0.5, -0.08, 0.74))], "Fringe", "brass", BR))
    return P


def build_chalice():
    """Coronation Chalice, Legendary 8/10. Deep-brass goblet with a knopped stem, royal-blue enamel band, a large faceted
    Gem on the cup front (Replace part) flanked by pearls, jewelled foot, on a royal velvet cushion with tassels. ~2.6 wide."""
    P = []
    cush = lathe("cu", [(0, 0), (1.25, 0), (1.4, 0.1), (1.3, 0.26), (0.7, 0.36), (0, 0.36)], steps=32)
    P.append(part(cush, "Plinth", "velvet", (0.0, 0.8)))
    tas = [sphere("t", 0.07, (1.28 * math.cos(a), 1.28 * math.sin(a), 0.1), (1, 1, 1.3), 8, 6) for a in (PI / 4, 3 * PI / 4, 5 * PI / 4, 7 * PI / 4)]
    tas += [torus("tr", 1.33, 0.025, (0, 0, 0.18), major_seg=32, minor_seg=5)]
    P.append(part(tas, "Tassels", "brass", BR))
    prof = [(0, 0), (0.85, 0), (0.9, 0.05), (0.85, 0.12), (0.5, 0.22), (0.2, 0.42), (0.13, 0.6), (0.2, 0.78), (0.26, 0.9), (0.2, 1.02), (0.13, 1.1), (0.15, 1.25),
            (0.42, 1.4), (0.72, 1.65), (0.84, 2.0), (0.86, 2.4), (0.82, 2.5), (0.76, 2.5), (0.74, 2.35), (0.52, 1.85), (0.0, 1.75)]
    cup = lathe("ch", prof, steps=44)
    cup.location = (0, 0, 0.36)
    P.append(part(cup, "Chalice", "deepbrass", DB))
    P.append(part([torus("e", 0.86, 0.06, (0, 0, 0.36 + 2.1), major_seg=36, minor_seg=6), torus("e2", 0.8, 0.05, (0, 0, 0.36 + 1.72), major_seg=32, minor_seg=6)], "Enamel", "royal", EN))
    P.append(part(torus("rim", 0.79, 0.03, (0, 0, 0.36 + 2.5), major_seg=36, minor_seg=6), "Rim", "brass", BR))
    P.append(part(gem(0.2, (0, -0.9, 0.36 + 1.95), (1, 0.7, 1.35)), "Gem", "ice", GL, smooth=False))
    pe = [sphere("p", 0.06, (x, -0.88, 0.36 + 1.95 + z), segments=8, rings=6) for x, z in ((-0.3, 0.0), (0.3, 0.0), (0, 0.34), (0, -0.34))]
    P.append(part(pe, "Pearls", "ivory", (0.0, 0.3)))
    fg = [gem(0.07, (0.7 * math.cos(a), 0.7 * math.sin(a), 0.36 + 0.14), (1, 1, 0.8)) for a in [i * PI / 3 + PI / 6 for i in range(6)]]
    P.append(part(fg, "Jewels", "royal", GL, smooth=False))
    return P


def build_crown():
    """Crown of the First King, Mythic 9/10. Deep-brass circlet with eight fleur points, royal velvet cap, two crossing
    arches (Arch, Reassemble) meeting at an orb and cross, jewelled band, on a stepped walnut stand. ~2.8 wide."""
    P = []
    pl = lathe("p", [(0, 0), (1.55, 0), (1.6, 0.06), (1.6, 0.14), (1.35, 0.22), (1.3, 0.34), (0, 0.34)], steps=40)
    P.append(part(pl, "Plinth", "walnut", WD))
    P.append(part(torus("pt", 1.45, 0.03, (0, 0, 0.17), major_seg=40, minor_seg=6), "Trim", "brass", BR))
    z0 = 0.34
    band = lathe("bd", [(1.15, 0), (1.3, 0), (1.3, 0.45), (1.15, 0.45), (1.15, 0)], steps=40)
    band.location = (0, 0, z0)
    P.append(part(band, "Band", "deepbrass", DB))
    pts = []
    for i in range(8):
        a = i * PI / 4
        pts.append(cone(0.11, 0.0, 0.5, (1.22 * math.cos(a), 1.22 * math.sin(a), z0 + 0.7), verts=8))
        pts.append(sphere("b", 0.06, (1.22 * math.cos(a), 1.22 * math.sin(a), z0 + 1.0), segments=8, rings=6))
    P.append(part(pts, "Points", "brass", BR))
    cap = sphere("cap", 1.0, (0, 0, z0 + 0.45), (1.12, 1.12, 0.9), 24, 12)
    P.append(part(cap, "Cap", "velvet", (0.0, 0.8)))
    ap = [(1.22, 0, 0.4), (0.95, 0, 1.0), (0.4, 0, 1.5), (0, 0, 1.62), (-0.4, 0, 1.5), (-0.95, 0, 1.0), (-1.22, 0, 0.4)]
    a1 = tube("a1", [(x, y, z + z0) for x, y, z in ap], [1] * 7, bevel=0.06, resolution=8)
    a2 = tube("a2", [(y, x, z + z0) for x, y, z in ap], [1] * 7, bevel=0.06, resolution=8)
    P.append(part([a1, a2], "Arch", "brass", BR))
    pl = []
    for k in range(1, 9):
        t = k / 9.0
        x = 1.22 * math.cos(PI * t)
        z = z0 + 0.4 + 1.22 * math.sin(PI * t) * 0.95 + 0.0
        pl.append(sphere("pa", 0.055, (x, 0, z), segments=10, rings=6))
        pl.append(sphere("pb", 0.055, (0, x, z), segments=10, rings=6))
    P.append(part(pl, "Pearls", "ivory", (0.0, 0.3)))
    rims = [torus("br1", 1.3, 0.025, (0, 0, z0 + 0.45), major_seg=48, minor_seg=6), torus("br2", 1.3, 0.025, (0, 0, z0), major_seg=48, minor_seg=6)]
    P.append(part(rims, "Rims", "brass", BR))
    fin = [sphere("o", 0.17, (0, 0, z0 + 1.78), segments=14, rings=8), box("c1", (0.07, 0.07, 0.3), (0, 0, z0 + 2.05)), box("c2", (0.24, 0.07, 0.07), (0, 0, z0 + 2.1))]
    P.append(part(fin, "Finial", "deepbrass", DB))
    g1 = [gem(0.1, (1.31 * math.cos(a), 1.31 * math.sin(a), z0 + 0.22), (1, 1, 1.3)) for a in [i * PI / 4 for i in range(8)]]
    P.append(part(g1, "Gems", "ice", GL, smooth=False))
    g2 = [gem(0.07, (1.31 * math.cos(a), 1.31 * math.sin(a), z0 + 0.22), (1, 1, 1.2)) for a in [i * PI / 4 + PI / 8 for i in range(8)]]
    P.append(part(g2, "Jewels", "royal", GL, smooth=False))
    return P


def build_signet():
    """Lost Signet of the Usurper, Secret 9.5/10. Giant dark-brass signet ring standing in a velvet cushion on an obsidian
    stand, tilted face plate with a glowing Stone (Replace; Neon in Studio) in steel claws, cracked-crown relief,
    arcane Halo and floating shards. ~3.0 wide."""
    P = []
    ob = lathe("ob", [(0, 0), (1.5, 0), (1.55, 0.06), (1.45, 0.2), (0.9, 0.3), (0, 0.3)], steps=48)
    P.append(part(ob, "Plinth", "steel", EN))
    cu = lathe("cu", [(0, 0.3), (1.0, 0.3), (1.1, 0.4), (0.9, 0.55), (0, 0.6)], steps=32)
    P.append(part(cu, "Cushion", "velvet", (0.0, 0.8)))
    ring = torus("r", 0.85, 0.17, (0, 0, 1.45), (PI / 2, 0, 0), 64, 20)
    plate = box("pl", (1.3, 0.75, 0.2), (0, -0.08, 2.4))
    rot(plate, -0.5, 0, 0)
    P.append(part([ring, plate], "Ring", "deepbrass", DB, bevel=0.0))
    cl = []
    for i in range(8):
        a = i * PI / 4
        c = cone(0.05, 0.0, 0.22, (0.36 * math.cos(a), -0.14 - 0.36 * math.sin(a) * 0.55, 2.5 + 0.36 * math.sin(a) * 0.85), (-0.5, 0, 0), 6)
        cl.append(c)
    P.append(part(cl, "Claws", "chrome", CH))
    P.append(part(gem(0.26, (0, -0.2, 2.55), (1.2, 0.8, 1.0)), "Stone", "verdigris", (0.2, 0.1), smooth=False))
    crack = [box("k%d" % i, (0.05, 0.03, 0.2), (-0.35 + i * 0.18, -0.2, 2.62 + (0.07 if i % 2 else -0.04))) for i in range(5)]
    P.append(part(crack, "Relief", "steel", EN))
    rn = [box("rn%d" % i, (0.1, 0.03, 0.14), (1.3 * math.cos(i * PI / 4), 1.3 * math.sin(i * PI / 4), 1.9)) for i in range(8)]
    for i, r_ in enumerate(rn):
        rot(r_, 0, 0, i * PI / 4)
    halo = join([torus("h", 1.3, 0.03, (0, 0, 1.9), (0, 0, 0), 56, 6)] + rn, "h")
    rot(halo, 0.35, 0.2, 0)
    sg = [gem(0.1, (x, 0, 1.45 + z), (1, 1, 1.3)) for x, z in ((0.85, 0.35), (-0.85, 0.35), (0.85, -0.35), (-0.85, -0.35))]
    P.append(part(sg, "Studs", "ice", (0.1, 0.08), smooth=False))
    P.append(part(halo, "Halo", "verdigris", (0.3, 0.2)))
    sh = [gem(0.09, (1.3 * math.cos(a), 1.3 * math.sin(a), 1.9 + 0.5 * math.sin(a * 2)), (0.7, 0.7, 1.4)) for a in [i * PI / 5 for i in range(10)]]
    P.append(part(sh, "Shards", "verdigris", (0.3, 0.2), smooth=False))
    return P


def build_egg():
    """Imperial Faberge Carriage Egg, Relic 10/10. Royal-blue enamel egg with brass lattice and jewel studs on a deep-brass
    stand, an arched brass Door (Reassemble) on the front, and the miniature carriage that hides inside on the platform.
    ~3.0 wide, 3.3 tall."""
    P = []
    st = lathe("st", [(0, 0), (1.5, 0), (1.55, 0.05), (1.5, 0.12), (1.1, 0.2), (0.5, 0.3), (0.34, 0.55), (0.52, 0.82), (0.0, 0.86)], steps=40)
    P.append(part(st, "Plinth", "deepbrass", DB))
    P.append(part([torus("t1", 1.5, 0.035, (0, 0, 0.1), major_seg=44, minor_seg=6), torus("t2", 0.5, 0.05, (0, 0, 0.88), major_seg=28, minor_seg=6)], "Trim", "brass", BR))

    def egg(t):
        return 0.82 * math.sin(t) * (1 - 0.1 * math.cos(t)), 2.0 - 1.1 * math.cos(t)

    prof = [(max(egg(i * PI / 16)[0], 0.0), egg(i * PI / 16)[1]) for i in range(17)]
    shell = lathe("e", prof, steps=36)
    P.append(part(shell, "Egg", "royal", EN))
    lat = []
    for t in (0.9, 1.5, 2.2):
        r, z = egg(t)
        lat.append(torus("l", r + 0.02, 0.03, (0, 0, z), major_seg=36, minor_seg=5))
    for k in range(4):
        ph = k * PI / 4
        pts = []
        for i in range(1, 6):
            r, z = egg(i * PI / 6)
            pts.append(((r + 0.025) * math.cos(ph), (r + 0.025) * math.sin(ph), z))
        lat.append(tube("m", pts, [1] * 5, bevel=0.028, resolution=6))
        pts2 = [(-x, -y, z) for x, y, z in pts]
        lat.append(tube("m2", pts2, [1] * 5, bevel=0.028, resolution=6))
    lat.append(sphere("top", 0.09, (0, 0, 3.12), segments=10, rings=6))
    P.append(part(lat, "Lattice", "brass", BR))
    sg = []
    for t in (1.2, 1.85):
        r, z = egg(t)
        for k in range(6):
            a = k * PI / 3 + (PI / 6 if t > 1.5 else 0.0)
            sg.append(gem(0.06, ((r + 0.05) * math.cos(a), (r + 0.05) * math.sin(a), z), (1, 1, 1)))
    P.append(part(sg, "Studs", "ice", GL, smooth=False))
    door = [box("d", (0.5, 0.06, 0.62), (0, -0.84, 1.85)), sphere("da", 1.0, (0, -0.84, 2.16), (0.25, 0.03, 0.25), 18, 10)]
    P.append(part(door, "Door", "deepbrass", DB, smooth=False))
    P.append(part([box("di", (0.34, 0.03, 0.5), (0, -0.9, 1.85)), sphere("dn", 1.0, (0, -0.9, 2.1), (0.17, 0.02, 0.17), 16, 8)], "DoorInlay", "royal", EN, smooth=False))
    P.append(part(sphere("k", 0.045, (0.16, -0.93, 1.85), segments=8, rings=6), "Knob", "ice", GL, smooth=False))
    # miniature carriage on the platform, front-right
    cx, cy = 0.85, -0.92
    body = box("cb", (0.62, 0.34, 0.26), (cx, cy, 0.42))
    cab = sphere("cab", 0.2, (cx, cy, 0.66), (1.2, 0.9, 0.9), 14, 8)
    P.append(part([body, cab], "Carriage", "ruby", EN, bevel=0.015))
    wh = [torus("w", 0.15, 0.025, (cx + dx, cy + dy, 0.27), (PI / 2, 0, 0), 16, 5) for dx in (-0.22, 0.22) for dy in (-0.2, 0.2)]
    wh += [tube("pole", [(cx + 0.3, cy, 0.4), (cx + 0.7, cy - 0.05, 0.36)], [1, 1], bevel=0.02, resolution=6)]
    P.append(part(wh, "Wheels", "brass", BR))
    return P


ITEMS = {
    "CrownTopSwaggerCane": (build_cane, "Epic 6/10", ["Plinth", "Shaft", "Cradle", "Crown"], [(-0.5, -0.2), (0.1, -0.2), (0.6, 0.2)], [(-0.7, 0.2), (0.3, 0.25)], ["Ferrule"], True, (4.6, 2.0, 0.5)),
    "RoyalHeraldsBugle": (build_bugle, "Epic 6/10", ["Plinth", "Bugle", "Stand", "Rim"], [(-0.6, -0.25), (0.0, -0.3), (0.55, -0.2)], [(0.4, 0.15), (-0.4, 0.2)], ["Mouthpiece"], False, (5.0, 2.2, 0.8)),
    "CoronationChalice": (build_chalice, "Legendary 8/10", ["Chalice", "Plinth", "Rim", "Enamel"], [(-0.5, -0.8), (0.0, -0.9), (0.5, -0.8)], [(0.8, 0.3), (-0.8, 0.3)], ["Gem"], True, (8.0, 3.3, 1.3)),
    "CrownOfTheFirstKing": (build_crown, "Mythic 9/10", ["Band", "Plinth", "Points", "Arch"], [(-0.7, -1.1), (0.0, -1.3), (0.7, -1.1)], [(-1.0, 0.4), (1.0, 0.3)], ["Arch"], False, (9.0, 3.6, 1.0)),
    "LostSignetOfTheUsurper": (build_signet, "Secret 9.5/10", ["Ring", "Plinth", "Claws", "Cushion"], [(-0.6, -0.9), (0.0, -1.1), (0.6, -0.9)], [(0.9, 0.2), (-0.9, 0.3)], ["Stone"], True, (9.0, 3.4, 1.5)),
    "ImperialFabergeCarriageEgg": (build_egg, "Relic 10/10", ["Plinth", "Egg", "Lattice", "Trim"], [(-0.6, -0.78), (0.0, -0.9), (0.6, -0.78)], [(-1.0, 0.5), (1.0, 0.4)], ["Door"], False, (10.0, 4.0, 1.7)),
}

if __name__ == "__main__":
    main(ITEMS, "royal_auction_wrap_configs.lua")
