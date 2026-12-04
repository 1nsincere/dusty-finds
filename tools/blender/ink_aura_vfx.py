"""One of One "Ink Sovereign" aura art (Ace, 2026-12-03): hand-made VFX sprites and sculpted floating stones, so the aura does not use
Roblox's default particle textures (that is what makes an effect look templated). Blender 5.x, headless.

Run:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/ink_aura_vfx.py
Writes:
  assets/vfx/aura/ink_wisp.png    curling ink smoke, white on alpha (tinted grey / black in Roblox)
  assets/vfx/aura/ink_brush.png   a dry-brush stroke for the spiralling ribbons (Trail texture), bristle streaks + tapered ends
  assets/vfx/aura/dust_puff.png   a clumpy dust puff for the pressure dust at the feet
  assets/vfx/aura/glint.png       a thin four-point glint with a soft core for the embers
  assets/models/OneOfOne_AuraVfx.glb   six chunky stones (one shared slate texture) + four flat quads that CARRY the sprites:
       Import 3D it in Studio; the importer uploads the images, and Studio's SurfaceAppearance on each quad gives the ids.
"""

import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector, noise

sys.path.insert(0, os.path.dirname(__file__))
import common as c  # noqa: E402

c.reset_scene()
OUT = os.path.join(c.ROOT, "assets", "vfx", "aura")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1101)


# ---------- small numpy noise helpers (value noise + fbm + domain warp) ----------
def value_noise(h, w, cells, seed):
    g = np.random.default_rng(seed).random((cells + 1, cells + 1))
    ys = np.linspace(0, cells, h, endpoint=False)
    xs = np.linspace(0, cells, w, endpoint=False)
    yi, xi = ys.astype(int), xs.astype(int)
    yf, xf = ys - yi, xs - xi
    yf = yf * yf * (3 - 2 * yf)
    xf = xf * xf * (3 - 2 * xf)
    a = g[yi][:, xi]
    b = g[yi][:, xi + 1]
    cc = g[yi + 1][:, xi]
    d = g[yi + 1][:, xi + 1]
    top = a + (b - a) * xf[None, :]
    bot = cc + (d - cc) * xf[None, :]
    return top + (bot - top) * yf[:, None]


def fbm(h, w, base_cells, octaves, seed, gain=0.5):
    total = np.zeros((h, w))
    amp, norm = 1.0, 0.0
    for o in range(octaves):
        total += amp * value_noise(h, w, base_cells * (2 ** o), seed + o * 17)
        norm += amp
        amp *= gain
    return total / norm


def sample(img, yy, xx):
    h, w = img.shape
    yy = np.clip(yy, 0, h - 1).astype(int)
    xx = np.clip(xx, 0, w - 1).astype(int)
    return img[yy, xx]


def save_rgba(name, rgb, alpha):
    h, w = alpha.shape
    px = np.zeros((h, w, 4), dtype=np.float32)
    px[..., 0] = rgb[0] if np.isscalar(rgb[0]) else rgb[0]
    px[..., 1] = rgb[1] if np.isscalar(rgb[1]) else rgb[1]
    px[..., 2] = rgb[2] if np.isscalar(rgb[2]) else rgb[2]
    px[..., 3] = np.clip(alpha, 0, 1)
    img = bpy.data.images.new(name, width=w, height=h, alpha=True)
    img.pixels = px[::-1].ravel()  # Blender rows go bottom-up
    img.filepath_raw = os.path.join(OUT, name + ".png")
    img.file_format = "PNG"
    img.save()
    print("wrote", name)
    return img


# ---------- 1. ink wisp: curling smoke with domain-warped noise inside a soft blob ----------
def make_ink_wisp():
    n = 256
    y, x = np.mgrid[0:n, 0:n] / n
    warp1 = fbm(n, n, 3, 4, 11)
    warp2 = fbm(n, n, 3, 4, 29)
    wy = y * n + (warp1 - 0.5) * n * 0.55
    wx = x * n + (warp2 - 0.5) * n * 0.55
    density = sample(fbm(n, n, 4, 5, 47), wy, wx)
    curls = sample(fbm(n, n, 9, 3, 83), wy * 1.3, wx * 1.3)
    r = np.sqrt((x - 0.5) ** 2 + (y - 0.52) ** 2) / 0.5
    blob = np.clip(1 - r, 0, 1) ** 1.6
    a = np.clip((density - 0.38) * 2.6, 0, 1) * blob
    a = a * (0.65 + 0.35 * curls)  # wispy inner detail, not a flat disc
    a = np.clip(a * 1.35, 0, 1)
    # a lighter rim on the curls so the tint reads as layered ink, not a grey blob
    shade = 0.78 + 0.22 * np.clip((curls - 0.4) * 2, 0, 1)
    return save_rgba("ink_wisp", (shade, shade, shade), a)


# ---------- 2. dry brush stroke for the ribbons: bristle streaks along x, ragged tapered ends ----------
def make_ink_brush():
    w, h = 512, 128
    y, x = np.mgrid[0:h, 0:w]
    u, v = x / w, y / h
    # each row is a bristle; a little noise along x so the bristle lines are not ruler-straight
    bristles = value_noise(h, 1, 60, 5)[:, 0:1]
    bristles = np.repeat(bristles, w, axis=1)
    wobble = (fbm(h, w, 3, 2, 21) - 0.5) * 0.06
    # the stroke centre drifts and the stroke gets thinner as the brush lifts (pressed in at the left, dragged out to the right)
    centre = 0.5 + 0.07 * np.sin(u * math.pi * 1.4 + 0.6) + wobble
    half = 0.44 * (1 - 0.6 * u) + 0.03 * (fbm(h, w, 10, 2, 13) - 0.5)
    dist = np.abs(v - centre)
    body = np.clip((half - dist) / 0.025, 0, 1)
    taper = np.clip(u / 0.06, 0, 1) ** 0.6 * np.clip((1 - u) / 0.5, 0, 1) ** 1.5
    # dryness grows along the stroke: solid ink at the start, split bristles and gaps at the end
    streak_breaks = fbm(h, w, 8, 3, 9)
    dryness = 0.25 + 0.6 * u
    ink = np.clip((bristles * 0.7 + streak_breaks * 0.5 - dryness) * 5, 0, 1)
    ink = np.maximum(ink, np.clip(1 - u / 0.3, 0, 1))  # the first third stays solid
    a = body * taper * ink
    return save_rgba("ink_brush", (1.0, 1.0, 1.0), a)


