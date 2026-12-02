"""Dusty Finds: fit Sean's Meshy AI Kitsune shelf (assets/skin-designs/ShelfKitsune_3D_Meshy_AI_*.glb) to the game's shelf.

The Meshy model follows Sean's design closely but is not to scale, its corner fox heads stick out past the ends, and its top
has small bumps where items sit. This script (Blender 5.x, headless):
  1. scales the body to the game shelf: 11.2 long (X) x 4.2 deep (Y), the top at exactly Z = 4.2 (origin bottom centre,
     front -Y);
  2. moves each corner head (its loose pieces above the top) in so it stays within 0.15 of the footprint, without
     squashing it;
  3. flattens the top just under 4.2 and lays a new top inlay on it, flush at exactly 4.2: a cream panel with three
     gold-framed glowing squares ("Glow" -> Neon, the skin's light) exactly on the game's shelf slots (-3.5, 0, 3.5;
     2.8 square). Meshy drew its squares closer together and smaller, so items would have sat beside them;
  4. exports assets/models/ShelfKitsune.glb (texture embedded) and renders a preview.

Run:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/kitsune_meshy.py
Env:
  DF_MESHY        the Meshy .glb (default: the newest assets/skin-designs/ShelfKitsune_3D_Meshy_AI_*.glb)
  DF_PREVIEW_DIR  preview folder (default assets/previews/skins)
"""

import glob
import math
import os
import sys

import bmesh
import bpy
import mathutils
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(__file__))
import common as c  # noqa: E402

L, D, TOP = 11.2, 4.2, 4.2
MAX_OVER = 0.15  # nothing more than this past the footprint
SPOTS = (-3.5, 0.0, 3.5)  # the game's three shelf slots (same as the other shelf skins)
SLOT = 2.8  # each slot's square (DisplaySlots.SlotN are 2.8 x 2.8)
FRAME_W = 0.14  # gold frame bar width
INLAY = (L - 0.72, D - 0.78)  # the cream top panel: inside Meshy's teal top border
GLOW, CREAM, GOLD = "FF9E6D", "F5EBD6", "E3B23C"


def islands(bm):
    seen, out = set(), []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack, comp = [v], []
        seen.add(v.index)
        while stack:
            a = stack.pop()
            comp.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b.index not in seen:
                    seen.add(b.index)
                    stack.append(b)
        out.append(comp)
    return out


