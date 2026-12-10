"""One Phase-4 pipeline pilot. Does not edit shared helpers or production assets.
Front = Blender +Y; origin = footprint centre at ground level.
Writes only its own new phase4 directory. Run once; refuses to overwrite exports.
"""
import bpy
import json
import math
from pathlib import Path
from mathutils import Vector

OUT = Path(__file__).resolve().parent / "r2"
OUT.mkdir(exist_ok=True)
for filename in ("PandesalBakery_Pilot.glb", "PandesalBakery_Pilot.blend", "blender-preview.png", "blender-report.json"):
    if (OUT / filename).exists():
        raise RuntimeError("Output exists; preserve it and use a new revision directory: " + filename)
bpy.ops.wm.read_factory_settings(use_empty=True)
mats = {}
groups = {}
specs = {
    "Plaster": ("F2D992", 1.0),
    "CreamTrim": ("FFF0D6", 1.0),
    "WoodFrames": ("8B6044", 1.0),
    "RoofTiles": ("B9684C", 1.0),
    "AwningSage": ("739B83", 1.0),
    "AwningCream": ("F5E7C9", 1.0),
    "CapizPanels": ("F6DFB3", 0.72),
    "DoorGlass": ("9FCBD0", 0.35),
    "DarkMetal": ("35464A", 1.0),
    "SignBoard": ("35584E", 1.0),
    "SignLetters": ("FFF2CE", 1.0),
    "BreadEmblem": ("D39845", 1.0),
}
def linear(n):
    return n / 12.92 if n <= 0.04045 else ((n + 0.055) / 1.055) ** 2.4
for name, (hx, alpha) in specs.items():
    rgba = tuple(linear(int(hx[i:i+2], 16) / 255) for i in (0, 2, 4)) + (alpha,)
    m = bpy.data.materials.new(name)
    m.diffuse_color = rgba
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = 0.78
    bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 1:
        m.surface_render_method = "DITHERED"
    mats[name] = m
    groups[name] = []
def add(obj, material):
    obj.data.materials.append(mats[material])
    groups[material].append(obj)
    return obj
def box(name, size, loc, material):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.object
    o.name = name
    o.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return add(o, material)
# 24 x 20 stud envelope, including roof overhangs.
box("Plinth", (23, 19, .4), (0, 0, .2), "CreamTrim")
box("BackWall", (22.4, .4, 8.8), (0, -9.1, 4.8), "Plaster")
for x in (-11, 11):
    box("SideWall", (.4, 18, 8.8), (x, 0, 4.8), "Plaster")
# Front has real openings, not opaque walls behind the transparent panes.
box("FrontLintel", (22.4, .4, 2.0), (0, 9.1, 8.2), "Plaster")
for x in (-10.7, -2.6, 2.6, 10.7):
    box("FrontPier", (.65, .5, 6.4), (x, 9.1, 3.6), "CreamTrim")
for x in (-6.65, 6.65):
    box("WindowSillWall", (7.4, .4, 1.7), (x, 9.1, 1.25), "Plaster")
    box("Sill", (7.6, .8, .22), (x, 9.2, 2.2), "CreamTrim")
    box("CapizPanel", (7.1, .08, 4.3), (x, 9.16, 4.5), "CapizPanels")
    for dx in (-3.55, -1.78, 0, 1.78, 3.55):
        box("WindowVertical", (.13, .22, 4.5), (x+dx, 9.25, 4.5), "WoodFrames")
    for z in (2.25, 3.75, 5.25, 6.75):
        box("WindowHorizontal", (7.25, .22, .13), (x, 9.25, z), "WoodFrames")
# Door glass test remains separated as its own material group.
box("DoorGlass", (4.25, .09, 6.15), (0, 9.17, 3.65), "DoorGlass")
for x in (-2.2, 2.2):
    box("DoorFrame", (.18, .25, 6.5), (x, 9.28, 3.65), "WoodFrames")
box("DoorRail", (4.5, .25, .2), (0, 9.28, 6.85), "WoodFrames")
box("DoorStile", (.15, .25, 6.3), (0, 9.28, 3.65), "WoodFrames")
box("DoorHandle", (.12, .22, .7), (-.3, 9.48, 3.4), "DarkMetal")
# Simple capped gable; reusable asset, no individual roof-tile geometry.
verts = [(-12,-10,9.1),(12,-10,9.1),(-12,10,9.1),(12,10,9.1),
         (-12,0,13),(12,0,13)]