# ---------- 3. dust puff: clumps, darker core edges ----------
def make_dust():
    n = 128
    y, x = np.mgrid[0:n, 0:n] / n
    r = np.sqrt((x - 0.5) ** 2 + (y - 0.5) ** 2) / 0.5
    clumps = fbm(n, n, 5, 4, 61)
    a = np.clip(1 - r, 0, 1) ** 1.2 * np.clip((clumps - 0.3) * 2.2, 0, 1)
    return save_rgba("dust_puff", (1.0, 1.0, 1.0), a * 0.9)


# ---------- 4. glint: thin four-point star (long vertical, shorter horizontal) with a soft core ----------
def make_glint():
    n = 128
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    core = np.exp(-(x ** 2 + y ** 2) / 0.0025)
    vert = np.exp(-(x ** 2) / 0.00012) * np.clip(1 - np.abs(y) / 0.5, 0, 1) ** 2.2
    horiz = np.exp(-(y ** 2) / 0.00012) * np.clip(1 - np.abs(x) / 0.34, 0, 1) ** 2.2
    halo = np.exp(-(x ** 2 + y ** 2) / 0.02) * 0.25
    a = np.clip(core + vert + horiz * 0.8 + halo, 0, 1)
    return save_rgba("glint", (1.0, 1.0, 1.0), a)


sprites = {
    "inkwisp": make_ink_wisp(),
    "brush": make_ink_brush(),
    "dust": make_dust(),
    "glint": make_glint(),
}


# ---------- slate texture for the stones: grain, flecks, a few hairline cracks ----------
def make_slate():
    n = 256
    base = fbm(n, n, 4, 5, 201)
    grain = fbm(n, n, 32, 2, 223)
    cracks = np.abs(fbm(n, n, 6, 3, 241) - 0.5)
    crack = np.clip(1 - cracks / 0.02, 0, 1) * 0.5
    v = 0.12 + 0.1 * base + 0.05 * grain - 0.07 * crack
    flecks = (fbm(n, n, 48, 1, 263) > 0.83) * 0.08
    v = np.clip(v + flecks, 0, 1)
    rgb = (v * 0.96, v * 0.97, v * 1.02)  # a hint of cold blue-grey
    img = save_rgba("slate", rgb, np.ones((n, n)))
    return img


slate = make_slate()


def textured_material(name, image, alpha=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = image
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha:
        mat.node_tree.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        mat.blend_method = "BLEND" if hasattr(mat, "blend_method") else mat.blend_method
    bsdf.inputs["Roughness"].default_value = 0.9
    return mat


# ---------- six chunky stones: noisy icospheres, flattened underneath, faceted ----------
stone_mat = textured_material("OneOfOne_Slate", slate)
objs = []
random.seed(7)
for i in range(6):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.5)
    sx, sy, sz = random.uniform(0.8, 1.25), random.uniform(0.75, 1.15), random.uniform(0.55, 0.85)
    seed_off = Vector((i * 3.1, i * 1.7, i * 2.3))
    for vtx in bm.verts:
        p = vtx.co.copy()
        d = noise.noise(p * 2.2 + seed_off) * 0.18 + noise.noise(p * 5.0 + seed_off) * 0.06
        vtx.co = p * (1 + d)
        vtx.co.x *= sx
        vtx.co.y *= sy
        vtx.co.z *= sz
        if vtx.co.z < -0.18:  # a flat-ish broken underside, as if torn out of the floor
            vtx.co.z = -0.18 + (vtx.co.z + 0.18) * 0.25
    # random planar chips for sharp facets
    for _ in range(3):
        n = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.2, 1))).normalized()
        cut = random.uniform(0.28, 0.4)
        for vtx in bm.verts:
            dist = vtx.co.dot(n)
            if dist > cut:
                vtx.co -= n * (dist - cut)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        for loop in f.loops:
            co = loop.vert.co
            loop[uv].uv = (co.x * 0.9 + 0.5 + i * 0.13, co.y * 0.9 + co.z * 0.5 + 0.5)
    me = bpy.data.meshes.new(f"AuraStone{i + 1}_mesh")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(f"AuraStone{i + 1}", me)
    ob.location = (i * 1.4, 0, 0)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(stone_mat)
    objs.append(ob)

# ---------- the sprite carriers: flat quads, one per sprite ----------
for j, (key, img) in enumerate(sprites.items()):
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.5)
    layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for loop in f.loops:
            loop[layer].uv = (loop.vert.co.x + 0.5, loop.vert.co.y + 0.5)
    me = bpy.data.meshes.new(f"AuraVfx_{key}_mesh")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(f"AuraVfx_{key}", me)
    ob.location = (j * 1.4, 3, 0)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(textured_material(f"AuraVfx_{key}_mat", img, alpha=True))
    objs.append(ob)

os.makedirs(c.OUT_MODELS, exist_ok=True)
c.export_glb(os.path.join(c.OUT_MODELS, "OneOfOne_AuraVfx.glb"), objs)
print("exported OneOfOne_AuraVfx.glb")
