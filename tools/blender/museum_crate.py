"""Grand Museum crate, all 6 items in one batch (docs/item-specs.md, section "Grand Museum"). Final crate: completes 30/30.
ScarabSunDial (Epic 6/10, Reassemble Gnomon), AthenianOwlAmphora (Epic 6/10, Reassemble Handle),
AntikytheraFragment (Legendary 8/10, Replace Gear), PharaohsSingingScarabMask (Mythic 9/10, Reassemble Inlay),
WhisperingObsidianSkull (Secret 9.5/10, Replace Jaw), ArkOfTheStarKeepers (Relic 10/10, Reassemble Lid).
Reuses the kit + batch runner from clockwork_crate.py. Writes assets/models/grand_museum_wrap_configs.lua.
Rule: no other part name may START with a loose part's name (the wrapper prefix-matches loose parts).
Run all:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/museum_crate.py
Run one:  ... --python tools/blender/museum_crate.py -- ArkOfTheStarKeepers
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from clockwork_crate import *  # noqa: E402,F401,F403
from clockwork_crate import PALETTE, PI, BR, CH, DB, EN, PA, WD, main  # noqa: E402

PALETTE.update({"sandstone": "CDB891", "lapis": "26407A", "turquoise": "2FA39A", "terracotta": "B8582F", "obsidian": "14141C",
                "bone": "E6DFCC", "bronze": "8A6A3B", "indigo": "2B2F5E", "moon": "BFD3F2", "neonteal": "35E0D0"})
GL = (0.1, 0.08)
ST = (0.05, 0.7)   # stone
OB = (0.4, 0.05)   # obsidian, glassy


def build_sundial():
    """Scarab Sun Dial, Epic 6/10. Round sandstone plinth, ivory dial with 12 hour marks and a brass ring, a lapis scarab
    with turquoise wings at the south edge, a bronze Gnomon (Reassemble) blade on a brass mount. ~2.1 wide."""
    P = []
    P.append(part(lathe("pl", [(0, 0), (1.0, 0), (1.06, 0.05), (1.04, 0.16), (0.94, 0.2), (0, 0.2)], steps=40), "Plinth", "sandstone", ST))
    P.append(part(cyl(0.92, 0.06, (0, 0, 0.23), verts=40), "Dial", "ivory", (0.0, 0.4)))
    marks = []
    for k in range(12):
        a = k * PI / 6
        m = box("m", (0.05, 0.17, 0.03), (0.76 * math.cos(a), 0.76 * math.sin(a), 0.27))
        marks.append(rot(m, 0, 0, a - PI / 2))
    P.append(part(marks, "Marks", "ink", EN))
    P.append(part([torus("r", 0.92, 0.035, (0, 0, 0.26), major_seg=40, minor_seg=5), torus("r2", 0.5, 0.02, (0, 0, 0.26), major_seg=24, minor_seg=4)], "Ring", "brass", BR))
    P.append(part(box("mt", (0.22, 0.22, 0.1), (0, -0.14, 0.28)), "Mount", "brass", BR, bevel=0.015))
    blade = box("g", (0.08, 0.07, 1.0), (0, 0.1, 0.72))
    rot(blade, -0.6, 0, 0)
    web = cone(0.3, 0.0, 0.75, (0, 0.05, 0.62), verts=3)
    P.append(part(blade, "Gnomon", "bronze", DB, bevel=0.01))
    P.append(part(web, "Web", "bronze", DB))
    body = sphere("sb", 0.2, (0, -0.62, 0.34), (1.0, 1.3, 0.65), 20, 12)
    head = sphere("sh", 0.1, (0, -0.84, 0.33), (1.2, 0.8, 0.7), 12, 8)
    P.append(part([body, head], "Scarab", "lapis", (0.2, 0.15)))
    wings = []
    for sx in (-1, 1):
        w = sphere("sw", 0.3, (sx * 0.34, -0.55, 0.31), (1.0, 0.7, 0.12), 16, 8)
        wings.append(rot(w, 0, sx * 0.25, sx * -0.5))
    P.append(part(wings, "Wings", "turquoise", (0.1, 0.2)))
    legs = []
    for sx in (-1, 1):
        for yy in (-0.72, -0.62, -0.52):
            legs.append(tube("sl", [(sx * 0.14, yy, 0.32), (sx * 0.26, yy - 0.04, 0.3), (sx * 0.3, yy - 0.06, 0.25)], [1, 1, 1], bevel=0.02, resolution=3))
    P.append(part(legs, "Legs", "deepbrass", DB))
    P.append(part([gem(0.06, (0.99 * math.cos(a), 0.99 * math.sin(a), 0.18), (1, 1, 1.2)) for a in [k * PI / 6 + PI / 12 for k in range(12)]], "Studs", "turquoise", GL, smooth=False))
    return P


def build_amphora():
    """Athenian Owl Amphora, Epic 6/10. Terracotta two-handled amphora with black-figure bands and an owl relief on the belly,
    a fixed Lug handle plus a loose Handle (Reassemble), on a walnut ring stand. ~2.0 wide."""
    P = []
    P.append(part(lathe("pl", [(0, 0), (0.95, 0), (1.0, 0.05), (0.95, 0.14), (0.7, 0.18), (0, 0.18)], steps=32), "Plinth", "walnut", WD))
    P.append(part(torus("st", 0.5, 0.1, (0, 0, 0.3), major_seg=24, minor_seg=8), "Stand", "darkwalnut", WD))
    z0 = 0.34
    prof = [(0, 0), (0.18, 0.02), (0.42, 0.25), (0.72, 0.7), (0.8, 1.15), (0.72, 1.6), (0.48, 1.95), (0.32, 2.25), (0.34, 2.38), (0.5, 2.5), (0.52, 2.55),
            (0.3, 2.5), (0.26, 2.3), (0.4, 1.95), (0.62, 1.6), (0.0, 1.2)]
    P.append(part(lathe("a", prof, steps=32), "Body", "terracotta", (0.0, 0.55)))
    P[-1].location = (0, 0, z0)
    bpy.context.view_layer.objects.active = P[-1]
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    bands = [torus("b%d" % i, r, 0.03, (0, 0, z0 + z), major_seg=28, minor_seg=4) for i, (r, z) in enumerate(((0.55, 0.45), (0.78, 0.95), (0.79, 1.4), (0.5, 1.9), (0.31, 2.2)))]
    P.append(part(bands, "Bands", "ink", EN))
    owl_c = (0, -0.8, z0 + 1.15)
    owl = [sphere("ob", 0.28, (owl_c[0], owl_c[1] - 0.02, owl_c[2] - 0.05), (0.85, 0.3, 1.2), 14, 10), sphere("oh", 0.2, (0, owl_c[1] - 0.04, owl_c[2] + 0.38), (1.1, 0.3, 0.8), 12, 8)]
    for sx in (-1, 1):
        owl.append(sphere("ow", 0.22, (sx * 0.3, owl_c[1] - 0.0, owl_c[2] - 0.05), (0.3, 0.2, 1.1), 8, 6))
    P.append(part(owl, "Owl", "ink", EN))
    P.append(part([sphere("e", 0.075, (sx * 0.1, owl_c[1] - 0.1, owl_c[2] + 0.4), (1, 0.5, 1), 8, 6) for sx in (-1, 1)], "Eyes", "ivory", EN))
    lug = tube("lg", [(-0.34, 0, z0 + 2.2), (-0.78, 0, z0 + 2.2), (-0.92, 0, z0 + 1.85), (-0.8, 0, z0 + 1.55)], [1, 1.1, 1.1, 1], bevel=0.07, resolution=8)
    P.append(part(lug, "Lug", "terracotta", (0.0, 0.55)))
    hd = tube("hd", [(0.34, 0, z0 + 2.2), (0.78, 0, z0 + 2.2), (0.92, 0, z0 + 1.85), (0.8, 0, z0 + 1.55)], [1, 1.1, 1.1, 1], bevel=0.07, resolution=8)
    P.append(part(hd, "Handle", "terracotta", (0.0, 0.55)))
    P.append(part([torus("rm", 0.5, 0.04, (0, 0, z0 + 2.53), major_seg=28, minor_seg=5)], "Rim", "ink", EN))
    P.append(part([gem(0.05, (0.8 * math.cos(a), 0.8 * math.sin(a), z0 + 1.15 + 0.35), (1, 1, 1)) for a in [k * PI / 3 + 0.4 for k in range(6) if k not in (4, 5)]], "Studs", "bone", GL, smooth=False))
    return P


def build_antikythera():
    """Antikythera Fragment, Legendary 8/10. Broken corroded-bronze plate standing in a brass cradle on a walnut plinth, face
    covered in interlocking Cogs, scale rings and a crank, with one brass Gear (Replace) missing. ~2.4 wide, 2.4 tall."""
    P = []
    P.append(part(box("pl", (2.4, 1.0, 0.2), (0, 0, 0.1)), "Plinth", "walnut", WD, bevel=0.04, subsurf=1))
    P.append(part([box("c", (0.12, 0.5, 0.5), (x, 0, 0.45)) for x in (-0.8, 0.8)], "Cradle", "brass", BR, bevel=0.02))
    zc = 1.35
    plate = cyl(1.05, 0.14, (0, 0, zc), (PI / 2, 0, 0), 9)
    P.append(part(plate, "Plate", "copper", (0.5, 0.55), bevel=0.02))
    P.append(part([torus("sr%d" % i, r, 0.03, (0.0, -0.1, zc), (PI / 2, 0, 0), 56, 6) for i, r in enumerate((0.95, 0.88))], "Scale", "verdigris", (0.3, 0.5)))
    ticks = []
    for k in range(36):
        a = k * PI / 18
        t = box("t", (0.025, 0.03, 0.06), (0.915 * math.cos(a), -0.11, zc + 0.915 * math.sin(a)))
        ticks.append(rot(t, 0, a, 0) if False else t)
    P.append(part(ticks, "Ticks", "ink", EN))
    cogs = [gear(0.5, 0.42, 20, 0.08, (-0.35, -0.16, zc + 0.15), (PI / 2, 0, 0)),
            gear(0.34, 0.28, 14, 0.08, (0.4, -0.17, zc - 0.28), (PI / 2, 0, 0.1)),
            gear(0.24, 0.19, 12, 0.08, (-0.1, -0.18, zc - 0.62), (PI / 2, 0, 0.2))]
    P.append(part(cogs, "Cogs", "verdigris", (0.6, 0.45)))
    P.append(part(gear(0.3, 0.24, 16, 0.08, (0.45, -0.16, zc + 0.5), (PI / 2, 0, 0.1)), "Gear", "deepbrass", DB))
    axles = [cyl(0.05, 0.14, (x, -0.2, z), (PI / 2, 0, 0), 12) for x, z in ((-0.35, zc + 0.15), (0.4, zc - 0.28), (-0.1, zc - 0.62))]
    P.append(part(axles, "Axles", "chrome", CH))
    crank = tube("cr", [(1.0, -0.1, zc - 0.1), (1.25, -0.4, zc - 0.1), (1.25, -0.65, zc - 0.1)], [1, 1, 1], bevel=0.04, resolution=6)
    P.append(part([crank, sphere("kn", 0.1, (1.25, -0.72, zc - 0.1), segments=10, rings=6)], "Crank", "deepbrass", DB))
    P.append(part([torus("ph", 0.2, 0.025, (0.0, -0.12, zc + 0.75), (PI / 2, 0, 0), 24, 6), gem(0.07, (0.0, -0.14, zc + 0.75))], "Dial", "ivory", (0.0, 0.3)))
    P.append(part([gem(0.07, (0.8 * math.cos(a), -0.12, zc + 0.8 * math.sin(a)), (1, 1, 1)) for a in (0.4, 1.9, 3.5, 5.2)], "Gems", "ice", GL, smooth=False))
    return P


def build_mask():
    """Pharaoh's Singing Scarab Mask, Mythic 9/10. Tall funerary mask: deep-brass face, lapis nemes headdress with brass stripes,
    scarab on the brow, a lapis beard, wide broad Collar with turquoise Inlay plaque (Reassemble), and a fan of brass Pipes
    behind it that sing. On a stepped sandstone plinth. ~3.0 wide, 3.6 tall."""
    P = []
    pl = lathe("p", [(0, 0), (1.5, 0), (1.55, 0.08), (1.5, 0.22), (1.2, 0.3), (1.15, 0.44), (0, 0.44)], steps=32)
    P.append(part(pl, "Plinth", "sandstone", ST))
    P.append(part(torus("pt", 1.4, 0.03, (0, 0, 0.22), major_seg=32, minor_seg=5), "Trim", "brass", BR))
    z0 = 0.44
    P.append(part(lathe("co", [(0, 0), (0.7, 0), (1.1, 0.1), (1.35, 0.3), (1.38, 0.42), (0.9, 0.5), (0.0, 0.55)], steps=32), "Collar", "deepbrass", DB))
    P[-1].location = (0, 0, z0)
    bpy.context.view_layer.objects.active = P[-1]
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    P.append(part([torus("cb%d" % i, r, 0.04, (0, 0, z0 + 0.62 + 0.0), major_seg=28, minor_seg=4) for i, r in enumerate((0.95, 1.15, 1.32))], "Beads", "lapis", EN))
    P[-1].location.z = z0 + 0.52
    P.append(part(sphere("f", 0.8, (0, 0, z0 + 1.5), (0.85, 0.72, 1.12), 28, 16), "Face", "deepbrass", DB))
    P.append(part([sphere("e", 0.11, (sx * 0.27, -0.55, z0 + 1.65), (1.5, 0.5, 0.8), 10, 6) for sx in (-1, 1)], "Eyes", "ivory", EN))
    P.append(part([sphere("k", 0.075, (sx * 0.27, -0.58, z0 + 1.65), (1.5, 0.4, 0.8), 8, 6) for sx in (-1, 1)] + [tube("kb%d" % i, [(sx * 0.12, -0.56, z0 + 1.78 + 0.03 * i), (sx * 0.5, -0.5, z0 + 1.8 + 0.03 * i)], [1, 1], bevel=0.018, resolution=4) for sx in (-1, 1) for i in range(1)], "Kohl", "ink", EN))
    P.append(part(sphere("n", 0.12, (0, -0.68, z0 + 1.37), (0.6, 0.8, 1.4), 10, 8), "Nose", "deepbrass", DB))
    P.append(part(sphere("m", 0.17, (0, -0.62, z0 + 1.03), (1.4, 0.45, 0.5), 12, 8), "Lips", "terracotta", EN))
    nemes = sphere("n", 1.0, (0, 0.55, z0 + 1.95), (1.0, 0.95, 1.05), 28, 16)
    P.append(part(nemes, "Nemes", "lapis", (0.2, 0.2)))
    lap = []
    for sx in (-1, 1):
        lap.append(box("l", (0.42, 0.34, 1.3), (sx * 0.92, -0.2, z0 + 1.15)))
        lap[-1].rotation_euler = (0, sx * 0.1, 0)
    P.append(part(lap, "Lappets", "lapis", (0.2, 0.2), bevel=0.03))
    stripes = [torus("s%d" % i, 0.98 - 0.04 * i, 0.03, (0, 0.45, z0 + 1.95 + 0.17 * i), (0.28, 0, 0), 28, 4) for i in range(4)]
    P.append(part(stripes, "Stripes", "deepbrass", DB))
    P.append(part([box("ls%d" % i, (0.43, 0.36, 0.06), (sx * 0.92, -0.2, z0 + 0.7 + 0.25 * i)) for sx in (-1, 1) for i in range(4)], "Bands", "deepbrass", DB))
    P.append(part(cone(0.13, 0.06, 0.55, (0, -0.5, z0 + 0.42), (0.15, 0, 0), 4), "Beard", "lapis", EN))
    P[-1].rotation_euler = (0, 0, PI / 4)
    sb = sphere("sb", 0.14, (0, -0.62, z0 + 2.3), (1.0, 0.7, 0.7), 14, 8)
    wings = [rot(sphere("sw", 0.2, (sx * 0.27, -0.6, z0 + 2.3), (1, 0.3, 0.45), 10, 6), 0, 0, sx * 0.2) for sx in (-1, 1)]
    P.append(part([sb] + wings, "Scarab", "turquoise", (0.1, 0.2)))
    inl = [box("i", (0.6, 0.1, 0.28), (0, -1.33, z0 + 0.4)), sphere("iw", 0.2, (-0.45, -1.3, z0 + 0.4), (1.0, 0.25, 0.6), 10, 6), sphere("iw2", 0.2, (0.45, -1.3, z0 + 0.4), (1.0, 0.25, 0.6), 10, 6)]
    P.append(part(inl, "Inlay", "turquoise", (0.1, 0.15)))
    pipes = []
    for i, x in enumerate((-0.9, -0.45, 0.0, 0.45, 0.9)):
        h = 1.6 + 0.35 * math.cos(x * 1.5)
        pipes.append(cyl(0.07, h, (x, 0.95, z0 + 0.5 + h / 2), (0, 0, 0), 14))
        pipes.append(cyl(0.1, 0.06, (x, 0.95, z0 + 0.5 + h), (0, 0, 0), 14))
    P.append(part(pipes, "Pipes", "chrome", CH))
    P.append(part([gem(0.08, (1.3 * math.cos(a), 1.3 * math.sin(a), z0 + 0.15), (1, 1, 1.2)) for a in [k * PI / 4 for k in range(8)]], "Gems", "ice", GL, smooth=False))
    return P


def build_skull():
    """Whispering Obsidian Skull, Secret 9.5/10. Giant glassy obsidian skull with a separate Jaw (Replace), bone teeth, steel
    cheek studs, glowing Eyes (Neon in Studio), a ring of floating Runes (Neon) and obsidian Shards, on a tiered obsidian
    plinth. ~2.8 wide, 3.4 tall."""
    P = []
    P.append(part(lathe("p", [(0, 0), (1.4, 0), (1.45, 0.08), (1.4, 0.24), (1.0, 0.34), (0.9, 0.5), (0, 0.5)], steps=44), "Plinth", "ink", EN))
    P.append(part(torus("pt", 1.3, 0.04, (0, 0, 0.16), major_seg=44, minor_seg=6), "Trim", "steel", EN))
    z0 = 0.5
    cran = sphere("c", 0.95, (0, 0.05, z0 + 1.7), (0.95, 1.05, 1.0), 40, 24)
    cheeks = [sphere("ch", 0.3, (sx * 0.42, -0.62, z0 + 1.15), (1.0, 0.7, 0.9), 14, 10) for sx in (-1, 1)]
    mx = sphere("mx", 0.5, (0, -0.55, z0 + 1.0), (1.0, 0.7, 0.65), 20, 12)
    P.append(part([cran] + cheeks + [mx], "Skull", "obsidian", OB))
    P.append(part([sphere("br", 0.2, (sx * 0.35, -0.85, z0 + 1.62), (1.3, 0.5, 0.5), 10, 6) for sx in (-1, 1)], "Brow", "obsidian", OB))
    P.append(part(sphere("ns", 0.12, (0, -0.9, z0 + 1.3), (0.7, 0.4, 1.2), 10, 6), "Nasal", "ink", EN))
    P.append(part([sphere("e", 0.19, (sx * 0.37, -0.88, z0 + 1.55), (1.1, 0.8, 1.0), 12, 8) for sx in (-1, 1)], "Eyes", "neonteal", (0.0, 0.1)))
    teeth = [box("t", (0.09, 0.09, 0.17), (-0.36 + 0.09 * k, -0.93 + 0.05 * abs(k - 4) * 0.1 - 0.0, z0 + 0.88)) for k in range(9)]
    for k, t in enumerate(teeth):
        a = (k - 4) * 0.22
        t.location = (0.52 * math.sin(a), -0.52 * math.cos(a) - 0.4, z0 + 0.88)
    P.append(part(teeth, "Teeth", "bone", (0.0, 0.3), bevel=0.012))
    jaw_mesh = sphere("jm", 0.55, (0, -0.3, z0 + 0.5), (0.95, 0.9, 0.35), 20, 10)
    lt = [box("lt", (0.09, 0.09, 0.14), (0, 0, z0 + 0.7)) for k in range(7)]
    for k, t in enumerate(lt):
        a = (k - 3) * 0.24
        t.location = (0.5 * math.sin(a), -0.35 - 0.5 * math.cos(a), z0 + 0.72)
    ramus = [box("rm", (0.12, 0.12, 0.45), (sx * 0.72, 0.0, z0 + 0.95)) for sx in (-1, 1)]
    P.append(part([jaw_mesh] + lt + ramus, "Jaw", "obsidian", OB))
    P.append(part([cyl(0.045, 0.12, (sx * 0.62, -0.6, z0 + 1.25), (0, PI / 2, 0), 10) for sx in (-1, 1)], "Studs", "steel", EN))
    runes = []
    for k in range(12):
        a = k * PI / 6
        r = box("r", (0.1, 0.05, 0.28), (1.35 * math.cos(a), 1.35 * math.sin(a), z0 + 1.7 + 0.25 * math.sin(a * 3)))
        runes.append(rot(r, 0.0, 0.3 * math.sin(k), a + PI / 2))
    P.append(part(runes, "Runes", "neonteal", (0.0, 0.1)))
    P.append(part(torus("hr", 1.3, 0.025, (0, 0, z0 + 1.7), (0.1, 0.05, 0), 56, 6), "Halo", "steel", EN))
    P.append(part([gem(0.11, (1.05 * math.cos(a), 1.05 * math.sin(a), z0 + 0.35 + 0.28 * (k % 3)), (0.7, 0.7, 1.6)) for k, a in enumerate([k * PI / 4 + 0.3 for k in range(8)])], "Shards", "obsidian", OB, smooth=False))
    return P


def build_ark():
    """Ark of the Star Keepers, Relic 10/10. Indigo ark on a stepped sandstone plinth: deep-brass bands and corner posts,
    carrying poles through brass rings, a stepped arched Lid (Reassemble) set with moonstone stars, two kneeling winged
    sentinels at the ends, a floating Orb (Neon in Studio) with a halo, and a front Lever (Switch). ~3.2 wide, 3.6 tall."""
    P = []
    pl = lathe("p", [(0, 0), (1.55, 0), (1.6, 0.06), (1.55, 0.2), (1.35, 0.28), (1.3, 0.4), (0, 0.4)], steps=4)
    pl.rotation_euler = (0, 0, PI / 4)
    P.append(part(box("p1", (3.2, 1.6, 0.14), (0, 0, 0.07)), "Plinth", "sandstone", ST, bevel=0.03, subsurf=1))
    P.append(part([box("p2", (3.0, 1.4, 0.14), (0, 0, 0.21)), box("p3", (2.2, 1.0, 0.1), (0, 0, 0.33))], "Steps", "darkwalnut", WD, bevel=0.02))
    bpy.data.objects.remove(pl, do_unlink=True)
    z0 = 0.38
    P.append(part(box("c", (2.0, 0.9, 0.95), (0, 0, z0 + 0.475)), "Chest", "indigo", (0.3, 0.3), bevel=0.04, subsurf=1))
    P.append(part([box("b", (2.04, 0.94, 0.07), (0, 0, z0 + zz)) for zz in (0.12, 0.86)] + [box("v", (0.12, 0.94, 0.98), (x, 0, z0 + 0.49)) for x in (-0.98, 0.98)], "Bands", "deepbrass", DB, bevel=0.015))
    P.append(part([box("v2", (0.1, 0.95, 0.99), (x, 0, z0 + 0.49)) for x in (-0.45, 0.45)], "Straps", "deepbrass", DB, bevel=0.012))
    zl = z0 + 0.95
    lid = [box("l1", (2.12, 1.0, 0.16), (0, 0, zl + 0.08)), box("l2", (1.8, 0.82, 0.14), (0, 0, zl + 0.23)), box("l3", (1.4, 0.64, 0.12), (0, 0, zl + 0.36)),
           sphere("l4", 0.5, (0, 0, zl + 0.42), (1.3, 0.62, 0.32), 20, 10)]
    P.append(part(lid, "Lid", "lapis", (0.3, 0.25), bevel=0.02))
    P.append(part([gem(0.08, (x, -0.52, zl + 0.08), (1, 0.5, 1)) for x in (-0.75, -0.25, 0.25, 0.75)] + [gem(0.1, (x, -0.2, zl + 0.54), (1, 1, 0.8)) for x in (-0.3, 0.0, 0.3)], "Stars", "moon", GL, smooth=False))
    P.append(part([box("rg", (0.08, 0.08, 0.08), (x, y, z0 + 0.5)) for x in (-1.0, 1.0) for y in (-0.34, 0.34)], "Rings", "deepbrass", DB))
    poles = [cyl(0.055, 2.9, (0, y, z0 + 0.5), (0, PI / 2, 0), 14) for y in (-0.34, 0.34)]
    P.append(part(poles, "Poles", "brass", BR))
    P.append(part([sphere("pe", 0.09, (sx * 1.46, y, z0 + 0.5), segments=10, rings=6) for sx in (-1, 1) for y in (-0.34, 0.34)], "PoleCaps", "deepbrass", DB))
    sen = []
    for sx in (-1, 1):
        x = sx * 1.3
        body = sphere("sb", 0.24, (x, 0.0, 0.8), (0.9, 0.8, 1.7), 14, 10)
        head = sphere("sh", 0.18, (x, 0.0, 1.45), (1, 1, 1.05), 12, 8)
        base = cyl(0.25, 0.1, (x, 0.0, 0.46), verts=16)
        arm = tube("sa", [(x, -0.12, 1.1), (x + sx * 0.0, -0.4, 1.0), (x, -0.55, 1.2)], [1, 1, 1], bevel=0.06, resolution=6)
        sen += [body, head, base, arm]
    P.append(part(sen, "Sentinels", "bone", (0.1, 0.3)))
    wings = []
    for sx in (-1, 1):
        for yy in (-1, 1):
            w = sphere("sw", 0.5, (sx * 1.3, yy * 0.4, 1.1), (0.08, 0.55, 1.15), 12, 8)
            wings.append(rot(w, yy * 0.35, 0, 0))
    P.append(part(wings, "Wings", "lapis", (0.3, 0.25)))
    P.append(part([sphere("h", 0.19, (sx * 1.3, 0.0, 1.62), (1, 1, 0.12), 12, 6) for sx in (-1, 1)] + [torus("hh", 0.2, 0.025, (sx * 1.3, 0.0, 1.62), (0, 0, 0), 20, 5) for sx in (-1, 1)], "Crowns", "deepbrass", DB))
    P.append(part(sphere("o", 0.3, (0, 0, zl + 1.2), segments=24, rings=14), "Orb", "neonteal", (0.0, 0.1)))
    P.append(part([torus("or1", 0.55, 0.03, (0, 0, zl + 1.2), (0.4, 0.2, 0), 44, 6), torus("or2", 0.7, 0.025, (0, 0, zl + 1.2), (-0.5, 0.3, 0), 44, 6)], "Halo", "chrome", CH))
    P.append(part([gem(0.1, (0.95 * math.cos(a), 0.95 * math.sin(a) * 0.6, zl + 1.2 + 0.3 * math.sin(a * 2)), (0.7, 0.7, 1.5)) for a in [k * PI / 4 for k in range(8)]], "Shards", "moon", GL, smooth=False))
    P.append(part([cyl(0.03, 0.4, (0, -0.48, z0 + 0.65), (PI / 2, 0, 0), 8), box("lb", (0.2, 0.04, 0.14), (0, -0.5, z0 + 0.5)),
                   tube("lv", [(0, -0.58, z0 + 0.65), (0.0, -0.66, z0 + 0.9)], [1, 1], bevel=0.035, resolution=6), sphere("lk", 0.07, (0.0, -0.67, z0 + 0.95), segments=10, rings=6)], "Lever", "deepbrass", DB))
    return P


ITEMS = {
    "ScarabSunDial": (build_sundial, "Epic 6/10", ["Dial", "Plinth", "Ring", "Scarab"], [(-0.3, -0.55), (0.35, -0.5), (0.5, 0.3)], [(-0.5, 0.3), (0.0, 0.55)], ["Gnomon"], False, (4.8, 2.0, 0.6)),
    "AthenianOwlAmphora": (build_amphora, "Epic 6/10", ["Body", "Plinth", "Stand", "Rim"], [(-0.2, -0.8), (0.3, -0.75), (0.0, -0.7)], [(-0.65, 0.2), (0.6, 0.3)], ["Handle"], False, (5.5, 2.3, 1.4)),
    "AntikytheraFragment": (build_antikythera, "Legendary 8/10", ["Plate", "Plinth", "Cradle", "Cogs"], [(-0.6, -0.2), (0.6, -0.2), (0.0, -0.3)], [(-0.3, 0.1), (0.4, 0.1)], ["Gear"], True, (7.0, 2.8, 1.4)),
    "PharaohsSingingScarabMask": (build_mask, "Mythic 9/10", ["Face", "Plinth", "Collar", "Nemes"], [(-0.6, -1.0), (0.0, -1.1), (0.6, -1.0)], [(1.0, 0.4), (-1.0, 0.4)], ["Inlay"], False, (10.0, 3.8, 1.9)),
    "WhisperingObsidianSkull": (build_skull, "Secret 9.5/10", ["Skull", "Plinth", "Teeth", "Trim"], [(-0.5, -1.0), (0.0, -1.1), (0.5, -1.0)], [(1.0, 0.3), (-1.0, 0.3)], ["Jaw"], True, (9.5, 3.6, 1.7)),
    "ArkOfTheStarKeepers": (build_ark, "Relic 10/10", ["Chest", "Plinth", "Bands", "Lid"], [(-0.6, -0.5), (0.2, -0.55), (0.8, -0.45)], [(-0.9, 0.2), (0.9, 0.3)], ["Lid"], False, (11.0, 4.2, 1.8)),
}

if __name__ == "__main__":
    main(ITEMS, "grand_museum_wrap_configs.lua")