def main():
    src = os.environ.get("DF_MESHY") or sorted(glob.glob(os.path.join(c.ROOT, "assets", "skin-designs", "ShelfKitsune_3D_Meshy_AI_*.glb")))[-1]
    c.reset_scene()
    bpy.ops.import_scene.gltf(filepath=src)
    obj = [o for o in bpy.data.objects if o.type == "MESH"][0]
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.transform(obj.matrix_world)
    obj.matrix_world = mathutils.Matrix.Identity(4)

    # --- 1. measure the body (not the heads): pieces that stay below the top, away from the very corners
    lo = mathutils.Vector([min(v.co[i] for v in bm.verts) for i in range(3)])
    hi = mathutils.Vector([max(v.co[i] for v in bm.verts) for i in range(3)])
    bvh = BVHTree.FromBMesh(bm)
    tops = []
    for fx in (-0.3, -0.15, 0.15, 0.3):  # ray cast down onto the plain top between the item squares
        for fy in (-0.25, 0.25):
            x = (lo.x + hi.x) / 2 + fx * (hi.x - lo.x)
            y = (lo.y + hi.y) / 2 + fy * (hi.y - lo.y)
            hit = bvh.ray_cast(mathutils.Vector((x, y, hi.z + 1)), mathutils.Vector((0, 0, -1)))
            if hit[0]:
                tops.append(hit[0].z)
    tops.sort()
    top_z = tops[len(tops) // 2]
    parts = islands(bm)
    head_parts, body_verts = [], []
    for comp in parts:
        zmax = max(v.co.z for v in comp)
        if zmax > top_z + 0.04 * (hi.z - lo.z):  # sticks up above the top: a corner head (ears, face, neck)
            head_parts.append(comp)
        else:
            body_verts.extend(comp)
    bx0, bx1 = min(v.co.x for v in body_verts), max(v.co.x for v in body_verts)
    by0, by1 = min(v.co.y for v in body_verts), max(v.co.y for v in body_verts)
    sx, sy, sz = L / (bx1 - bx0), D / (by1 - by0), TOP / (top_z - lo.z)
    cx, cy = (bx0 + bx1) / 2, (by0 + by1) / 2
    print(f"MESHY {os.path.basename(src)}: {len(parts)} pieces, {len(head_parts)} head pieces; body scale x{sx:.3f} y{sy:.3f} z{sz:.3f}")

    def to_game(p):
        return mathutils.Vector(((p.x - cx) * sx, (p.y - cy) * sy, (p.z - lo.z) * sz))

    head_set = {v.index for comp in head_parts for v in comp}
    # --- 2. heads: grouped per corner, moved (not squashed) so they end within MAX_OVER; their own shape scaled evenly
    groups = {}
    for comp in head_parts:
        cen = sum((v.co for v in comp), mathutils.Vector()) / len(comp)
        key = (1 if cen.x > cx else -1, 1 if cen.y > cy else -1)
        groups.setdefault(key, []).extend(comp)
    even = (sx * sy * sz) ** (1 / 3)
    for (gx, gy), verts in groups.items():
        cen = sum((v.co for v in verts), mathutils.Vector()) / len(verts)
        anchor = to_game(cen)
        moved = [anchor + (v.co - cen) * even for v in verts]
        over_x = max(gx * p.x for p in moved) - (L / 2 + MAX_OVER)
        over_y = max(gy * p.y for p in moved) - (D / 2 + MAX_OVER)
        shift = mathutils.Vector((-gx * max(0.0, over_x), -gy * max(0.0, over_y), 0))
        for v, p in zip(verts, moved):
            v.co = p + shift
        print(f"MESHY head {gx:+d},{gy:+d}: moved in x {max(0.0, over_x):.2f}  y {max(0.0, over_y):.2f}")
    for v in bm.verts:
        if v.index not in head_set:
            v.co = to_game(v.co)

    # --- 3. flatten the item area just under TOP (Meshy's raised squares go flat; the inlay covers them)
    flat = 0
    for v in bm.verts:
        if v.index in head_set:
            continue
        if abs(v.co.x) < L / 2 - 0.3 and abs(v.co.y) < D / 2 - 0.3 and v.co.z > TOP - 0.06:
            v.co.z = TOP - 0.02
            flat += 1
    print(f"MESHY flattened {flat} top vertices")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    obj.name = "ShelfKitsune_Body"
    obj.data.name = "ShelfKitsune_Body_mesh"

    # the top inlay, flush at TOP: cream panel, gold frames on the slots, glowing squares inside them
    def flat_mat(name, hexstr, emission=0.0, metallic=0.0, roughness=0.55):
        m = bpy.data.materials.new(name)
        rgba = c.hex_to_rgba(hexstr)
        m.diffuse_color = rgba
        m.use_nodes = True
        b = m.node_tree.nodes.get("Principled BSDF")
        b.inputs["Base Color"].default_value = rgba
        b.inputs["Metallic"].default_value = metallic
        b.inputs["Roughness"].default_value = roughness
        if emission:
            b.inputs["Emission Color"].default_value = rgba
            b.inputs["Emission Strength"].default_value = emission
        return m

    def group(name, boxes, mat):
        made = [c.box(name, size, center) for size, center in boxes]
        o = c.join(made, name) if len(made) > 1 else made[0]
        o.name = name
        o.data.materials.clear()
        o.data.materials.append(mat)
        return o

    t = 0.03
    cream = group("ShelfKitsune_Top", [((INLAY[0], INLAY[1], t), (0, 0, TOP - 0.005 - t / 2))], flat_mat("ShelfKitsune_Top_mat", CREAM))
    inner = SLOT - 2 * FRAME_W
    frames = []
    for x in SPOTS:
        for sgn in (1, -1):
            frames.append(((SLOT, FRAME_W, t), (x, sgn * (SLOT - FRAME_W) / 2, TOP - t / 2)))
            frames.append(((FRAME_W, inner, t), (x + sgn * (SLOT - FRAME_W) / 2, 0, TOP - t / 2)))
    gold = group("ShelfKitsune_Gold", frames, flat_mat("ShelfKitsune_Gold_mat", GOLD, metallic=0.85, roughness=0.3))
    glow = group("ShelfKitsune_Glow", [((inner, inner, t), (x, 0, TOP - t / 2)) for x in SPOTS], flat_mat("ShelfKitsune_Glow_mat", GLOW, emission=0.8))

    objs = [obj, cream, gold, glow]
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    mn = [min(p[i] for p in pts) for i in range(3)]
    mx = [max(p[i] for p in pts) for i in range(3)]
    print(f"MESHY result: {c.triangle_count(objs)} triangles, x {mn[0]:.2f}..{mx[0]:.2f} y {mn[1]:.2f}..{mx[1]:.2f} z {mn[2]:.2f}..{mx[2]:.2f}")

    out = os.path.join(c.OUT_MODELS, "ShelfKitsune.glb")
    c.export_glb(out, objs)
    print("EXPORTED", out)

    # preview, same camera as tools/blender/skins.py shelves
    preview_dir = os.environ.get("DF_PREVIEW_DIR") or os.path.join(c.OUT_PREVIEWS, "skins")
    os.makedirs(preview_dir, exist_ok=True)
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 1000, 760
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.95, 0.95, 0.95, 1)
    scene.world = world
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 2.5
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    for name, loc, target in (("ShelfKitsune", (7.5, -12.5, 7.7), (0, 0, 2.0)), ("ShelfKitsune_top", (0.0, -3.0, 16.0), (0, 0, 4.2))):
        cam.location = loc
        cam.rotation_euler = (mathutils.Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(preview_dir, name + ".png")
        bpy.ops.render.render(write_still=True)
    print("done")


main()
