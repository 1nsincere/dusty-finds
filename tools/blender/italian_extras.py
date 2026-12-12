"""Dusty Finds Italian street extras: a parked classic Fiat 500-style city car (photo spot) and a Vespa-style scooter.
Flat colours, no baked textures: each material is its own object, so Studio can recolour the scooter body per scooter
(MeshPart.Color) and the car reads as a clean toy-like prop next to the Ape and jeepney.
Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/italian_extras.py
Writes assets/models/ItalianExtras.glb (Cinquecento_* and Scooter_* objects) + assets/italian/previews/*.png.
1 unit = 1 stud. Front = Blender -Y (Roblox -Z), up = Z, wheels touch Z 0. Our own generic design: no brand badges.
Car: ~9 long x 4.3 wide x 4.6 tall, wheels r 0.75. Scooter: ~6 long x 2 wide x 3.5 tall, wheels r 0.55 (the
Scooter_Wheel object is one wheel centred on its axle, used as the rolling wheel template in Studio).
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import vehicle_common as V  # noqa: E402
import bpy  # noqa: E402

PRE = os.path.join(V.ROOT, "assets", "italian", "previews")
V.reset()

# ---- materials ---------------------------------------------------------------------------------------------------
car_paint = V.paint("CarPaint", V.rgb("8EC9E0"), rough=0.3)      # pastel azzurro
cream = V.paint("Cream", V.rgb("F4EBD8"), rough=0.5)
chrome = V.chrome("Chrome")
tyre = V.rubber("Tyre")
glass = V.paint("Glass", V.rgb("BFD6E2"), rough=0.08)
lens = V.paint("Lens", V.rgb("FFF2CC"), rough=0.08)
tail = V.paint("Tail", V.rgb("D42A20"), rough=0.3)
dark = V.paint("Dark", V.rgb("2A2C31"), rough=0.6)
leather = V.paint("Leather", V.rgb("7A3B2E"), rough=0.7)
wicker = V.paint("Wicker", V.rgb("C8954F"), rough=0.8)
red = V.paint("Gingham", V.rgb("D93A3A"), rough=0.7)
scoot_paint = V.paint("ScootPaint", V.rgb("F4EBD8"), rough=0.3)  # tinted per scooter in Studio

# ================================================================================================================
# CAR (built at the origin)
# ================================================================================================================
cb, cc, cg, cd, cw = [], [], [], [], []   # body, chrome, glass+lens, dark (tyres, trim), wicker basket + cloth
WY, WX, WR = 2.75, 1.95, 0.75   # short wheelbase, wheels at the corners: the "egg" stance

for x in (-WX, WX):
    for y in (-WY, WY):
        cd.append(V.cylinder("CarTyre", WR, 0.55, (x, y, WR), "X", tyre, verts=22))
        cc.append(V.cylinder("Hubcap", WR * 0.55, 0.6, (x, y, WR), "X", chrome, verts=18))
cb.append(V.box("Lower", (4.2, 8.0, 1.7), (0, 0, 1.75), car_paint, bevel=0.7, segments=5))
cb.append(V.sphere("Nose", 1.0, (0, -3.35, 1.95), (2.05, 1.05, 0.95), car_paint, seg=20, rings=12))
cb.append(V.sphere("Tail", 1.0, (0, 3.35, 2.0), (2.05, 1.05, 1.05), car_paint, seg=20, rings=12))
cb.append(V.box("Cabin", (4.0, 4.6, 2.0), (0, 0.35, 3.25), car_paint, bevel=0.5, segments=5))
cb.append(V.sphere("RoofDome", 1.0, (0, 0.35, 4.1), (1.85, 2.15, 0.35), car_paint, seg=20, rings=10))
cw.append(V.box("Sunroof", (2.4, 2.9, 0.14), (0, 0.45, 4.42), cream, bevel=0.06))   # rolled canvas roof
cw.append(V.cylinder("RolledCanvas", 0.2, 2.4, (0, 1.95, 4.45), "X", cream, verts=12))
# windows: thin glass panels flush on the cabin's flat faces
cg.append(V.box("Windshield", (3.0, 0.1, 1.05), (0, -1.98, 3.45), glass, bevel=0.04))
cg.append(V.box("RearWindow", (2.7, 0.1, 0.85), (0, 2.68, 3.5), glass, bevel=0.04))
for x in (-2.0, 2.0):
    cg.append(V.box("SideWindow", (0.1, 3.4, 1.0), (x, 0.35, 3.45), glass, bevel=0.04))
    cc.append(V.tube("SideTrim", [(x * 1.03, -3.6, 2.2), (x * 1.06, 0, 2.2), (x * 1.03, 3.6, 2.2)], 0.05, chrome))
    cc.append(V.box("DoorHandle", (0.12, 0.45, 0.1), (x * 1.06, 1.1, 2.6), chrome))
    cc.append(V.sphere("Mirror", 0.18, (x * 1.1, -1.75, 3.0), (0.6, 1, 0.8), chrome, seg=10, rings=6))
# face: round headlights set into the nose, chrome whiskers, bumpers
for x in (-1.25, 1.25):
    cc.append(V.cylinder("HeadRing", 0.42, 0.25, (x, -4.05, 2.25), "Y", chrome, verts=20))
    cg.append(V.cylinder("Headlight", 0.34, 0.28, (x, -4.09, 2.25), "Y", lens, verts=20))
    cg.append(V.box("TailLight", (0.35, 0.12, 0.55), (x * 1.05, 4.28, 2.2), tail, bevel=0.05))
cc.append(V.tube("Whiskers", [(-0.85, -4.3, 2.4), (0, -4.42, 2.55), (0.85, -4.3, 2.4)], 0.06, chrome))
cc.append(V.tube("FrontBumper", [(-1.9, -4.15, 1.1), (-1.2, -4.5, 1.0), (1.2, -4.5, 1.0), (1.9, -4.15, 1.1)], 0.1, chrome))
cc.append(V.tube("RearBumper", [(-1.9, 4.15, 1.1), (-1.2, 4.5, 1.0), (1.2, 4.5, 1.0), (1.9, 4.15, 1.1)], 0.1, chrome))
# rear luggage rack with a picnic basket + gingham cloth: the photo-spot charm
for x in (-0.9, 0.9):
    cc.append(V.tube("RackRail", [(x, 3.7, 3.0), (x, 4.65, 3.0), (x, 4.65, 2.45)], 0.05, chrome))
cc.append(V.tube("RackBar", [(-0.9, 4.65, 3.0), (0.9, 4.65, 3.0)], 0.05, chrome))
cw.append(V.box("Basket", (1.6, 0.9, 0.7), (0, 4.2, 3.35), wicker, bevel=0.1))
cw.append(V.tube("BasketHandle", [(-0.6, 4.2, 3.7), (0, 4.2, 4.2), (0.6, 4.2, 3.7)], 0.05, wicker))
cw.append(V.box("Cloth", (1.7, 0.95, 0.08), (0, 4.2, 3.72), red, bevel=0.03))
cw.append(V.sphere("Baguette", 0.14, (0.35, 4.05, 3.85), (1, 0.5, 4.2), wicker, seg=10, rings=6))
cw.append(V.sphere("Baguette2", 0.12, (-0.25, 4.25, 3.85), (1, 0.5, 3.6), wicker, seg=10, rings=6))

car_objs = {
    "Cinquecento_Body": V.join(cb, "Cinquecento_Body"),
    "Cinquecento_Chrome": V.join(cc, "Cinquecento_Chrome"),
    "Cinquecento_Glass": V.join(cg, "Cinquecento_Glass"),
    "Cinquecento_Dark": V.join(cd, "Cinquecento_Dark"),
    "Cinquecento_Picnic": V.join(cw, "Cinquecento_Picnic"),
}

# ================================================================================================================
# SCOOTER (built 20 studs to the side, moved back to the origin before export)
# ================================================================================================================
OX = 20.0
sb, sc, sd, sl = [], [], [], []   # body paint, chrome, dark (seat, grips, floor mat), lights
FY, RY, SR = -2.1, 1.95, 0.55

sb.append(V.box("Floorboard", (1.3, 2.2, 0.28), (OX, -0.45, 0.8), scoot_paint, bevel=0.12))
sd.append(V.box("FloorMat", (1.0, 1.8, 0.05), (OX, -0.45, 0.96), dark))
sb.append(V.box("LegShield", (1.7, 0.25, 2.1), (OX, -1.6, 1.9), scoot_paint, bevel=0.45, segments=4))
sb.append(V.sphere("FrontFender", 1.0, (OX, FY, 1.05), (0.42, 0.85, 0.42), scoot_paint, seg=14, rings=8))
sb.append(V.tube("Column", [(OX, -1.75, 3.0), (OX, -1.95, 2.1), (OX, -2.1, 1.3)], 0.16, scoot_paint))
sb.append(V.box("Handlebar", (2.0, 0.35, 0.32), (OX, -1.7, 3.2), scoot_paint, bevel=0.14))
for x in (-1.05, 1.05):
    sd.append(V.cylinder("Grip", 0.11, 0.35, (OX + x, -1.7, 3.2), "X", dark, verts=10))
sc.append(V.cylinder("HeadRing", 0.26, 0.15, (OX, -1.9, 3.25), "Y", chrome, verts=16))
sl.append(V.cylinder("Headlight", 0.21, 0.18, (OX, -1.93, 3.25), "Y", lens, verts=16))
sb.append(V.sphere("RearBody", 1.0, (OX, 1.25, 1.45), (0.85, 1.45, 0.75), scoot_paint, seg=18, rings=10))
sd.append(V.box("Seat", (0.8, 2.0, 0.3), (OX, 0.85, 2.3), leather, bevel=0.14))
sc.append(V.tube("RearRack", [(OX - 0.4, 1.9, 2.25), (OX - 0.4, 2.55, 2.25), (OX + 0.4, 2.55, 2.25), (OX + 0.4, 1.9, 2.25)], 0.04, chrome))
sl.append(V.box("TailLamp", (0.35, 0.12, 0.22), (OX, 2.62, 1.75), tail, bevel=0.04))
for x in (-0.95, 0.95):
    sc.append(V.sphere("Mirror", 0.13, (OX + x * 0.85, -1.75, 3.75), (1, 0.4, 1), chrome, seg=10, rings=6))
    sc.append(V.tube("MirrorStem", [(OX + x * 0.75, -1.7, 3.3), (OX + x * 0.85, -1.75, 3.65)], 0.03, chrome))
sc.append(V.box("Kickstand", (0.1, 0.1, 0.6), (OX - 0.45, 0.4, 0.45), chrome))

# one wheel template (centred on its axle at the origin, axle along X)
wheel = V.join([
    V.cylinder("STyre", SR, 0.32, (0, 0, 0), "X", tyre, verts=20),
    V.cylinder("SRim", SR * 0.62, 0.34, (0, 0, 0), "X", chrome, verts=16),
], "Scooter_Wheel")

scoot_objs = {
    "Scooter_Body": V.join(sb, "Scooter_Body"),
    "Scooter_Chrome": V.join(sc, "Scooter_Chrome"),
    "Scooter_Dark": V.join(sd, "Scooter_Dark"),
    "Scooter_Lights": V.join(sl, "Scooter_Lights"),
}
for o in scoot_objs.values():
    o.location.x -= OX
bpy.ops.object.select_all(action="DESELECT")

allobjs = list(car_objs.values()) + list(scoot_objs.values()) + [wheel]
print("[italian] triangles:", {o.name: V.tris(o) for o in allobjs})

# previews: car alone, scooter (with two wheels shown) beside it
preview_wheels = []
for y in (FY, RY):
    w2 = wheel.copy()
    w2.data = wheel.data.copy()
    w2.location = (8.0, y, SR)
    bpy.context.collection.objects.link(w2)
    preview_wheels.append(w2)
for o in scoot_objs.values():
    o.location.x += 8.0
V.previews(PRE, "italian", 9, 2.2, [
    ("front34", (-12, -16, 7)),
    ("side", (-20, 1.5, 4)),
    ("rear34", (10, 16, 7)),
])
for o in scoot_objs.values():
    o.location.x -= 8.0
for w2 in preview_wheels:
    bpy.data.objects.remove(w2, do_unlink=True)

bpy.ops.object.select_all(action="DESELECT")
for o in allobjs:
    o.select_set(True)
glb = os.path.join(V.ROOT, "assets", "models", "ItalianExtras.glb")
os.makedirs(os.path.dirname(glb), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=glb, use_selection=True, export_format="GLB", export_yup=True)
print("[italian] glb:", glb, os.path.getsize(glb))