faces = [(0,1,5,4),(4,5,3,2),(0,4,2),(1,3,5),(0,2,3,1)]
me = bpy.data.meshes.new("RoofMesh")
me.from_pydata(verts, [], faces)
me.update()
roof = bpy.data.objects.new("Roof", me)
bpy.context.collection.objects.link(roof)
add(roof, "RoofTiles")
# Roof is solid in the pilot: no shop roof-hiding dependencies.
for x in (-11.3, 11.3):
    box("CornerTrim", (.25, .25, 8.8), (x, 9.2, 4.8), "CreamTrim")
box("Fascia", (18, .3, 1.6), (0, 9.32, 7.9), "SignBoard")
bpy.ops.object.text_add(location=(0, 9.5, 7.43), rotation=(math.pi/2, 0, math.pi))
text = bpy.context.object
text.name = "PandesalLetters"
text.data.body = "PANDESAL"
text.data.align_x = "CENTER"
text.data.size = 1.05
text.data.extrude = .015
bpy.ops.object.convert(target="MESH")
add(bpy.context.object, "SignLetters")
# Flat striped shade stays inside the 24 x 20 footprint.
for i in range(12):
    box("ShadeStripe", (1.45, 1.25, .16), (-8 + i*1.45, 9.31, 6.8),
        "AwningSage" if i % 2 == 0 else "AwningCream")
box("ShadeSupport", (18, .1, .15), (0, 9.92, 6.65), "DarkMetal")
# Original small bread emblem; no external textures, logos, or dependencies.
bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, radius=1, location=(0, -9.36, 5.7))
emblem = bpy.context.object
emblem.scale = (1.2, .16, .65)
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
add(emblem, "BreadEmblem")
# Join by material and use the same ground-centred origin for every object.
parts = []
for name, objects in groups.items():
    if not objects:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    o = bpy.context.object
    o.name = name
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    parts.append(o)
bounds = [o.matrix_world @ Vector(v) for o in parts for v in o.bound_box]
lo = [min(v[i] for v in bounds) for i in range(3)]
hi = [max(v[i] for v in bounds) for i in range(3)]
report = {"units": "1 Blender unit = 1 stud", "front": "Blender +Y", "origin": [0,0,0],
          "boundsMin": lo, "boundsMax": hi, "dimensions": [hi[i]-lo[i] for i in range(3)],
          "objects": []}
for o in parts:
    o.data.calc_loop_triangles()
    report["objects"].append({"name": o.name, "triangles": len(o.data.loop_triangles),
                              "colorHex": specs[o.name][0], "alpha": specs[o.name][1]})
report["triangles"] = sum(p["triangles"] for p in report["objects"])
assert report["dimensions"][0] <= 24.001 and report["dimensions"][1] <= 20.001
# Export only architecture, before adding the preview camera.
bpy.ops.object.select_all(action="DESELECT")
for o in parts:
    o.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.export_scene.gltf(filepath=str(OUT / "PandesalBakery_Pilot.glb"),
    export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "MATERIAL"
scene.display.shading.show_shadows = True
scene.display.shading.show_cavity = True
scene.display.shading.background_type = "WORLD"
scene.world = bpy.data.worlds.new("PreviewWorld")
scene.world.color = (.20, .25, .28)
scene.render.resolution_x = 1100
scene.render.resolution_y = 850
scene.render.resolution_percentage = 100
cam_data = bpy.data.cameras.new("PreviewCamera")
cam = bpy.data.objects.new("PreviewCamera", cam_data)
scene.collection.objects.link(cam)
cam.location = (30, 42, 27)
cam.rotation_euler = (Vector((0,0,5.5)) - cam.location).to_track_quat("-Z","Y").to_euler()
cam_data.type = "ORTHO"
cam_data.ortho_scale = 35
scene.camera = cam
scene.render.filepath = str(OUT / "blender-preview.png")
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "PandesalBakery_Pilot.blend"))
bpy.ops.render.render(write_still=True)
(OUT / "blender-report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print("PILOT_REPORT", json.dumps(report))

