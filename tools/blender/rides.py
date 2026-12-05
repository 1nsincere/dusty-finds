"""Dusty Finds ride passes: skateboard, hoverboard and one roller skate (Blender 5.x, headless). Replaces the block-built rides
that RideController draws (src/Client/Controllers/RideController.luau keeps the block version as a fallback).

Run:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/rides.py
Env:
  DF_RIDES   comma list of rides to build: Skateboard,Hoverboard,Skate (default: all)
  DF_NO_TEX=1  build without textures (fast look at the shapes)
Writes assets/models/Ride_<Name>.glb and assets/previews/rides/Ride_<Name>[_top].png (both git-ignored).

Rules (Ace's dusty-blender skill + docs/Blender_Pipeline.md): 1 Blender unit = 1 stud, Z up, FRONT faces -Y, origin = bottom
centre (wheels / the glow pad touch Z 0). One object per material, named Ride_<Name>_<Part>:
  Skateboard: Deck (woodgrain), Grip (grip tape), Truck (metal), Wheel*, StripeA* / StripeB* (underside paint)
  Hoverboard: Shell, Pad (grip), Trim (metal), GlowRail* / GlowPad* / GlowFin* (Neon)
  Skate:      Boot (suede), Cuff, Lace, Sole, Truck (metal), Wheel*, Toe*
  * = plain: the game colours these from the ride's trail colours at run time (Config/Monetization ride.trail).
The standing surface (where the soles go) is at Z = TOP[name]; the Studio setup script (tools/studio/SetupRides.luau) puts an
invisible "Deck" / "Plate" part there that the game welds the rest to, so the animation can tilt and lift the board.
Orientation marks the setup script checks: the skate's Toe is at the FRONT (-Y), the hoverboard's fins at the BACK (+Y).
Sizes match the old block rides: board 1.15 x 3.6, hoverboard 1.2 x 3.8, skate sole 1.0 x 1.25 (scaled to each avatar's foot).
Triangles: each ride under 3,000 (several riders can be on a phone screen at once).
"""

import math
import os
import sys

import bmesh
import bpy

sys.path.insert(0, os.path.dirname(__file__))
import common as c  # noqa: E402
import textures as tx  # noqa: E402

NO_TEX = os.environ.get("DF_NO_TEX") == "1"
WANT = [s for s in os.environ.get("DF_RIDES", "Skateboard,Hoverboard,Skate").split(",") if s]
PREVIEWS = os.path.join(c.OUT_PREVIEWS, "rides")
TOP = {"Skateboard": 0.52, "Hoverboard": 0.34, "Skate": 0.34}  # standing surface height (soles) above the ground

c.PALETTE.update({
    "maple": "C48C54", "grip": "2B2826", "steel": "B8BEC8", "trail1": "3FA7FF", "trail2": "1FC2A5",
    "shell": "2C2440", "pad": "3A3150", "violet": "9168FF", "cyan": "78F0FF", "boot": "FFF3E6", "cuff": "F7A8C8",
    "lace": "FFFFFF", "sole": "3A3F47", "pink": "FF6B8E", "gold": "FFC83A",
})


# ---------- helpers -------------------------------------------------------------------------------------------------

