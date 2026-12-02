"""ShinShin's Mansion: exterior decor kit (Blender 5.x, headless). Phase 1 of docs/16 (mansion).

Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/shinshin_mansion_kit.py
Writes assets/models/ShinShinMansionKit.glb + assets/previews/ShinShinMansionKit.png.

Everything you can WALK into (floors, walls, stairs) is built in Studio from Parts so it collides exactly. This kit is only what you SEE:
roofs, tower cone, portico columns, balustrades, cornices, dormers, chimney, steps, fountain. One object per group name so Studio can
colour each (no textures). Coordinates are house-local studs: lx across (tower on the left, lx < 0), ly up (0 = ground-floor top),
lz depth away from the front (lz = 0 is the front wall). Blender: x = lx, y = -lz, z = ly  (so the front faces +Y in Blender).
Groups: Roof, RoofTrim, Cornice, Column, Balustrade, Gold, Stone, Wall, Glass, Water, Wood.
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_GLB = os.path.join(HERE, "..", "..", "assets", "models", "ShinShinMansionKit.glb")
OUT_PNG = os.path.join(HERE, "..", "..", "assets", "previews", "ShinShinMansionKit.png")

COLORS = {"Roof": "B8453F", "RoofTrim": "8E6FBF", "Cornice": "B79BDD", "Column": "FFF3DD", "Balustrade": "FFF3DD",
          "Gold": "F2C14E", "Stone": "D9D2C5", "Wall": "F0B3CB", "Glass": "9FD3EE", "Water": "8FD6F2", "Wood": "7A4E34"}

PITCH = math.radians(28)
groups: dict = {k: bmesh.new() for k in COLORS}


def P(lx, ly, lz):
    return Vector((lx, -lz, ly))


def add_box(g, c, s, rot=None):
    """Box centred at local c=(lx,ly,lz), size s=(sx,sy,sz); rot = Matrix applied about the centre (in Blender space)."""
    bm = groups[g]
    m = bmesh.ops.create_cube(bm, size=1.0)
    verts = m["verts"]
    sc = Vector((s[0], s[2], s[1]))  # local (x, y_up, z_depth) -> blender (x, y, z)
    centre = P(*c)
    for v in verts:
        p = Vector((v.co.x * sc.x, v.co.y * sc.y, v.co.z * sc.z))
        if rot is not None:
            p = rot @ p
        v.co = p + centre


def add_lathe(g, centre, profile, segs=20):
    """Revolve [(radius, ly_offset), ...] around the vertical axis through centre=(lx, ly, lz). Closed at both ends."""
    bm = groups[g]
    rings = []
    for r, h in profile:
        ring = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            ring.append(bm.verts.new(P(centre[0] + math.cos(a) * r, centre[1] + h, centre[2] + math.sin(a) * r)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
    for ring in (rings[0], rings[-1]):
        if len({v.co.x for v in ring}) > 1 or len({v.co.y for v in ring}) > 1:
            bm.faces.new(ring if ring is rings[-1] else list(reversed(ring)))


def add_poly(g, pts, faces):
    bm = groups[g]
    vs = [bm.verts.new(P(*p)) for p in pts]
    for f in faces:
        bm.faces.new([vs[i] for i in f])


def hip_roof(x0, x1, z0, z1, y, along="x", rise=None, trim=True, courses=True):
    """Hip roof over the rectangle [x0,x1]x[z0,z1] sitting at height y. Ridge runs along x (or z). Returns ridge height."""
    w, d = (x1 - x0), (z1 - z0)
    span = d if along == "x" else w
    h = rise if rise is not None else span / 2 * math.tan(PITCH)
    inset = span / 2
    if along == "x":
        a, b = (x0 + inset, (z0 + z1) / 2), (x1 - inset, (z0 + z1) / 2)
    else:
        a, b = ((x0 + x1) / 2, z0 + inset), ((x0 + x1) / 2, z1 - inset)
    pts = [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1), (a[0], y + h, a[1]), (b[0], y + h, b[1])]
    if along == "x":
        faces = [(0, 1, 5, 4), (3, 2, 5, 4), (0, 3, 4), (1, 2, 5), (3, 2, 1, 0)]
    else:
        faces = [(0, 3, 5, 4), (1, 2, 5, 4), (0, 1, 4), (3, 2, 5), (3, 2, 1, 0)]
    add_poly("Roof", pts, faces)
    if trim:  # fascia board around the eaves
        t = 0.45
        add_box("RoofTrim", ((x0 + x1) / 2, y - t / 2 + 0.05, z0), (w + 0.2, t, 0.3))
        add_box("RoofTrim", ((x0 + x1) / 2, y - t / 2 + 0.05, z1), (w + 0.2, t, 0.3))
        add_box("RoofTrim", (x0, y - t / 2 + 0.05, (z0 + z1) / 2), (0.3, t, d + 0.2))
        add_box("RoofTrim", (x1, y - t / 2 + 0.05, (z0 + z1) / 2), (0.3, t, d + 0.2))
        # ridge cap
        if along == "x":
            add_box("RoofTrim", ((a[0] + b[0]) / 2, y + h + 0.1, a[1]), (abs(b[0] - a[0]) + 0.6, 0.4, 0.7))
        else:
            add_box("RoofTrim", (a[0], y + h + 0.1, (a[1] + b[1]) / 2), (0.7, 0.4, abs(b[1] - a[1]) + 0.6))
    if courses:  # tile courses: thin ribs across the two long slopes
        slope = math.hypot(inset, h)
        n = max(3, int(slope / 1.6))
        for sign in (-1, 1):
            for k in range(1, n):
                t = k / n
                run = inset * (1 - t)
                if along == "x":
                    cz = (z0 + z1) / 2 + sign * run
                    cy = y + h * t + 0.14
                    ang = -sign * (PITCH if rise is None else math.atan2(h, inset))
                    length = (x1 - x0) - 2 * inset * t if (x1 - x0) > d else 0.1
                    if length < 1:
                        continue
                    rot = Matrix.Rotation(ang, 3, "X")
                    add_box("RoofTrim", ((x0 + x1) / 2, cy, cz), (length, 0.16, 0.22), rot)
                else:
                    cx = (x0 + x1) / 2 + sign * run
                    cy = y + h * t + 0.14
                    ang = sign * (PITCH if rise is None else math.atan2(h, inset))
                    length = (z1 - z0) - 2 * inset * t
                    if length < 1:
                        continue
                    rot = Matrix.Rotation(ang, 3, "Y")
                    add_box("RoofTrim", (cx, cy, (z0 + z1) / 2), (0.22, 0.16, length), rot)
    return y + h


def column(lx, lz, h, r=0.7):
    add_lathe("Column", (lx, 0, lz), [(1.25, 0), (1.25, 0.5), (0.95, 0.7), (r, 1.0), (r * 0.92, h * 0.5), (r * 0.85, h - 1.4), (r, h - 0.9), (0.95, h - 0.6)], 18)
    add_box("Column", (lx, h - 0.2, lz), (2.2, 0.6, 2.2))
    add_box("Cornice", (lx, h + 0.2, lz), (2.5, 0.25, 2.5))


def balustrade(x0, x1, z0, z1, y, n):
    """A rail of balusters between (x0,z0) and (x1,z1) standing on y (top rail 1.3 up)."""
    dx, dz = x1 - x0, z1 - z0
    length = math.hypot(dx, dz)
    ang = math.atan2(dz, dx)
    rot = Matrix.Rotation(-ang, 3, "Z")  # blender z is up; local rotation about the vertical axis
    mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
    add_box("Balustrade", (mx, y + 1.25, mz), (length, 0.25, 0.5), rot)
    add_box("Balustrade", (mx, y + 0.1, mz), (length, 0.2, 0.5), rot)
    for i in range(n):
        t = (i + 0.5) / n
        add_lathe("Balustrade", (x0 + dx * t, y, z0 + dz * t), [(0.0, 0.2), (0.16, 0.2), (0.22, 0.45), (0.12, 0.7), (0.2, 1.0), (0.14, 1.2), (0.0, 1.2)], 8)


def build():
    # ---------- main block roof (ridge along x), cornice belts ----------
    add_box("Cornice", (0, 19.5, 15), (42.4, 1.0, 32.4))        # crown moulding under the eaves
    add_box("Cornice", (0, 9.6, 15), (41.0, 0.7, 31.0))          # belt course between the floors
    add_box("Stone", (0, -0.5, 15), (42.0, 1.0, 32.0))          # plinth so the walls sit on stone
    hip_roof(-22, 22, -2, 32, 20.0, along="x", rise=10.5)
    # dormers on the front slope
    for dx in (-12, 12):
        add_box("Wall", (dx, 23.2, 7.0), (5.2, 4.6, 4.6))
        add_box("Glass", (dx, 23.6, 4.65), (2.6, 3.2, 0.2))
        add_box("RoofTrim", (dx, 23.6, 4.55), (3.4, 0.35, 0.3))
        add_box("RoofTrim", (dx, 25.5, 4.55), (3.4, 0.35, 0.3))
        hip_roof(dx - 3.0, dx + 3.0, 4.2, 10.0, 25.4, along="z", rise=2.7, courses=False)
    # chimneys
    for cx in (-14, 14):
        add_box("Stone", (cx, 26.5, 20), (3.0, 12.0, 3.0))
        add_box("Cornice", (cx, 32.7, 20), (3.8, 0.7, 3.8))
        add_box("Stone", (cx, 33.6, 20), (2.6, 1.2, 2.6))

    # ---------- left tower (round, three stacked bands + bell roof) ----------
    tcx, tcz = -20, 8
    add_lathe("Cornice", (tcx, 0, tcz), [(7.9, -0.5), (7.9, 0.4), (7.5, 0.4)], 28)
    add_lathe("Cornice", (tcx, 9.2, tcz), [(7.55, 0.0), (8.0, 0.0), (8.0, 0.7), (7.55, 0.7)], 28)
    add_lathe("Cornice", (tcx, 19.0, tcz), [(7.5, 0), (8.6, 0), (8.6, 0.5), (8.2, 1.0), (7.8, 1.0)], 28)
    add_lathe("Roof", (tcx, 20.0, tcz), [(8.7, 0.9), (8.2, 1.4), (7.0, 4.2), (5.0, 8.4), (3.0, 11.3), (1.4, 13.3), (0.5, 14.6), (0.0, 15.2)], 28)
    add_lathe("Gold", (tcx, 35.0, tcz), [(0.0, 0.0), (0.7, 0.0), (0.9, 0.7), (0.4, 1.3), (0.2, 2.8), (0.0, 3.4)], 12)
    add_lathe("Gold", (tcx, 35.3, tcz), [(0.0, 0.8), (0.75, 0.8), (0.0, 1.55)], 12)

    # ---------- right wing roof (ridge along z, single storey) + chimney ----------
    add_box("Cornice", (26, 9.5, 15), (11.0, 0.9, 23.0))
    hip_roof(20.0, 32.0, 3.0, 27.0, 10.0, along="z", rise=4.6)

    # ---------- portico: 4 columns, entablature, pediment, balcony, steps ----------
    for x in (-9, -3, 3, 9):
        column(x, -8.0, 19.0)
    add_box("Cornice", (0, 19.9, -8.0), (22.6, 1.4, 3.0))       # architrave
    add_box("Cornice", (0, 20.9, -8.0), (23.4, 0.5, 3.4))
    prism = [(0, 1, 2), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)]
    add_poly("Wall", [(-11, 21.1, -9.4), (11, 21.1, -9.4), (0, 26.4, -9.4), (-11, 21.1, -6.6), (11, 21.1, -6.6), (0, 26.4, -6.6)], prism)
    add_poly("RoofTrim", [(-11.8, 21.0, -9.9), (11.8, 21.0, -9.9), (0, 27.0, -9.9), (-11.8, 21.0, -3.5), (11.8, 21.0, -3.5), (0, 27.0, -3.5)], prism)
    add_lathe("Gold", (0, 23.0, -10.0), [(0, 0), (0.9, 0), (1.15, 0.5), (0.6, 1.0), (0, 1.1)], 14)
    balustrade(-10.5, 10.5, -9.8, -9.8, 10.0, 15)               # balcony front rail
    balustrade(-10.5, -10.5, -9.8, -0.5, 10.0, 7)
    balustrade(10.5, 10.5, -9.8, -0.5, 10.0, 7)
    for i in range(3):                                           # front steps (ground floor top is ly = 0, lawn is ly = -1.2)
        add_box("Stone", (0, -0.35 - i * 0.4, -11.2 - i * 1.0), (10.0 + i * 1.6, 0.7, 1.1))
    for sx in (-1, 1):                                           # newel posts with gold lamps
        add_box("Stone", (sx * 5.6, 0.8, -11.2), (1.1, 1.6, 1.1))
        add_lathe("Gold", (sx * 5.6, 1.6, -11.2), [(0, 0), (0.5, 0), (0.6, 0.5), (0.3, 0.9), (0, 1.0)], 10)

    # ---------- garden: fountain on the front lawn, gate pillars ----------
    add_lathe("Stone", (0, -1.2, -19.0), [(4.8, 0), (4.8, 1.1), (4.2, 1.1), (4.2, 1.4)], 24)
    add_lathe("Water", (0, -1.2, -19.0), [(4.15, 1.0), (4.15, 1.12)], 24)
    add_lathe("Stone", (0, -1.2, -19.0), [(0.0, 1.0), (0.9, 1.0), (0.55, 2.0), (0.5, 3.3), (1.8, 3.6), (1.5, 4.2), (0.0, 4.2)], 20)
    add_lathe("Water", (0, 3.0, -19.0), [(0.0, 1.6), (0.7, 1.6), (0.9, 1.9), (0.0, 2.3)], 14)


def finish():
    scn = bpy.context.scene
    objs = []
    for name, bm in groups.items():
        if len(bm.verts) == 0:
            continue
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(name, mesh)
        scn.collection.objects.link(obj)
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        c = [int(COLORS[name][i:i + 2], 16) / 255 for i in (0, 2, 4)]
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*c, 1)
        mesh.materials.append(m)
        objs.append(obj)
        mesh.polygons.foreach_set("use_smooth", [name in ("Column", "Gold", "Water") ] * len(mesh.polygons))
    tris = 0
    for o in objs:
        t = sum(len(p.vertices) - 2 for p in o.data.polygons)
        tris += t
        print(f"[kit] {o.name}: {t} tris")
    print(f"[kit] total {tris} tris")
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", export_apply=True, export_yup=True)
    # preview
    bpy.context.scene.render.engine = "BLENDER_EEVEE"
    bpy.context.scene.render.resolution_x, bpy.context.scene.render.resolution_y = 1400, 900
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(55), 0, math.radians(35))
    scn.collection.objects.link(sun)
    w = bpy.data.worlds.new("W")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.88, 0.97, 1)
    scn.world = w
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scn.collection.objects.link(cam)
    cam.data.lens = 38
    cam.location = (30, 85, 40)
    cam.rotation_euler = (Vector((0, -10, 15)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scn.camera = cam
    scn.render.filepath = os.path.abspath(OUT_PNG)
    os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)
    bpy.ops.render.render(write_still=True)


bpy.ops.wm.read_factory_settings(use_empty=True)
build()
finish()
