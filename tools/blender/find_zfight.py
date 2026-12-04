"""Find z-fighting in exported skin models (2026-12-04, Ace: "parts overlapping so the paint glitches").

Z-fighting = two faces of DIFFERENT objects lying in the same plane and overlapping: the GPU can't tell which is in front,
so the colours flicker. This loads a GLB and reports, per skin, every pair of objects with coplanar overlapping faces
(same facing direction, planes closer than TOL, 2D overlap of the faces' bounds).

Run:  DF_GLB=assets/models/Skins_Secret.glb "<blender.exe>" --background --python tools/blender/find_zfight.py
"""
import os
from collections import defaultdict

import bpy
from mathutils import Vector

TOL = 0.004  # metres (Roblox studs after the import scale); planes closer than this fight
NORMAL_DOT = 0.999
MIN_AREA = 0.0004

path = os.environ.get("DF_GLB")
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.abspath(path))


def skin_of(name):
    return name.split("_")[0]


faces_by_skin = defaultdict(list)  # skin -> [(obj, normal, d, bbox_min, bbox_max, centre)]
for ob in bpy.context.scene.objects:
    if ob.type != "MESH":
        continue
    mw = ob.matrix_world
    nm = mw.to_3x3().inverted().transposed()
    me = ob.data
    for p in me.polygons:
        if p.area < MIN_AREA:
            continue
        n = (nm @ p.normal).normalized()
        verts = [mw @ me.vertices[i].co for i in p.vertices]
        c = sum(verts, Vector()) / len(verts)
        lo = Vector((min(v.x for v in verts), min(v.y for v in verts), min(v.z for v in verts)))
        hi = Vector((max(v.x for v in verts), max(v.y for v in verts), max(v.z for v in verts)))
        faces_by_skin[skin_of(ob.name)].append((ob.name, n, n.dot(c), lo, hi, c))


def overlap(a_lo, a_hi, b_lo, b_hi, n):
    # overlap on the two axes most perpendicular to the normal
    axes = sorted(range(3), key=lambda i: abs(n[i]))[:2]
    for i in axes:
        if min(a_hi[i], b_hi[i]) - max(a_lo[i], b_lo[i]) <= 0.002:
            return False
    return True


for skin, faces in sorted(faces_by_skin.items()):
    # bucket by rounded normal + plane distance for speed
    buckets = defaultdict(list)
    for f in faces:
        n = f[1]
        key = (round(n.x, 2), round(n.y, 2), round(n.z, 2), round(f[2] / 0.01))
        buckets[key].append(f)
    hits = defaultdict(lambda: [0, None])
    keys = list(buckets.keys())
    for key in keys:
        group = []
        for dk in (-1, 0, 1):
            group += buckets.get((key[0], key[1], key[2], key[3] + dk), [])
        mine = buckets[key]
        for a in mine:
            for b in group:
                if a[0] >= b[0]:
                    continue  # different objects only, each pair once
                if a[1].dot(b[1]) < NORMAL_DOT or abs(a[2] - b[2]) > TOL:
                    continue
                if overlap(a[3], a[4], b[3], b[4], a[1]):
                    h = hits[(a[0], b[0])]
                    h[0] += 1
                    h[1] = a[5]
    print(f"== {skin}: {len(hits)} fighting pair(s)")
    for (oa, ob_), (count, where) in sorted(hits.items(), key=lambda kv: -kv[1][0]):
        print(f"   {oa}  x  {ob_}: {count} face pairs, e.g. at ({where.x:.2f}, {where.y:.2f}, {where.z:.2f})")
