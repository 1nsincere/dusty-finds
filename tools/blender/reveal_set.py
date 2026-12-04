"""Reveal cutscene set (2026-12-04, Ace: "realistic, not boxy roblox"): the appraiser's back room + the sealed display case.
Blender 5.x, headless.

Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/reveal_set.py
Writes assets/models/RevealSet.glb and assets/previews/RevealSet_*.png (git-ignored).
Env:  DF_NO_RENDER=1  skip the preview renders (export only)

Scale: 1 unit = 1 stud. Front (the camera side) faces -Y. The room floor is z = 0, centred on x = 0.
Every surface is a textured material (tools/blender/textures.py): Studio's Import 3D turns them into SurfaceAppearances.
Objects:
  Reveal_<Name>       the room, bench, lamps and props (static; Client/RevealCutscene clones them as one model)
  RevealCase_<Part>   ONE display case, standing on the bench centre. Studio: moved into Assets.RevealCase (the template the
                      cutscene clones per find). Parts the cutscene animates: Lid + LidBrass + LidVelvet (hinge at the back
                      top edge), LatchL / LatchR (flip up), Seam + Keyhole (the light leaking out; Studio makes them Neon).
  Reveal_Bulb / Reveal_LampBulb   Studio makes them Neon; the cutscene puts the lights in them.
"""

import math
import os
import sys

import bmesh
import bpy

sys.path.insert(0, os.path.dirname(__file__))
import common as c  # noqa: E402
import textures as tx  # noqa: E402

c.reset_scene()
OBJS = []

# ---- colours (sRGB hex, baked into the textures) ----
WALNUT = "5C3B24"
WALNUT_DARK = "3E2718"
OAK_TOP = "8C6240"
PANEL = "3B2618"
PLASTER = "6E6555"
FLOOR = "8E7A66"
BRASS = "C29A4E"
VELVET = "6A1626"
FELT = "2F4A3B"
IRON = "3A3A3C"