def uv_box(obj, size: float = 2.0):
    """Box-project UVs in world units, so a texture keeps its scale on every face (one tile per `size` studs)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        ax = max(range(3), key=lambda i: abs(f.normal[i]))
        for lp in f.loops:
            co = lp.vert.co
            uv = (co.y, co.z) if ax == 0 else ((co.x, co.z) if ax == 1 else (co.y, co.x))
            lp[layer].uv = (uv[0] / size, uv[1] / size)
    bm.to_mesh(obj.data)
    bm.free()


def textured(obj, kind: str, hexstr: str, uv: float = 2.0, rough=None):
    """A baked-colour texture (Import 3D makes it a SurfaceAppearance). Also sets the preview colour."""
    if NO_TEX:
        return
    uv_box(obj, uv)
    mat = tx.apply_tinted(obj, kind, hexstr, roughness=rough)
    mat.diffuse_color = c.hex_to_rgba(hexstr)


def board_surface(name: str, length: float, width: float, kick: float, kick_start: float, concave: float,
                  p: float, thick: float, nose_only: bool = False, nx: int = 6, ny: int = 22, inset: float = 0.0):
    """A deck: rounded (superellipse) outline, ends bent up (kicktails), a slight dish across, then thickened downward.
    The outline's half-width at y is width/2 * (1 - |2y/length|^p)^(1/p): p = 4 is a skateboard, smaller is pointier."""
    half_l = length / 2 - inset
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    rows = []
    for j in range(ny + 1):
        t = -1 + 2 * j / ny  # -1 = front (-Y) .. 1 = back
        t = math.copysign(abs(t) ** 0.8, t)  # more rows near the ends, where the outline curves
        y = t * half_l
        hw = max((width / 2 - inset) * max(1 - abs(t) ** p, 0.0004) ** (1 / p), 0.04)  # no zero-width tip (it tore the grip)
        a = abs(y)
        lift = 0.0
        if a > kick_start and (not nose_only or y < 0):
            k = (a - kick_start) / max(half_l - kick_start, 1e-3)
            lift = kick * k * k
        row = []
        for i in range(nx + 1):
            s = -1 + 2 * i / nx
            x = s * hw
            z = lift + concave * s * s
            row.append(bm.verts.new((x, y, z)))
        rows.append(row)
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:  # all faces point up
        if f.normal.z < 0:
            f.normal_flip()
    bm.to_mesh(mesh)
    bm.free()
    if thick > 0:
        mod = obj.modifiers.new("Solid", "SOLIDIFY")
        mod.thickness = thick
        mod.offset = -1
        mod.use_even_offset = True
    return obj


def move(obj, dz=0.0, dx=0.0, dy=0.0):
    for v in obj.data.vertices:
        v.co.x += dx
        v.co.y += dy
        v.co.z += dz
    return obj


