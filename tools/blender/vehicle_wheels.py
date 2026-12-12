"""Dusty Finds rolling wheels: one wheel mesh per vehicle type, so the client can spin each wheel (VehicleDressController).
  ApeWheel:  radius 0.8, width 0.5 (matches ape.py wheel())
  JeepWheel: radius 1.5, width 1.1 (matches jeepney.py tyres, white rim, hub cap, 6 lug nuts)
Each is ONE object (tyre + rim + hub joined), baked to colour/normal/roughness/metal maps, axle along X, centred on the
axle (origin = bounding-box centre) so a CFrame.Angles(a, 0, 0) spin turns it in place.
Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/vehicle_wheels.py
Writes assets/models/VehicleWheels.glb (both wheels, side by side) + assets/vehicle_wheels/textures, previews.
"""

import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
import vehicle_common as V  # noqa: E402

OUT = os.path.join(V.ROOT, "assets", "vehicle_wheels")
TEX = os.path.join(OUT, "textures")
PRE = os.path.join(OUT, "previews")

V.reset()
os.makedirs(TEX, exist_ok=True)

tyre = V.rubber("Tyre")
chrome = V.chrome("Chrome")
black = V.paint("Black", V.rgb("202226"), rough=0.6)
white = V.paint("Rim", V.rgb("E6E8EA"), rough=0.35, metal=0.6)


def ape_wheel(x):
    r, w = 0.8, 0.5
    parts = [
        V.cylinder("Tyre", r, w, (x, 0, 0), "X", tyre, verts=22),
        V.cylinder("Rim", r * 0.68, w + 0.02, (x, 0, 0), "X", chrome, verts=18),
        V.cylinder("RimInner", r * 0.58, w + 0.03, (x, 0, 0), "X", black, verts=18),
        V.cylinder("Hub", r * 0.18, w + 0.1, (x, 0, 0), "X", chrome, verts=10),
    ]
    # 5 spokes so the spin is visible
    for k in range(5):
        a = k * 2 * math.pi / 5
        s = V.box("Spoke", (w + 0.04, 0.08, r * 0.56), (x, 0, 0), chrome)
        s.rotation_euler = (a, 0, 0)
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = s
        s.select_set(True)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
        s.location.z += 0  # stays centred on the axle
        parts.append(s)
    return V.join(parts, "ApeWheel")


def jeep_wheel(x):
    r, w = 1.5, 1.1
    parts = [
        V.cylinder("Tyre", r, w, (x, 0, 0), "X", tyre, verts=24),
        V.cylinder("Rim", 0.85, w + 0.04, (x, 0, 0), "X", white, verts=18),
        V.cylinder("HubCap", 0.32, w + 0.1, (x, 0, 0), "X", chrome, verts=12),
    ]
    for k in range(6):
        a = k * math.pi / 3
        parts.append(V.cylinder("Lug", 0.07, w + 0.12, (x, math.cos(a) * 0.55, math.sin(a) * 0.55), "X", chrome, verts=6))
    return V.join(parts, "JeepWheel")


ape = ape_wheel(0.0)
jeep = jeep_wheel(4.0)
for o in (ape, jeep):
    V.smart_uv(o)
    V.swap_material(o, V.baked_material(o.name + "_baked", V.bake_maps(o, TEX, o.name.lower())))
print("[wheels] triangles:", {o.name: V.tris(o) for o in (ape, jeep)})

bpy.ops.object.select_all(action="DESELECT")
for o in (ape, jeep):
    o.select_set(True)
glb = os.path.join(V.ROOT, "assets", "models", "VehicleWheels.glb")
bpy.ops.export_scene.gltf(filepath=glb, use_selection=True, export_format="GLB", export_yup=True)
V.previews(PRE, "wheels", 4, 0.0, [("side", (-8, -6, 2))])
print("[wheels] glb:", glb)
