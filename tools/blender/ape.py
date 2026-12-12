"""Dusty Finds "Ape": an Italian three-wheeled mini taxi (Piaggio Ape Calessino style) that replaces the Filipino tricycle.
About 9.6 long x 4.8 wide x 6.4 tall: one front wheel under a scooter-style nose, a rounded two-seat cab, an open rear
passenger bench under a striped canopy held by four chrome posts, two small rear wheels, chrome bumper, round headlight,
a cream roof, a bell and a flower box. Same footprint as the tricycle, so TricycleService and its routes do not change.
Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/ape.py
Writes assets/ape/ape.fbx (one shared mesh) + textures/ (shared maps, one Body colour map and one sign atlas per Ape
DF-01..DF-04) + previews/.
Front = Blender -Y (Roblox -Z), up = Blender Z (Roblox Y), wheels touch Z 0. Our own text only.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import vehicle_common as V  # noqa: E402

OUT = os.path.join(V.ROOT, "assets", "ape")
TEX = os.path.join(OUT, "textures")
PRE = os.path.join(OUT, "previews")

# number, label, body colour, canopy stripe colour
FLEET = [
    ("DF-01", "PIAZZA", "7FC8B2", "E8503F"),   # mint / red stripes
    ("DF-02", "PIAZZA", "E8503F", "F4EBD8"),   # red / cream stripes
    ("DF-03", "LIDO", "6FA8DC", "F4EBD8"),     # sky blue / cream stripes
    ("DF-04", "LIDO", "F2C94C", "2E7D5B"),     # sun yellow / green stripes
]

V.reset()
os.makedirs(TEX, exist_ok=True)

atlases = []
uv = None
for num, label, base, accent in FLEET:
    p = os.path.join(TEX, f"ape_signs_{num.replace('-', '')}.png")
    uv = V.sign_atlas(p, [
        (0, 0.20, f"{label}\n{num}", "F4EBD8", "1B2A38", 2, 0.0),
        (2, 0.18, num, "F4EBD8", "1B2A38"),
        (3, 0.13, "Ciao!", "E8503F", "FFFFFF"),
    ])
    atlases.append(p)

base0, acc0 = V.rgb(FLEET[0][2]), V.rgb(FLEET[0][3])
body_paint = V.paint("BodyPaint", base0, rough=0.3)
cream = V.paint("Cream", V.rgb("F4EBD8"), rough=0.4)
canopy = V.striped_paint("Canopy", acc0, V.rgb("F4EBD8"), scale=2.6, direction="X")
chrome = V.chrome("Chrome")
tyre = V.rubber("Tyre")
black = V.paint("Black", V.rgb("202226"), rough=0.6)
seat_m = V.paint("Seat", V.rgb("7A3B2E"), rough=0.7)  # warm leather brown
lens = V.paint("Lens", V.rgb("FFF2CC"), rough=0.08)
glassm = V.paint("Visor", V.rgb("C9DCE6"), rough=0.1)
tail = V.paint("Tail", V.rgb("D42A20"), rough=0.3)
leaf = V.paint("Leaf", V.rgb("3E8E52"), rough=0.7)
bloom = V.paint("Bloom", V.rgb("F28AA6"), rough=0.6)

body, chromeparts, wheels = [], [], []
B, C, Wl = body.append, chromeparts.append, wheels.append
HW = 2.0   # rear wheel track half-width
RY = 2.6   # rear axle Y
FY = -3.7  # front wheel Y
FLOOR = 1.0
ROOF = 6.6  # canopy raised so tall seated avatars (head top ~ seat + 4.4) clear it


def wheel(x, y, r, w):
    Wl(V.cylinder("Tyre", r, w, (x, y, r), "X", tyre, verts=22))
    C(V.cylinder("Rim", r * 0.68, w + 0.02, (x, y, r), "X", chrome, verts=18))
    Wl(V.cylinder("RimInner", r * 0.58, w + 0.03, (x, y, r), "X", black, verts=18))
    C(V.cylinder("Hub", r * 0.18, w + 0.1, (x, y, r), "X", chrome, verts=10))


# ---- wheels --------------------------------------------------------------------------------------------------------
wheel(0.0, FY, 0.8, 0.45)
wheel(-HW, RY, 0.8, 0.5)
wheel(HW, RY, 0.8, 0.5)
C(V.arch("FrontFender", 0.92, 0.07, 0.6, (0.0, FY, 0.8), chrome, segs=10, start=0.15, end=math.pi * 0.85))

# ---- chassis and nose ----------------------------------------------------------------------------------------------
B(V.box("Floor", (4.2, 8.4, 0.35), (0, -0.2, FLOOR), body_paint, bevel=0.12))
B(V.box("NoseLow", (2.6, 2.4, 1.6), (0, -3.5, 1.9), body_paint, bevel=0.45, segments=4))   # rounded scooter nose
B(V.box("Dash", (3.6, 1.2, 1.5), (0, -1.9, 2.5), body_paint, bevel=0.3, segments=3))
B(V.box("Apron", (1.6, 0.12, 1.1), (0, -4.78, 1.6), cream, bevel=0.05))  # cream front shield panel
C(V.cylinder("HeadRing", 0.5, 0.3, (0, -4.82, 2.5), "Y", chrome, verts=20))
B(V.cylinder("Headlight", 0.42, 0.34, (0, -4.86, 2.5), "Y", lens, verts=20))
C(V.tube("Bumper", [(-1.3, -4.95, 1.3), (-0.6, -5.05, 1.2), (0.6, -5.05, 1.2), (1.3, -4.95, 1.3)], 0.09, chrome))
for dx in (-0.95, 0.95):
    B(V.sphere("Indicator", 0.14, (dx, -4.7, 2.9), mat=lens, seg=10, rings=6))

# ---- driver cab (rounded, open sides with half doors) ---------------------------------------------------------------
B(V.box("CabBack", (3.6, 0.25, 2.2), (0, -0.15, 3.0), body_paint, bevel=0.1))
for x in (-1.7, 1.7):
    B(V.box("HalfDoor", (0.2, 2.0, 1.1), (x, -1.4, 2.35), body_paint, bevel=0.1))
    C(V.box("DoorTrim", (0.22, 2.02, 0.07), (x, -1.4, 2.93), chrome))
    C(V.tube("PillarA", [(x * 0.96, -2.55, 2.5), (x * 0.9, -2.35, ROOF - 0.5)], 0.08, chrome))
B(V.box("Windshield", (3.3, 0.08, 1.5), (0, -2.65, 4.05), glassm, bevel=0.04))
C(V.tube("WShieldFrame", [(-1.68, -2.65, 3.3), (-1.68, -2.65, 4.8), (1.68, -2.65, 4.8), (1.68, -2.65, 3.3)], 0.06, chrome))
B(V.box("DriverSeat", (3.0, 1.0, 0.4), (0, -0.9, 2.1), seat_m, bevel=0.14))
B(V.box("DriverBack", (3.0, 0.3, 1.0), (0, -0.4, 2.7), seat_m, bevel=0.14))
C(V.tube("Handlebar", [(-1.0, -2.4, 3.1), (-0.5, -2.5, 3.0), (0.5, -2.5, 3.0), (1.0, -2.4, 3.1)], 0.06, chrome))

# ---- rear passenger bench ------------------------------------------------------------------------------------------
B(V.box("RearSeat", (3.4, 1.2, 0.42), (0, 1.5, 1.95), seat_m, bevel=0.15))
B(V.box("RearBack", (3.4, 0.3, 1.2), (0, 2.5, 2.8), seat_m, bevel=0.15))
for x in (-1.85, 1.85):
    B(V.box("RearSide", (0.18, 3.0, 0.85), (x, 1.5, 1.85), body_paint, bevel=0.07))
B(V.box("RearBox", (3.9, 0.2, 1.6), (0, 3.8, 1.8), body_paint, bevel=0.1))
B(V.box("TailLight", (0.5, 0.1, 0.25), (-1.2, 3.95, 2.0), tail))
B(V.box("TailLight2", (0.5, 0.1, 0.25), (1.2, 3.95, 2.0), tail))
for x in (-HW - 0.2, HW + 0.2):
    C(V.arch("RearFender", 0.92, 0.07, 0.75, (x * 0.99, RY, 0.8), chrome, segs=10, start=0.1, end=math.pi * 0.9))

# ---- striped canopy on four posts ----------------------------------------------------------------------------------
for x in (-1.8, 1.8):
    for y in (-2.3, 3.1):
        C(V.tube("Post", [(x, y, 2.3), (x, y, ROOF - 0.25)], 0.08, chrome))
B(V.box("CanopyTop", (4.4, 6.0, 0.28), (0, 0.4, ROOF), canopy, bevel=0.12))
B(V.box("CanopyDome", (3.6, 5.0, 0.3), (0, 0.4, ROOF + 0.3), canopy, bevel=0.14, segments=3))
for y in (-2.65, 3.45):
    B(V.box("Valance", (4.4, 0.12, 0.55), (0, y, ROOF - 0.25), cream, bevel=0.05))
for x in (-2.25, 2.25):
    B(V.box("ValanceSide", (0.12, 6.0, 0.4), (x, 0.4, ROOF - 0.18), cream, bevel=0.05))
C(V.sphere("Bell", 0.22, (0.0, -2.8, ROOF + 0.15), (1, 1, 1), chrome, seg=12, rings=8))

# ---- flower box on the nose (a little Italian charm) ---------------------------------------------------------------
B(V.box("FlowerBox", (1.8, 0.5, 0.45), (0, -3.6, 3.0), cream, bevel=0.06))
for i in range(5):
    x = -0.7 + i * 0.35
    B(V.sphere("Leaf", 0.2, (x, -3.6, 3.3), (1, 1, 0.8), leaf, seg=8, rings=6))
    B(V.sphere("Bloom", 0.14, (x, -3.6, 3.5 + (i % 2) * 0.1), mat=bloom, seg=8, rings=6))

signs = [
    V.sign_quad("NumberL", (-2.1, -0.4, 2.0), 1.0, 0.5, "-X", uv[2], push=0.05),
    V.sign_quad("NumberR", (2.1, -0.4, 2.0), 1.0, 0.5, "+X", uv[2], push=0.05),
    V.sign_quad("RearPlate", (0, 3.9, 1.35), 1.2, 0.5, "+Y", uv[0], push=0.06),
    V.sign_quad("Greeting", (0, 3.9, 2.2), 1.0, 0.35, "+Y", uv[3], push=0.06),
]

body_o = V.join(body, "Body")
chrome_o = V.join(chromeparts, "Chrome")
wheels_o = V.join(wheels, "Wheels")
signs_o = V.join(signs, "Signs")
print("[ape] triangles:", {o.name: V.tris(o) for o in (body_o, chrome_o, wheels_o, signs_o)})

maps = {}
for o in (body_o, chrome_o, wheels_o):
    V.smart_uv(o)
    maps[o.name] = V.bake_maps(o, TEX, "ape_" + o.name.lower())


def set_colours(base_hex, acc_hex):
    base, acc = V.rgb(base_hex), V.rgb(acc_hex)
    body_paint.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = base
    ramp = [n for n in canopy.node_tree.nodes if n.type == "VALTORGB"][0]
    ramp.color_ramp.elements[0].color = acc


for num, label, base, acc in FLEET:
    set_colours(base, acc)
    V.bake_maps(body_o, TEX, f"ape_body_{num.replace('-', '')}", color_only=True)

maps["Body"]["color"] = os.path.join(TEX, "ape_body_DF01_color.png")
for o in (body_o, chrome_o, wheels_o):
    V.swap_material(o, V.baked_material(o.name + "_baked", maps[o.name]))
V.swap_material(signs_o, V.sign_material("Signs_mat", atlases[0]))

V.export_fbx(os.path.join(OUT, "ape.fbx"), [body_o, chrome_o, wheels_o, signs_o])
V.previews(PRE, "ape", 6, 2.6, [
    ("front34", (-9, -12, 5)),
    ("side", (-15, 0.2, 3.0)),
    ("rear", (9, 12, 5.5)),
])
print("[ape] done:", OUT)

# GLB with embedded textures for the Open Cloud upload (assets/models is the approved upload folder). Textures only
# travel inside the GLB, so the Studio import needs no manual texture step.
import bpy  # noqa: E402

bpy.ops.object.select_all(action="DESELECT")
for o in (body_o, chrome_o, wheels_o, signs_o):
    o.select_set(True)
glb = os.path.join(V.ROOT, "assets", "models", "ApeCalessino.glb")
os.makedirs(os.path.dirname(glb), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=glb, use_selection=True, export_format="GLB", export_yup=True)
print("[ape] glb:", glb, os.path.getsize(glb))

# Colourway body maps 2-4 go next to the GLB (approved upload folder); DF-01 is already embedded in the GLB.
import shutil  # noqa: E402

for _n in ("02", "03", "04"):
    shutil.copy(os.path.join(TEX, f"ape_body_DF{_n}_color.png"), os.path.join(V.ROOT, "assets", "models", f"ApeBody_DF{_n}.png"))