def cyl(name: str, radius: float, depth: float, loc, axis: str = "X", verts: int = 16):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth, location=loc, vertices=verts)
    o = bpy.context.active_object
    if axis == "X":
        o.rotation_euler = (0, math.pi / 2, 0)
    elif axis == "Y":
        o.rotation_euler = (math.pi / 2, 0, 0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    o.name = name
    return o


def wheel(name: str, radius: float, width: float, loc):
    """A rounded urethane wheel: a short lathed tyre profile turned to roll along Y."""
    r, w = radius, width / 2
    prof = [(0.0, -w), (r * 0.82, -w), (r * 0.97, -w * 0.7), (r, 0.0), (r * 0.97, w * 0.7), (r * 0.82, w), (0.0, w)]
    o = c.lathe(name, prof, steps=12)
    o.rotation_euler = (0, math.pi / 2, 0)
    o.location = loc
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.select_set(False)
    return o


def fin(name: str, x: float, y: float, z: float, h: float, length: float):
    """A swept tail fin: a thin wedge leaning back."""
    mesh = bpy.data.meshes.new(name)
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    bm = bmesh.new()
    t = 0.035
    pts = [(0, 0), (length, 0), (length * 1.25, h), (length * 0.85, h)]  # (along +Y, up)
    left = [bm.verts.new((x - t, y + a, z + b)) for a, b in pts]
    right = [bm.verts.new((x + t, y + a, z + b)) for a, b in pts]
    bm.faces.new(left[::-1])
    bm.faces.new(right)
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((left[i], left[j], right[j], right[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    return o


def done(obj, name: str, color: str, bevel: float = 0.0, subsurf: int = 0, smooth: bool = True):
    return c.finish(obj, name, color, bevel=bevel, subsurf=subsurf, smooth=smooth)


def look(objs, path: str, dist: float, height: float, look_z: float, top: bool = False):
    """Workbench preview in the material colours (textures show as their tint)."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "TEXTURE"
    scene.display.shading.show_cavity = True
    scene.render.resolution_x, scene.render.resolution_y = 900, 600
    world = bpy.data.worlds.new("W")
    world.color = (0.82, 0.86, 0.9)
    scene.world = world
    import mathutils
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    bpy.context.collection.objects.link(cam)
    cam.location = (0.01, -0.01, dist) if top else (dist * 0.75, -dist * 0.75, height)
    cam.rotation_euler = (mathutils.Vector((0, 0, look_z)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            o.hide_render = o not in objs
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


# ---------- the rides ------------------------------------------------------------------------------------------------

def build_skateboard():
    L, W, T = 3.6, 1.15, 0.11
    top = TOP["Skateboard"]
    deck = board_surface("Deck", L, W, kick=0.3, kick_start=1.15, concave=0.035, p=4, thick=T)
    move(deck, dz=top)
    done(deck, "Ride_Skateboard_Deck", "maple", bevel=0.02)
    textured(deck, "woodgrain", "C48C54", uv=2.5)
    grip = board_surface("Grip", L, W, kick=0.3, kick_start=1.15, concave=0.035, p=4, thick=0.012, inset=0.03)
    move(grip, dz=top + 0.013)  # just above the deck top: no z-fighting
    done(grip, "Ride_Skateboard_Grip", "grip")
    textured(grip, "slate", "2B2826", uv=1.2, rough=0.95)
    # underside paint: two stripes in the trail colours (just under the deck bottom)
    stripes = []
    for nm, y in (("StripeA", -0.32), ("StripeB", 0.32)):
        s = board_surface(nm, 0.5, W * 0.92, 0, 99, 0.035, p=8, thick=0.0, nx=6, ny=2)
        move(s, dy=y, dz=top - T - 0.006)
        for f in s.data.polygons:
            f.flip()
        stripes.append(done(s, "Ride_Skateboard_" + nm, "trail1" if nm == "StripeA" else "trail2"))
    # trucks: baseplate, hanger, kingpin bushing, axle
    trucks = []
    wheels = []
    wr = 0.16
    for y in (-1.12, 1.12):
        plate = c.box("p", (0.42, 0.5, 0.05), (0, y, top - T - 0.03))
        hanger = c.box("h", (0.86, 0.14, 0.1), (0, y, wr + 0.06))
        neck = c.box("n", (0.14, 0.14, top - T - 0.05 - wr - 0.06), (0, y, (top - T - 0.05 + wr + 0.06) / 2))
        axle = cyl("a", 0.03, 1.08, (0, y, wr), "X", 8)
        trucks += [plate, hanger, neck, axle]
        for x in (-0.47, 0.47):
            wheels.append(wheel("w", wr, 0.16, (x, y, wr)))
    truck = done(c.join(trucks, "t"), "Ride_Skateboard_Truck", "steel", bevel=0.015)
    c.metal_material(truck, "steel", 0.9, 0.3)
    wheel_o = done(c.join(wheels, "wh"), "Ride_Skateboard_Wheel", "trail1")
    return [deck, grip, truck, wheel_o] + stripes


def build_hoverboard():
    L, W, T = 3.8, 1.2, 0.2
    top = TOP["Hoverboard"]
    shell = board_surface("Shell", L, W, kick=0.14, kick_start=1.3, concave=0.0, p=2.6, thick=T, nose_only=True, nx=6, ny=28)
    move(shell, dz=top)
    done(shell, "Ride_Hoverboard_Shell", "shell", bevel=0.05)
    textured(shell, "pearl", "2C2440", uv=2.0, rough=0.25)  # dark pearly shell with a soft iridescent swirl
    pad = board_surface("Pad", L * 0.72, W * 0.7, kick=0.0, kick_start=9, concave=0.0, p=3, thick=0.02, nx=6, ny=12)
    move(pad, dz=top + 0.021)
    done(pad, "Ride_Hoverboard_Pad", "pad")
    textured(pad, "slate", "3A3150", uv=1.0, rough=0.95)
    # metal trim band around the edge: a flat ring, slightly bigger than the shell outline, at mid height
    ring_pts = []
    n = 32
    for i in range(n):
        a = 2 * math.pi * i / n
        sx, sy = math.cos(a), math.sin(a)
        p = 2.6
        r = (abs(sx) ** p + abs(sy) ** p) ** (-1 / p)
        y = sy * r * (L / 2 + 0.005)
        k = max((-y - 1.3) / (L / 2 - 1.3), 0)  # follows the nose as it curves up (same bend as the shell)
        ring_pts.append((sx * r * (W / 2 + 0.005), y, top - T + 0.02 + 0.14 * k * k))  # along the bottom edge
    trim = c.tube("Trim", ring_pts + [ring_pts[0]], [1] * (n + 1), bevel=0.03, resolution=4)
    done(trim, "Ride_Hoverboard_Trim", "steel")
    c.metal_material(trim, "steel", 0.9, 0.25)
    # glowing rails along both long sides (just outside the trim), the glow pad underneath, two tail fins (BACK = +Y)
    rails = []
    for x in (-1, 1):
        # a neon strip set into each long side of the shell (half of it shows), above the metal trim
        ts = (-0.8, -0.4, 0, 0.4, 0.8)
        pts = [(x * ((W / 2) * (1 - abs(t * 0.86) ** 2.6) ** (1 / 2.6) + 0.004), t * L / 2 * 0.86, top - T * 0.42) for t in ts]
        rails.append(c.tube("r", pts, [1] * len(ts), bevel=0.032, resolution=4))
    rail = done(c.join(rails, "rl"), "Ride_Hoverboard_GlowRail", "cyan")
    under = board_surface("GlowPad", L * 0.62, W * 0.62, 0, 99, 0, p=3, thick=0.04, nx=6, ny=10)
    move(under, dz=0.06)
    glowpad = done(under, "Ride_Hoverboard_GlowPad", "violet", bevel=0.02)
    fins = [fin("f", x * (W / 2 - 0.16), L / 2 - 0.62, top, 0.32, 0.38) for x in (-1, 1)]
    finobj = done(c.join(fins, "fn"), "Ride_Hoverboard_GlowFin", "cyan", smooth=False)
    # thruster pods under the shell: two short rounded cylinders the glow pad hangs from (part of the trim metal look)
    return [shell, pad, trim, rail, glowpad, finobj]


def build_skate():
    top = TOP["Skate"]
    SW, SL = 1.0, 1.25  # sole plate
    sole = c.box("Sole", (SW * 0.96, SL, 0.07), (0, 0, top - 0.035))
    done(sole, "Ride_Skate_Sole", "sole", bevel=0.025)
    # boot: ONE smooth shoe shell around the foot: a rounded outline (narrower at the toe, FRONT = -Y), low over the toes and
    # rising to the ankle at the back, its top edge rounded over; closed on top (the shin goes into it in game)
    def boot_height(y):
        k = min(max((y + SL * 0.1) / (SL * 0.45), 0), 1)
        return 0.3 + 0.46 * k * k * (3 - 2 * k)

    mesh = bpy.data.meshes.new("Boot")
    boot = bpy.data.objects.new("Boot", mesh)
    bpy.context.collection.objects.link(boot)
    bm = bmesh.new()
    N, K = 28, 6
    rings = []
    for lv in range(K + 1):
        f = lv / K
        ring = []
        for i in range(N):
            a = 2 * math.pi * i / N
            ca, sa = math.cos(a), math.sin(a)
            pe = 2.6
            ox = math.copysign(abs(ca) ** (2 / pe), ca) * SW * 0.49
            oy = math.copysign(abs(sa) ** (2 / pe), sa) * SL * 0.5
            ox *= 0.86 + 0.14 * min(max((oy + SL * 0.5) / (SL * 0.5), 0), 1)  # the toe is narrower
            shrink = 1 - 0.22 * (1 - math.cos(f * math.pi / 2))  # the top edge rolls inward
            h = boot_height(oy)
            ring.append(bm.verts.new((ox * shrink, oy * (1 - 0.1 * (1 - math.cos(f * math.pi / 2))), top + h * math.sin(f * math.pi / 2))))
        rings.append(ring)
    for lv in range(K):
        for i in range(N):
            j = (i + 1) % N
            bm.faces.new((rings[lv][i], rings[lv][j], rings[lv + 1][j], rings[lv + 1][i]))
    top_c = bm.verts.new((0, SL * 0.05, top + boot_height(SL * 0.05) * 0.98))
    for i in range(N):
        bm.faces.new((rings[K][i], rings[K][(i + 1) % N], top_c))
    bm.faces.new(rings[0][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    done(boot, "Ride_Skate_Boot", "boot", subsurf=1)
    textured(boot, "velvet", "FFF3E6", uv=0.8, rough=0.85)  # soft suede

    def boot_top_z(y):  # height of the closed top along the centre line (the fan from the front edge to top_c)
        y0, z0 = -SL * 0.45, top + boot_height(-SL * 0.5)
        y1, z1 = SL * 0.05, top + boot_height(SL * 0.05) * 0.98
        k = min(max((y - y0) / (y1 - y0), 0), 1)
        return z0 + (z1 - z0) * k

    cuff = c.torus("Cuff", 0.3, 0.07, (0, SL * 0.2, top + 0.74), major_seg=18, minor_seg=6)
    cuff.scale = (1.3, 0.95, 1)
    bpy.context.view_layer.objects.active = cuff
    cuff.select_set(True)
    bpy.ops.object.transform_apply(scale=True)
    cuff.select_set(False)
    done(cuff, "Ride_Skate_Cuff", "cuff")
    textured(cuff, "velvet", "F7A8C8", uv=0.6)
    laces = []
    for k in range(4):
        y = -SL * 0.3 + k * 0.12
        z = boot_top_z(y) + 0.005
        laces.append(c.tube("l", [(-0.17, y, z - 0.02), (0, y - 0.02, z + 0.01), (0.17, y, z - 0.02)], [1, 1, 1], bevel=0.022, resolution=4))
    lace = done(c.join(laces, "lc"), "Ride_Skate_Lace", "lace")
    # trucks + 4 wheels (quad skate), toe stopper at the FRONT
    parts, wheels = [], []
    wr = 0.12
    for y in (-SL * 0.33, SL * 0.33):
        parts.append(c.box("k", (0.22, 0.2, top - 0.07 - wr), (0, y, (top - 0.07 + wr) / 2)))
        parts.append(cyl("ax", 0.025, SW * 0.86, (0, y, wr), "X", 8))
        for x in (-SW * 0.36, SW * 0.36):
            wheels.append(wheel("w", wr, 0.15, (x, y, wr)))
    truck = done(c.join(parts, "tk"), "Ride_Skate_Truck", "steel", bevel=0.01)
    c.metal_material(truck, "steel", 0.9, 0.3)
    wheel_o = done(c.join(wheels, "wh"), "Ride_Skate_Wheel", "trail1")
    stop = cyl("Toe", 0.11, 0.16, (0, -SL / 2 - 0.02, top - 0.12), "Z", 14)
    stop.rotation_euler = (math.radians(-25), 0, 0)
    bpy.context.view_layer.objects.active = stop
    stop.select_set(True)
    bpy.ops.object.transform_apply(rotation=True)
    stop.select_set(False)
    toe_o = done(stop, "Ride_Skate_Toe", "pink", bevel=0.03)
    return [sole, boot, cuff, lace, truck, wheel_o, toe_o]


BUILDERS = {"Skateboard": build_skateboard, "Hoverboard": build_hoverboard, "Skate": build_skate}
VIEW = {"Skateboard": (4.2, 2.2, 0.4), "Hoverboard": (4.4, 2.4, 0.3), "Skate": (2.6, 1.6, 0.45)}

c.reset_scene()
os.makedirs(c.OUT_MODELS, exist_ok=True)
os.makedirs(PREVIEWS, exist_ok=True)
for name in WANT:
    objs = BUILDERS[name]()
    tris = c.triangle_count(objs)
    zs = [(o.matrix_world @ v.co).z for o in objs for v in o.data.vertices]
    print(f"RIDE {name}: TRIANGLES {tris}, parts {[o.name for o in objs]}, z {min(zs):.3f}..{max(zs):.3f}, top {TOP[name]}")
    c.export_glb(os.path.join(c.OUT_MODELS, f"Ride_{name}.glb"), objs)
    d, h, lz = VIEW[name]
    look(objs, os.path.join(PREVIEWS, f"Ride_{name}.png"), d, h, lz)
    look(objs, os.path.join(PREVIEWS, f"Ride_{name}_top.png"), d * 1.1, 0, 0, top=True)
    for o in objs:
        o.hide_render = True
        o.hide_set(True)
print("RIDES DONE")