def uv_box(obj, size=8.0):
    """Box-project UVs (1 UV unit = size studs), so the textures keep a real-world scale on every face."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        ax = max(range(3), key=lambda i: abs(f.normal[i]))
        for loop in f.loops:
            co = obj.matrix_world @ loop.vert.co
            uv = (co.y, co.z) if ax == 0 else ((co.x, co.z) if ax == 1 else (co.x, co.y))
            loop[layer].uv = (uv[0] / size, uv[1] / size)
    bm.to_mesh(obj.data)
    bm.free()


def shape(obj, bevel=0.0, segments=2, subsurf=0, smooth_angle=35):
    """Bevel the edges (catches the light: the single biggest 'not boxy' tell), apply, shade smooth by angle."""
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    if bevel > 0:
        m = obj.modifiers.new("Bevel", "BEVEL")
        m.width = bevel
        m.segments = segments
        m.limit_method = "ANGLE"
    if subsurf:
        m = obj.modifiers.new("Sub", "SUBSURF")
        m.levels = subsurf
        m.render_levels = subsurf
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth_angle))
    obj.select_set(False)
    return obj


def box(size, loc, bevel=0.02, segments=2):
    return shape(c.box("b", size, loc), bevel, segments)


def cyl(r, h, loc, verts=24, rot=(0, 0, 0), bevel=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    return shape(o, bevel)


def lathe(profile, loc, steps=32):
    o = c.lathe("l", profile, steps)
    o.location = loc
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return shape(o, 0.0, smooth_angle=60)


def finish(parts, name, kind, hexstr, uv=4.0, rough=None, metal=0.0):
    """Join parts into one object named name, box-UV it, give it one textured material."""
    parts = [p for p in parts if p]
    obj = c.join(parts, name) if len(parts) > 1 else parts[0]
    obj.name = name
    obj.data.name = name + "_mesh"
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")
    obj.select_set(False)
    uv_box(obj, uv)
    tx.apply_tinted(obj, kind, hexstr, name=name + "_mat", roughness=rough, metallic=metal)
    OBJS.append(obj)
    return obj


def plain(parts, name, hexstr, rough=0.5, metal=0.0, emit=None):
    """Untextured (bulbs, glass, enamel): plain colour; Studio sets Neon / Glass on the named ones."""
    parts = [p for p in parts if p]
    obj = c.join(parts, name) if len(parts) > 1 else parts[0]
    obj.name = name
    obj.data.name = name + "_mesh"
    mat = bpy.data.materials.new(name + "_mat")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = c.hex_to_rgba(hexstr)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit:
        bsdf.inputs["Emission Color"].default_value = c.hex_to_rgba(emit[0])
        bsdf.inputs["Emission Strength"].default_value = emit[1]
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    OBJS.append(obj)
    return obj


# ======================= ROOM =======================
W, D, H = 30.0, 20.0, 12.0      # inner size: x -15..15, y -10..10 (open towards -Y for the camera), ceiling at 12
BACK = 10.0

finish([box((W + 1, D + 1, 0.3), (0, 0.5, -0.15), 0.0)], "Reveal_Floor", "wood", FLOOR, uv=8.0, rough=0.75)

# plaster above the panelling: back wall, side walls, ceiling
walls = [box((W + 1, 0.4, H), (0, BACK + 0.2, H / 2), 0.0),
         box((0.4, D + 1, H), (-W / 2 - 0.2, 0.5, H / 2), 0.0),
         box((0.4, D + 1, H), (W / 2 + 0.2, 0.5, H / 2), 0.0)]
finish(walls, "Reveal_Walls", "plaster", PLASTER, uv=8.0, rough=0.9)
finish([box((W + 1, D + 1, 0.4), (0, 0.5, H + 0.2), 0.0)], "Reveal_Ceiling", "plaster", "4A443A", uv=8.0, rough=0.95)

# wainscot: dark panelling to 4.2 studs, raised panels, a cap rail and a skirting board
pan = []
WAIN = 4.2
pan.append(box((W, 0.18, WAIN), (0, BACK - 0.09, WAIN / 2), 0.0))
for side in (-1, 1):
    pan.append(box((0.18, D, WAIN), (side * (W / 2 - 0.09), 0.0, WAIN / 2), 0.0))
x = -W / 2 + 0.6
while x + 2.4 < W / 2:  # raised panels along the back wall
    pan.append(box((2.2, 0.08, WAIN - 1.5), (x + 1.1, BACK - 0.22, WAIN / 2 + 0.1), 0.05, 3))
    x += 2.6
for side in (-1, 1):
    y = -D / 2 + 0.6
    while y + 2.4 < BACK:
        pan.append(box((0.08, 2.2, WAIN - 1.5), (side * (W / 2 - 0.22), y + 1.1, WAIN / 2 + 0.1), 0.05, 3))
        y += 2.6
pan.append(box((W, 0.34, 0.22), (0, BACK - 0.2, WAIN + 0.05), 0.06, 3))  # cap rail
pan.append(box((W, 0.3, 0.5), (0, BACK - 0.2, 0.25), 0.04))             # skirting
for side in (-1, 1):
    pan.append(box((0.34, D, 0.22), (side * (W / 2 - 0.2), 0.0, WAIN + 0.05), 0.06, 3))
    pan.append(box((0.3, D, 0.5), (side * (W / 2 - 0.2), 0.0, 0.25), 0.04))
finish(pan, "Reveal_Panelling", "woodgrain", PANEL, uv=3.0, rough=0.55)

# ceiling beams + crown moulding
beams = [box((W, 0.9, 0.8), (0, y, H - 0.4), 0.06, 3) for y in (-6.0, 0.0, 6.0)]
beams.append(box((W, 0.4, 0.35), (0, BACK - 0.2, H - 0.18), 0.05))
finish(beams, "Reveal_Beams", "woodgrain", WALNUT_DARK, uv=4.0, rough=0.7)

# a night window on the left wall: cool fill light comes from here
WIN_Y, WIN_Z = -1.5, 6.6
frame = [box((0.5, 5.2, 0.35), (-W / 2 + 0.05, WIN_Y, WIN_Z - 3.0), 0.05),
         box((0.5, 5.2, 0.35), (-W / 2 + 0.05, WIN_Y, WIN_Z + 3.0), 0.05),
         box((0.5, 0.35, 6.3), (-W / 2 + 0.05, WIN_Y - 2.6, WIN_Z), 0.05),
         box((0.5, 0.35, 6.3), (-W / 2 + 0.05, WIN_Y + 2.6, WIN_Z), 0.05),
         box((0.3, 0.14, 6.0), (-W / 2 + 0.05, WIN_Y, WIN_Z), 0.02),
         box((0.3, 5.0, 0.14), (-W / 2 + 0.05, WIN_Y, WIN_Z), 0.02),
         box((0.9, 5.6, 0.18), (-W / 2 + 0.3, WIN_Y, WIN_Z - 3.2), 0.05)]  # sill
finish(frame, "Reveal_WindowFrame", "woodgrain", "4C3322", uv=3.0, rough=0.6)
plain([box((0.06, 5.0, 6.0), (-W / 2 + 0.02, WIN_Y, WIN_Z), 0.0)], "Reveal_Glass", "1C2A3A", rough=0.05)

# ======================= WORKBENCH =======================
TOP_Z = 3.2                     # bench top surface
BW, BD = 18.0, 4.6
BY = BACK - 0.35 - BD / 2       # bench centre (its back almost against the wall)
top = box((BW, BD, 0.4), (0, BY, TOP_Z - 0.2), 0.06, 3)
finish([top], "Reveal_BenchTop", "walnut", OAK_TOP, uv=7.0, rough=0.5)
frame = []
for sx in (-1, 1):
    for sy in (-1, 1):
        frame.append(box((0.55, 0.55, TOP_Z - 0.4), (sx * (BW / 2 - 0.5), BY + sy * (BD / 2 - 0.45), (TOP_Z - 0.4) / 2), 0.04))
frame.append(box((BW - 0.6, BD - 0.5, 0.7), (0, BY, TOP_Z - 0.75), 0.03))           # apron
frame.append(box((BW - 0.8, BD - 0.7, 0.18), (0, BY, 0.75), 0.03))                  # lower shelf
for i in range(4):                                                                    # drawer fronts
    dx = -BW / 2 + 0.9 + i * ((BW - 1.8) / 4) + (BW - 1.8) / 8
    frame.append(box(((BW - 1.8) / 4 - 0.18, 0.1, 0.56), (dx, BY - BD / 2 + 0.22, TOP_Z - 0.75), 0.03, 3))
finish(frame, "Reveal_BenchFrame", "walnut", WALNUT, uv=5.0, rough=0.55)
pulls = []
for i in range(4):
    dx = -BW / 2 + 0.9 + i * ((BW - 1.8) / 4) + (BW - 1.8) / 8
    pulls.append(cyl(0.05, 0.6, (dx, BY - BD / 2 + 0.12, TOP_Z - 0.72), 10, (0, math.pi / 2, 0)))
    for s in (-1, 1):
        pulls.append(cyl(0.04, 0.12, (dx + s * 0.25, BY - BD / 2 + 0.17, TOP_Z - 0.72), 8, (math.pi / 2, 0, 0)))
finish(pulls, "Reveal_BenchBrass", "brass", BRASS, uv=1.0, rough=0.3, metal=1.0)
finish([box((10.5, 3.3, 0.04), (0, BY - 0.25, TOP_Z + 0.02), 0.015)], "Reveal_Blotter", "velvet", FELT, uv=2.0, rough=0.95)

# ======================= BACK WALL: pegboard, tools, a shelf =======================
PEG_Z0, PEG_Z1 = TOP_Z + 0.9, TOP_Z + 5.6
finish([box((15.0, 0.12, PEG_Z1 - PEG_Z0), (0, BACK - 0.3, (PEG_Z0 + PEG_Z1) / 2), 0.02)], "Reveal_Pegboard", "woodgrain", "7A5A3C", uv=4.0, rough=0.8)
handles, steel = [], []
for i, tx_ in enumerate((-6.2, -5.2, -4.3, -3.5, 3.6, 4.4, 5.3, 6.2)):
    length = 1.6 + (i % 3) * 0.35
    zc = PEG_Z1 - 0.6 - length / 2
    handles.append(cyl(0.09, length * 0.55, (tx_, BACK - 0.5, zc - length * 0.2), 12, bevel=0.02))
    if i % 2 == 0:   # chisel: flat blade
        steel.append(box((0.16, 0.05, length * 0.45), (tx_, BACK - 0.5, zc + length * 0.32), 0.01))
    else:            # screwdriver: thin shaft
        steel.append(cyl(0.035, length * 0.45, (tx_, BACK - 0.5, zc + length * 0.32), 8))
# a hammer and a saw in the middle of the board
handles.append(box((0.16, 0.12, 1.9), (-1.6, BACK - 0.5, PEG_Z0 + 2.4), 0.04))
steel.append(box((0.9, 0.22, 0.26), (-1.6, BACK - 0.5, PEG_Z0 + 3.4), 0.04))
handles.append(box((0.6, 0.14, 0.8), (1.0, BACK - 0.48, PEG_Z0 + 3.6), 0.12, 3))
steel.append(box((0.5, 0.02, 2.4), (1.0, BACK - 0.48, PEG_Z0 + 2.1), 0.0))
finish(handles, "Reveal_ToolHandles", "woodgrain", "8A5A34", uv=1.0, rough=0.5)
finish(steel, "Reveal_ToolSteel", "brass", "8E9196", uv=1.0, rough=0.35, metal=1.0)

SHELF_Z = PEG_Z1 + 0.9
shelf = [box((16.0, 1.4, 0.18), (0, BACK - 0.75, SHELF_Z), 0.03)]
for sx in (-7.4, 0.0, 7.4):
    shelf.append(box((0.14, 1.1, 0.6), (sx, BACK - 0.65, SHELF_Z - 0.38), 0.03))
finish(shelf, "Reveal_Shelf", "woodgrain", WALNUT_DARK, uv=3.0, rough=0.6)

# books (leaning a little), jars, a mantel clock on the shelf
books = []
bx = -7.2
for i in range(11):
    t = 0.22 + (i * 37 % 5) * 0.05
    h = 1.0 + (i * 53 % 4) * 0.14
    b = box((t, 0.85, h), (bx + t / 2, BACK - 0.75, SHELF_Z + 0.09 + h / 2), 0.03)
    if i == 10:
        b.rotation_euler = (0, math.radians(-14), 0)
    books.append(b)
    bx += t + 0.02
finish(books[0::3], "Reveal_BooksA", "velvet", "5A1E1E", uv=1.0, rough=0.7)
finish(books[1::3], "Reveal_BooksB", "velvet", "23384A", uv=1.0, rough=0.7)
finish(books[2::3], "Reveal_BooksC", "velvet", "3E4A2A", uv=1.0, rough=0.7)
jars = []
for i, jx in enumerate((1.6, 2.5, 3.3, 5.6)):
    r = 0.32 + (i % 2) * 0.08
    h = 0.8 + (i % 3) * 0.2
    jars.append(lathe([(0, 0), (r, 0), (r, h * 0.85), (r * 0.7, h * 0.92), (r * 0.7, h)], (jx, BACK - 0.75, SHELF_Z + 0.09)))
plain(jars, "Reveal_Jars", "6E8A7A", rough=0.1)
clock = [box((1.3, 0.6, 1.5), (-1.8, BACK - 0.75, SHELF_Z + 0.84), 0.12, 3)]
finish(clock, "Reveal_ClockCase", "woodgrain", WALNUT, uv=1.5, rough=0.45)
plain([cyl(0.48, 0.05, (-1.8, BACK - 1.06, SHELF_Z + 0.95), 32, (math.pi / 2, 0, 0))], "Reveal_ClockFace", "EDE3CC", rough=0.6)

# ======================= SIDE FURNITURE (soft in the background) =======================
# left: a tall glass-front cabinet; right: a stack of shipping crates and an old chair
cab = [box((3.6, 1.8, 8.6), (-12.6, 6.5, 4.3), 0.05, 3)]
finish(cab, "Reveal_Cabinet", "woodgrain", WALNUT_DARK, uv=3.0, rough=0.5)
plain([box((3.0, 0.05, 6.0), (-12.6, 5.58, 5.0), 0.0)], "Reveal_CabinetGlass", "2A3236", rough=0.05)
crates = [box((2.6, 2.4, 2.2), (12.4, 6.8, 1.1), 0.04), box((2.2, 2.0, 1.8), (12.2, 6.9, 3.1), 0.04),
          box((2.4, 2.2, 2.0), (11.8, 3.6, 1.0), 0.04)]
for (cx, cy, cz, sx, sy) in ((12.4, 6.8, 1.1, 2.6, 2.4), (11.8, 3.6, 1.0, 2.4, 2.2)):
    for dz in (-0.6, 0.6):  # slats
        crates.append(box((sx + 0.05, sy + 0.05, 0.18), (cx, cy, cz + dz), 0.02))
finish(crates, "Reveal_Crates", "woodgrain", "9C7A52", uv=2.0, rough=0.8)

# ======================= LAMPS =======================
# the pendant over the bench: the key light (Studio: SpotLight inside Reveal_Bulb pointing down)
LAMP_X, LAMP_Y, LAMP_Z = 0.0, BY - 0.4, TOP_Z + 6.2
shade = lathe([(0.25, 1.15), (0.35, 1.1), (0.55, 0.85), (1.2, 0.25), (1.75, 0.0), (1.7, -0.05), (1.15, 0.2), (0.5, 0.8), (0.3, 1.05)],
              (LAMP_X, LAMP_Y, LAMP_Z), 40)
plain([shade], "Reveal_LampShade", "2F4F43", rough=0.35, metal=0.2)
plain([cyl(0.04, H - LAMP_Z - 1.1, (LAMP_X, LAMP_Y, (H + LAMP_Z + 1.1) / 2), 8)], "Reveal_LampCord", "1A1A1A", rough=0.6)
finish([cyl(0.22, 0.3, (LAMP_X, LAMP_Y, LAMP_Z + 0.95), 16, bevel=0.03)], "Reveal_LampCap", "brass", BRASS, uv=1.0, rough=0.3, metal=1.0)
plain([c.sphere("bulb", 0.3, (LAMP_X, LAMP_Y, LAMP_Z + 0.42), segments=16, rings=10)], "Reveal_Bulb", "FFE2B0", rough=0.3,
      emit=("FFD9A0", 30.0))

# a banker's lamp at the left end of the bench (second, smaller warm light)
BLX, BLY = -7.6, BY - 0.6
base = [lathe([(0, 0), (0.55, 0), (0.55, 0.12), (0.35, 0.2), (0.08, 0.25), (0, 0.25)], (BLX, BLY, TOP_Z)),
        cyl(0.05, 1.3, (BLX, BLY, TOP_Z + 0.85), 10)]
finish(base, "Reveal_DeskLampBrass", "brass", BRASS, uv=1.0, rough=0.3, metal=1.0)
bshade = lathe([(0.0, 0.0), (0.42, 0.0), (0.38, 0.22), (0.18, 0.4), (0.0, 0.42)], (0, 0, 0), 24)
bshade.scale = (1.0, 0.75, 1.0)
bshade.rotation_euler = (0, math.radians(90), 0)
bshade.location = (BLX + 0.1, BLY, TOP_Z + 1.5)
bpy.ops.object.select_all(action="DESELECT")
bshade.select_set(True)
bpy.context.view_layer.objects.active = bshade
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
plain([bshade], "Reveal_DeskLampShade", "1F5A3A", rough=0.15)
plain([c.sphere("lb", 0.11, (BLX + 0.1, BLY, TOP_Z + 1.38), segments=12, rings=8)], "Reveal_LampBulb", "FFE6BC", rough=0.3, emit=("FFD9A0", 20.0))

# ======================= BENCH PROPS (at the ends: the middle is for the cases) =======================
props_brass, props_wood = [], []
# magnifier on a stand, right end
MX, MY = 7.3, BY - 0.8
props_brass += [lathe([(0, 0), (0.45, 0), (0.45, 0.08), (0.12, 0.14), (0, 0.14)], (MX, MY, TOP_Z)),
                cyl(0.04, 1.1, (MX, MY, TOP_Z + 0.65), 8),
                c.torus("ring", 0.42, 0.045, (MX - 0.15, MY - 0.05, TOP_Z + 1.35), (math.radians(80), 0, math.radians(20)), 32, 8)]
plain([cyl(0.4, 0.03, (MX - 0.15, MY - 0.05, TOP_Z + 1.35), 32, (math.radians(80), 0, math.radians(20)))], "Reveal_Lens", "C8D4D8", rough=0.02)
# a stack of ledgers, right back corner
ledgers = [box((1.5, 1.1, 0.22), (7.9, BY + 1.2, TOP_Z + 0.11 + i * 0.23), 0.03) for i in range(3)]
ledgers[1].rotation_euler = (0, 0, math.radians(8))
finish(ledgers, "Reveal_Ledgers", "velvet", "4A2A1E", uv=1.0, rough=0.6)
# a jar of brushes, left back corner
plain([lathe([(0, 0), (0.32, 0), (0.33, 0.7), (0.3, 0.72)], (-7.9, BY + 1.3, TOP_Z))], "Reveal_BrushJar", "55707A", rough=0.08)
for i in range(5):
    a = i * 1.26
    props_wood.append(cyl(0.035, 1.1, (-7.9 + math.cos(a) * 0.12, BY + 1.3 + math.sin(a) * 0.12, TOP_Z + 0.75), 8,
                          (math.cos(a) * 0.15, math.sin(a) * 0.15, 0)))
# small oil can and a rag-wrapped bottle behind the cases
props_brass.append(lathe([(0, 0), (0.28, 0), (0.28, 0.35), (0.1, 0.55), (0.04, 0.9), (0, 0.9)], (3.9, BY + 1.5, TOP_Z)))
finish(props_brass, "Reveal_PropBrass", "brass", BRASS, uv=1.0, rough=0.3, metal=1.0)
finish(props_wood, "Reveal_PropWood", "woodgrain", "B08A5C", uv=1.0, rough=0.6)

# ======================= THE DISPLAY CASE (template) =======================
CW, CD = 2.8, 2.0          # body footprint
BH, LH = 1.15, 0.62        # body height, lid height
T = 0.14                   # wall thickness
CX, CY, CZ = 0.0, BY - 0.25, TOP_Z
GAP = 0.03                 # the seam between body and lid (the light leaks out here)

body = [box((CW + 0.22, CD + 0.22, 0.16), (CX, CY, CZ + 0.08), 0.05, 3),                         # plinth
        box((CW, CD, T), (CX, CY, CZ + 0.16 + T / 2), 0.0),                                      # floor
        box((CW, T, BH - 0.16), (CX, CY - CD / 2 + T / 2, CZ + 0.16 + (BH - 0.16) / 2), 0.03),
        box((CW, T, BH - 0.16), (CX, CY + CD / 2 - T / 2, CZ + 0.16 + (BH - 0.16) / 2), 0.03),
        box((T, CD, BH - 0.16), (CX - CW / 2 + T / 2, CY, CZ + 0.16 + (BH - 0.16) / 2), 0.03),
        box((T, CD, BH - 0.16), (CX + CW / 2 - T / 2, CY, CZ + 0.16 + (BH - 0.16) / 2), 0.03),
        box((CW + 0.08, CD + 0.08, 0.1), (CX, CY, CZ + BH - 0.05), 0.03, 3)]                     # top rim moulding
for sx in (-1, 1):   # raised side panels so the faces are not flat
    body.append(box((0.04, CD - 0.5, BH - 0.55), (CX + sx * (CW / 2 + 0.01), CY, CZ + 0.62), 0.03, 3))
body.append(box((CW - 0.6, 0.04, BH - 0.55), (CX, CY - CD / 2 - 0.01, CZ + 0.62), 0.03, 3))
finish(body, "RevealCase_Body", "walnut", WALNUT, uv=3.0, rough=0.38)

LZ = CZ + BH + GAP         # lid bottom
lid = [box((CW + 0.08, CD + 0.08, 0.22), (CX, CY, LZ + 0.11), 0.03, 3),
       box((CW - 0.1, CD - 0.1, 0.24), (CX, CY, LZ + 0.32), 0.1, 4),                              # bevelled raised top
       box((CW - 0.6, CD - 0.6, 0.12), (CX, CY, LZ + 0.48), 0.05, 3)]
finish(lid, "RevealCase_Lid", "walnut", WALNUT, uv=3.0, rough=0.32)

# velvet lining + cushion (seen when the lid opens) and the lid's velvet underside
lining = [box((CW - 2 * T - 0.02, CD - 2 * T - 0.02, 0.02), (CX, CY, CZ + 0.16 + T + 0.01), 0.0)]
for sy in (-1, 1):
    lining.append(box((CW - 2 * T - 0.02, 0.02, BH - 0.3), (CX, CY + sy * (CD / 2 - T - 0.01), CZ + 0.3 + (BH - 0.3) / 2), 0.0))
for sx in (-1, 1):
    lining.append(box((0.02, CD - 2 * T - 0.02, BH - 0.3), (CX + sx * (CW / 2 - T - 0.01), CY, CZ + 0.3 + (BH - 0.3) / 2), 0.0))
cushion = c.box("cushion", (CW - 2 * T - 0.1, CD - 2 * T - 0.1, 0.36), (CX, CY, CZ + 0.16 + T + 0.2))
shape(cushion, 0.12, 4, subsurf=1)
lining.append(cushion)
finish(lining, "RevealCase_Velvet", "velvet", VELVET, uv=1.0, rough=0.95)
finish([box((CW - 0.2, CD - 0.2, 0.02), (CX, CY, LZ - 0.005), 0.0)], "RevealCase_LidVelvet", "velvet", VELVET, uv=1.0, rough=0.95)

# brass: corner caps, keyhole plate, back hinges (on the body) / lid corners (on the lid) / two latches
bb = []
for sx in (-1, 1):
    for sy in (-1, 1):
        bb.append(box((0.17, 0.17, 0.28), (CX + sx * (CW / 2 + 0.06), CY + sy * (CD / 2 + 0.06), CZ + 0.26), 0.05, 3))
        bb.append(box((0.16, 0.16, 0.2), (CX + sx * (CW / 2 + 0.03), CY + sy * (CD / 2 + 0.03), CZ + BH - 0.11), 0.05, 3))
plate = cyl(0.2, 0.04, (CX, CY - CD / 2 - 0.03, CZ + BH - 0.32), 24, (math.pi / 2, 0, 0), 0.01)
plate.scale = (1.0, 1.0, 1.35)
bb.append(plate)
for sx in (-0.8, 0.8):
    bb.append(cyl(0.06, 0.5, (CX + sx, CY + CD / 2 + 0.06, CZ + BH + GAP / 2), 12, (0, math.pi / 2, 0)))
finish(bb, "RevealCase_Brass", "brass", BRASS, uv=0.8, rough=0.28, metal=1.0)
lb = []
for sx in (-1, 1):
    for sy in (-1, 1):
        lb.append(box((0.17, 0.17, 0.18), (CX + sx * (CW / 2 + 0.05), CY + sy * (CD / 2 + 0.05), LZ + 0.1), 0.05, 3))
finish(lb, "RevealCase_LidBrass", "brass", BRASS, uv=0.8, rough=0.28, metal=1.0)
for name, sx in (("RevealCase_LatchL", -0.95), ("RevealCase_LatchR", 0.95)):
    hasp = [box((0.3, 0.05, 0.5), (CX + sx, CY - CD / 2 - 0.07, CZ + BH + 0.02), 0.02),
            cyl(0.05, 0.3, (CX + sx, CY - CD / 2 - 0.08, CZ + BH + 0.26), 10, (0, math.pi / 2, 0)),
            box((0.14, 0.09, 0.12), (CX + sx, CY - CD / 2 - 0.1, CZ + BH - 0.18), 0.02)]
    finish(hasp, name, "brass", BRASS, uv=0.8, rough=0.28, metal=1.0)

# the light leaking out: a thin ring in the seam and a slot behind the keyhole (Studio: Neon, coloured by the cutscene)
ring = c.box("ring", (CW - 0.12, CD - 0.12, GAP + 0.01), (CX, CY, CZ + BH + GAP / 2))
inner = c.box("inner", (CW - 0.36, CD - 0.36, GAP + 0.4), (CX, CY, CZ + BH + GAP / 2))
m = ring.modifiers.new("cut", "BOOLEAN")
m.object = inner
m.operation = "DIFFERENCE"
bpy.context.view_layer.objects.active = ring
bpy.ops.object.modifier_apply(modifier="cut")
bpy.data.objects.remove(inner)
plain([ring], "RevealCase_Seam", "FFFFFF", emit=("FF4FB0", 8.0))
KY = CY - CD / 2 - 0.053
key = [cyl(0.045, 0.012, (CX, KY, CZ + BH - 0.3), 16, (math.pi / 2, 0, 0)),
       box((0.05, 0.012, 0.12), (CX, KY, CZ + BH - 0.37), 0.0)]
plain(key, "RevealCase_Keyhole", "FFFFFF", emit=("FF4FB0", 8.0))

tris = c.triangle_count(OBJS)
print(f"objects: {len(OBJS)}, triangles: {tris}")
for o in OBJS:
    o.data.calc_loop_triangles()
    if len(o.data.loop_triangles) > 18000:
        print("WARNING too many triangles for one MeshPart:", o.name, len(o.data.loop_triangles))

out = os.path.join(c.OUT_MODELS, "RevealSet.glb")
c.export_glb(out, OBJS)
print("wrote", out)

# ======================= PREVIEW (Cycles, lit like the cutscene will be) =======================
if not os.environ.get("DF_NO_RENDER"):
    import mathutils

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 40
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.01, 0.012, 0.018, 1)
    scene.world = world

    def light(kind, loc, energy, color, size=0.3, target=None, spot=None):
        ld = bpy.data.lights.new("L", kind)
        ld.energy = energy
        ld.color = color
        ld.shadow_soft_size = size
        if spot:
            ld.spot_size = math.radians(spot)
            ld.spot_blend = 0.6
        lo = bpy.data.objects.new("L", ld)
        bpy.context.collection.objects.link(lo)
        lo.location = loc
        if target:
            lo.rotation_euler = (mathutils.Vector(target) - mathutils.Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        return lo

    light("SPOT", (LAMP_X, LAMP_Y, LAMP_Z - 0.05), 3800, (1.0, 0.8, 0.58), 0.25, (CX, CY, CZ), 75)          # pendant key
    light("POINT", (BLX + 0.1, BLY, TOP_Z + 1.2), 140, (1.0, 0.78, 0.5), 0.1)                                # banker's lamp
    light("AREA", (-W / 2 + 1.0, WIN_Y, WIN_Z), 900, (0.5, 0.62, 0.9), 5.0, (0, 4, 2))  # window fill
    light("AREA", (4.0, -9.0, 7.0), 250, (0.9, 0.8, 0.7), 8.0, (0, BY, TOP_Z))  # soft bounce from the room behind the camera
    light("POINT", (CX, CY, CZ + BH + 0.35), 25, (1.0, 0.3, 0.7), 0.4)                                      # the case's leak

    def shot(path, loc, target, lens):
        cam = bpy.data.objects.get("Cam") or bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
        if cam.name not in bpy.context.collection.objects:
            bpy.context.collection.objects.link(cam)
        cam.data.lens = lens
        cam.data.dof.use_dof = True
        cam.data.dof.focus_distance = (mathutils.Vector(target) - mathutils.Vector(loc)).length
        cam.data.dof.aperture_fstop = 2.8
        cam.location = loc
        cam.rotation_euler = (mathutils.Vector(target) - mathutils.Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        scene.camera = cam
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)

    os.makedirs(c.OUT_PREVIEWS, exist_ok=True)
    shot(os.path.join(c.OUT_PREVIEWS, "RevealSet_wide.png"), (2.5, -6.0, 6.0), (0, BY, TOP_Z + 1.2), 28)
    shot(os.path.join(c.OUT_PREVIEWS, "RevealSet_case.png"), (1.6, CY - 4.2, CZ + 1.9), (CX, CY, CZ + 0.8), 50)
print("done")
