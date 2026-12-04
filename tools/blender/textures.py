"""Procedural, seamless PBR textures for the town (colour + normal), made with numpy inside Blender. No downloads, no licences.

Each texture covers 8 x 8 studs (the box-UV scale used by the building scripts: 1 UV unit = 8 studs).
Colour maps are kept light/neutral where Studio should tint them per building (plaster): SurfaceAppearance.Color multiplies.
apply(obj, kind) replaces the object's material with an image-textured Principled BSDF that the glTF exporter writes out;
Roblox's Import 3D turns it into a SurfaceAppearance.
"""

import bpy
import numpy as np

_cache = {}
_raw = {}  # kind -> (colour array, normal array) so tinted() can make coloured copies
rng = np.random.default_rng(11)


def fnoise(n, beta=2.0, lo=2.0):
    """Seamless fractal noise in [0, 1] (periodic because it is built in the frequency domain)."""
    w = rng.standard_normal((n, n))
    f = np.fft.fftfreq(n) * n
    r = np.sqrt(f[:, None] ** 2 + f[None, :] ** 2)
    r[0, 0] = 1
    amp = 1.0 / np.maximum(r, lo) ** (beta / 2)
    out = np.real(np.fft.ifft2(np.fft.fft2(w) * amp))
    out -= out.min()
    return out / out.max()


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    nz = np.ones_like(h)
    l = np.sqrt(dx * dx + dy * dy + nz * nz)
    return np.stack([(-dx / l) * 0.5 + 0.5, (-dy / l) * 0.5 + 0.5, (nz / l) * 0.5 + 0.5], -1)


def to_image(name, rgb, non_color=False):
    n = rgb.shape[0]
    img = bpy.data.images.new(name, n, n, alpha=False, is_data=non_color)
    # colour space first: changing it later reloads the buffer and wipes the pixels (that made the normals black)
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    rgba = np.concatenate([np.clip(rgb, 0, 1), np.ones((n, n, 1))], -1).astype(np.float32)
    img.pixels.foreach_set(rgba.ravel())
    img.file_format = "PNG"
    img.pack()
    return img


def blocks(n, rows, cols, grout, offset=True, jitter=0.0):
    """Mask of block ids and grout for a running-bond pattern. Returns (grout_mask 0..1, block_value per pixel)."""
    y = np.arange(n)[:, None] / n * rows
    x = np.arange(n)[None, :] / n * cols
    row = np.floor(y).astype(int)
    xs = x + (row % 2) * 0.5 * offset
    col = np.floor(xs).astype(int) % cols
    fy, fx = y - np.floor(y), xs - np.floor(xs)
    g = np.minimum(np.minimum(fy, 1 - fy) * n / rows, np.minimum(fx, 1 - fx) * n / cols)
    mask = np.clip(g / (grout * n / 64), 0, 1)
    ids = (row * 97 + col * 31) % 997
    vals = np.random.default_rng(3).random(997)[ids]
    return mask, vals


# ===== Skin-set theme walls (2026-12-05, Config.Themes tier "skinset") =====
# One NEUTRAL (grey) pattern per premium skin set, tinted in Studio by the theme's wall paint, like arcadegrid / logwall.
# 512 px = 8 x 8 studs, seamless: every motif is placed with wrapped distances so it continues across the tile edge.
SET_FINISHES = ("gildedpanel", "celestialstar", "machucatile", "runestone", "hullplanks", "nebula", "sakura", "capiz", "dragonscale")


def _grid(n):
    return np.arange(n)[:, None].astype(float), np.arange(n)[None, :].astype(float)


def _wrap(d, n):
    return (d + n / 2) % n - n / 2


def _smooth(e0, e1, v):
    t = np.clip((v - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def _star(dx, dy, r, points=8, sharp=0.55):
    """Soft star mask: radius wobbles with the angle (points tips)."""
    ang = np.arctan2(dy, dx)
    rr = np.sqrt(dx * dx + dy * dy)
    edge = r * (sharp + (1 - sharp) * np.abs(np.cos(ang * points / 2)) ** 6)
    return 1 - _smooth(edge * 0.85, edge, rr)


def set_finish(kind):
    n = 512
    y, x = _grid(n)
    srng = np.random.default_rng(sum(map(ord, kind)))
    if kind == "gildedpanel":  # Gilded: boiserie wall, 2 x 2 raised panels per tile, bevelled frames, an inner gilt moulding line, faint damask
        c = n // 2
        fy, fx = (y % c) / c, (x % c) / c
        d = np.minimum(np.minimum(fy, 1 - fy), np.minimum(fx, 1 - fx))  # 0 at the frame edge, 0.5 in the middle
        frame = d < 0.07
        bevel = _smooth(0.07, 0.11, d)
        mould = np.exp(-((d - 0.15) / 0.008) ** 2)  # the thin gilt line inside each panel
        dam = 0.5 + 0.5 * np.sin(fx * np.pi * 8) * np.sin(fy * np.pi * 8 + np.sin(fx * np.pi * 4))
        tone = np.where(frame, 0.92, 0.70 + 0.10 * bevel + 0.04 * dam) + 0.22 * mould + 0.03 * (fnoise(n, 1.2, 2) - 0.5)
        h = np.where(frame, 1.0, 0.35 + 0.35 * bevel) + 0.25 * mould
        return np.stack([tone, tone * 0.98, tone * 0.93], -1), normal_from_height(h, 5.0)
    if kind == "celestialstar":  # Celestial: soft veined marble with gilt 8-point stars in a half-drop lattice and faint rays around each
        warp = fnoise(n, 2.2, 2)
        veins = np.abs(np.sin((x / n * 2 + y / n * 3 + warp * 3.0) * np.pi)) ** 0.2
        base = 0.86 - 0.10 * (1 - veins) + 0.02 * (fnoise(n, 1.0, 1) - 0.5)
        stars = np.zeros((n, n))
        rays = np.zeros((n, n))
        for cy, cx, r in ((64, 64, 34), (192, 192, 34), (320, 64, 34), (448, 192, 34), (64, 320, 34), (192, 448, 34), (320, 320, 34), (448, 448, 34),
                          (128, 192, 12), (256, 64, 12), (384, 320, 12), (0, 448, 12), (128, 448, 12), (256, 320, 12), (384, 64, 12), (0, 192, 12)):
            dy, dx = _wrap(y - cy, n), _wrap(x - cx, n)
            stars = np.maximum(stars, _star(dx, dy, r))
            rr = np.sqrt(dx * dx + dy * dy)
            rays = np.maximum(rays, (np.abs(np.cos(np.arctan2(dy, dx) * 12)) ** 30) * np.clip(1 - rr / (r * 2.2), 0, 1) * (rr > r))
        tone = np.clip(base + 0.12 * stars + 0.06 * rays, 0, 1)
        return np.stack([tone, tone * 0.97, tone * 0.9], -1), normal_from_height(0.2 * veins + 0.8 * stars, 2.4)
    if kind == "machucatile":  # Machuca: 2-stud encaustic cement tiles: a ring, quarter circles at the corners and a 4-petal flower, 3 tones
        t = n // 4
        fy, fx = (y % t) / t - 0.5, (x % t) / t - 0.5
        r = np.sqrt(fx * fx + fy * fy)
        cr = np.sqrt((0.5 - np.abs(fx)) ** 2 + (0.5 - np.abs(fy)) ** 2)  # distance to the nearest corner
        ang = np.arctan2(fy, fx)
        petal = r < 0.22 * (0.45 + 0.55 * np.abs(np.cos(ang * 2)))
        ring = np.abs(r - 0.33) < 0.035
        corner = cr < 0.2
        grout = np.minimum(0.5 - np.abs(fx), 0.5 - np.abs(fy)) < 0.012
        tone = np.full((n, n), 0.88)
        tone = np.where(corner, 0.52, tone)
        tone = np.where(ring, 0.62, tone)
        tone = np.where(petal, 0.45, tone)
        tone = np.where(r < 0.05, 0.9, tone)
        tone = np.where(grout, 0.35, tone) + 0.05 * (fnoise(n, 1.0, 2) - 0.5)
        return np.stack([tone, tone * 0.98, tone * 0.95], -1), normal_from_height(np.where(grout, 0.0, 1.0) + 0.05 * fnoise(n, 0.8, 1), 3.0)
    if kind == "runestone":  # Runic: big slate blocks (running bond) with one carved rune per block; the carving is darker and recessed
        mask, vals = blocks(n, 4, 2, 0.9)
        rows, cols = 4, 2
        by = np.floor(y / n * rows)
        bx = np.floor((x / n * cols + (by % 2) * 0.5) % cols)
        fy = (y / n * rows) % 1 - 0.5
        fx = (x / n * cols + (by % 2) * 0.5) % 1 - 0.5
        carve = np.zeros((n, n))
        glyphs = [srng.integers(0, 6, 3) for _ in range(rows * cols)]
        for bi in range(rows):
            for bj in range(cols):
                sel = (by == bi) & (bx == bj)
                g = glyphs[bi * cols + bj]
                u, v = fx * 2.0, fy * 1.0  # blocks are 2:1, keep the rune upright
                strokes = [np.abs(u) < 0.03]  # the stem
                for k in g:
                    if k == 0:
                        strokes.append((np.abs(v - (u * 1.0 - 0.15)) < 0.03) & (np.abs(u) < 0.18))
                    elif k == 1:
                        strokes.append((np.abs(v + (u * 1.0 + 0.1)) < 0.03) & (u > 0) & (u < 0.18))
                    elif k == 2:
                        strokes.append((np.abs(v - 0.2) < 0.03) & (np.abs(u) < 0.15))
                    elif k == 3:
                        strokes.append((np.abs(v - (-u - 0.2)) < 0.03) & (u < 0) & (u > -0.18))
                    elif k == 4:
                        strokes.append((np.abs(np.sqrt(u * u + (v + 0.1) ** 2) - 0.14) < 0.025) & (u > 0))
                    else:
                        strokes.append((np.abs(v - (u + 0.05)) < 0.03) & (np.abs(u) < 0.2))
                st = np.zeros((n, n), bool)
                for s in strokes:
                    st |= s
                st &= np.abs(v) < 0.34
                carve = np.where(sel & st, 1.0, carve)
        warp = fnoise(n, 2.0, 2)
        bands = 0.5 + 0.5 * np.sin((y / n * 9 + warp * 1.6) * np.pi * 2)
        tone = (0.74 + 0.10 * (vals - 0.5) + 0.08 * (bands - 0.5)) * (0.6 + 0.4 * mask) - 0.32 * carve
        h = mask * 0.8 + 0.15 * bands - 0.6 * carve
        return np.stack([tone, tone * 0.98, tone * 1.02], -1), normal_from_height(h, 4.0)
    if kind == "hullplanks":  # Galleon: a ship's hull: 8 long planks, staggered butt joints, two treenails at every joint, wavy grain, tar seams
        rows = 8
        rs = n // rows
        ri = y // rs
        fy = (y % rs) / rs
        off = (ri * 197) % n
        xs = (x + off) % n
        joint = np.minimum(xs % (n // 2), (n // 2) - xs % (n // 2))
        seam = np.minimum(fy, 1 - fy) < 0.06
        jl = joint < 2.5
        warp = fnoise(n, 2.0, 2)
        grain = np.sin((xs / n * 3 + fy * 2 + warp * 4 + ri * 0.7) * np.pi * 2)
        nail = np.zeros((n, n))
        for fyc in (0.3, 0.7):
            nail = np.maximum(nail, np.exp(-((joint - 9) ** 2 + ((fy - fyc) * rs) ** 2) / 8))
        tone = 0.74 + 0.08 * ((ri * 3 % 4) / 3) + 0.06 * grain + 0.04 * (fnoise(n, 1.0, 1) - 0.5)
        tone = np.where(seam | jl, 0.28, tone) - 0.35 * nail
        h = np.where(seam | jl, 0.0, 0.8 + 0.05 * grain) - 0.3 * nail
        return np.stack([tone, tone * 0.95, tone * 0.88], -1), normal_from_height(h, 3.2)
    if kind == "nebula":  # Cosmic: dark-ish night sky clouds with stars baked in (big ones glow) and a few faint constellation lines
        cloud = fnoise(n, 2.6, 2)
        wisp = fnoise(n, 1.8, 3)
        tone = 0.42 + 0.35 * cloud ** 1.5 + 0.12 * wisp
        stars = np.zeros((n, n))
        pts = srng.random((70, 3))
        for py, px, s in pts:
            dy, dx = _wrap(y - py * n, n), _wrap(x - px * n, n)
            rr = dx * dx + dy * dy
            size = 0.6 + 2.6 * s ** 4
            stars = np.maximum(stars, np.exp(-rr / (size * size)) + (s > 0.93) * 0.5 * np.exp(-rr / 60) * (np.abs(dx) < 1.2) + (s > 0.93) * 0.5 * np.exp(-rr / 60) * (np.abs(dy) < 1.2))
        lines = np.zeros((n, n))
        for a, b in ((0, 1), (1, 2), (2, 3), (5, 6), (6, 7)):
            (ay, ax, _), (byy, bxx, _) = pts[a] * [n, n, 1], pts[b] * [n, n, 1]
            vy, vx = _wrap(byy - ay, n), _wrap(bxx - ax, n)
            L2 = vy * vy + vx * vx + 1e-6
            py_, px_ = _wrap(y - ay, n), _wrap(x - ax, n)
            t = np.clip((py_ * vy + px_ * vx) / L2, 0, 1)
            dd = (py_ - t * vy) ** 2 + (px_ - t * vx) ** 2
            lines = np.maximum(lines, np.exp(-dd / 0.8) * 0.25)
        tone = np.clip(tone + stars + lines, 0, 1)
        return np.stack([tone, tone, tone], -1), normal_from_height(cloud * 0.2, 0.3)
    if kind == "sakura":  # Sakura: pearly ground with scattered five-petal cherry blossoms (raised, lighter) and a few loose petals
        sw = fnoise(n, 2.6, 2)
        base = 0.80 + 0.04 * np.sin(sw * 9) + 0.03 * (fnoise(n, 1.2, 1) - 0.5)
        flower = np.zeros((n, n))
        centre = np.zeros((n, n))
        for py, px, s, rot in srng.random((22, 4)):
            r = 18 + 26 * s
            dy, dx = _wrap(y - py * n, n), _wrap(x - px * n, n)
            rr = np.sqrt(dx * dx + dy * dy)
            ang = np.arctan2(dy, dx) + rot * 6.28
            petals = r * (0.55 + 0.45 * np.abs(np.cos(ang * 2.5)) ** 0.7) * (1 - 0.12 * (np.abs(np.cos(ang * 2.5 * 2)) > 0.97))
            flower = np.maximum(flower, 1 - _smooth(petals * 0.9, petals, rr))
            centre = np.maximum(centre, np.exp(-(rr / (r * 0.18)) ** 2))
        for py, px, rot in srng.random((26, 3)):
            dy, dx = _wrap(y - py * n, n), _wrap(x - px * n, n)
            c, s_ = np.cos(rot * 6.28), np.sin(rot * 6.28)
            u, v = dx * c - dy * s_, dx * s_ + dy * c
            flower = np.maximum(flower, 1 - _smooth(0.8, 1.0, (u / 7) ** 2 + (v / 4) ** 2))
        tone = np.clip(base + 0.16 * flower - 0.22 * centre, 0, 1)
        return np.stack([tone, tone * 0.97, tone * 0.98], -1), normal_from_height(0.3 * sw + 0.9 * flower, 2.0)
    if kind == "capiz":  # Perlas: a capiz window: an 8 x 8 lattice of square shell panes, each softly pearly with a gentle glow in the middle
        cells = 8
        s = n // cells
        ci, cj = y // s, x // s
        fy, fx = (y % s) / s - 0.5, (x % s) / s - 0.5
        edge = np.maximum(np.abs(fy), np.abs(fx))
        frame = edge > 0.455
        sw = fnoise(n, 3.0, 3)  # very smooth swirl, so the panes read as shell, not stone
        glow = 1 - (fx * fx + fy * fy) * 1.4
        lip = _smooth(0.40, 0.455, edge)  # a slightly darker rim where the shell meets the frame
        pane = 0.84 + 0.06 * glow + 0.025 * np.sin(sw * 7 + (ci * 3 + cj * 5)) + 0.02 * (((ci * 7 + cj * 3) % 5) / 4.0 - 0.5) - 0.06 * lip
        tone = np.where(frame, 0.56, pane)
        h = np.where(frame, 1.0, 0.45 - 0.1 * lip)
        return np.stack([tone + 0.02 * np.sin(sw * 8) * ~frame, tone, tone + 0.025 * np.sin(sw * 8 + 4.2) * ~frame], -1), normal_from_height(h, 4.0)
    if kind == "dragonscale":  # Bakunawa: overlapping serpent scales, rows offset by half; each lower row lies over the one above (scallops)
        rows = 16
        h = n / rows  # 32 px between rows
        cw = n / 8  # 64 px between scale centres in a row
        R = cw * 0.62
        dmap = np.full((n, n), 9.0)
        dym = np.zeros((n, n))
        base_r = np.floor(y / h)
        for off in range(-2, 3):  # later (lower) rows paint over earlier ones, like real scales
            ri = base_r + off
            par = ri % 2
            cx = (np.round(x / cw - 0.5 * par) + 0.5 * par) * cw
            dx = _wrap(x - cx, n)
            dy = y - ri * h
            d = np.sqrt(dx * dx + dy * dy) / R
            inside = d < 1
            dmap = np.where(inside, d, dmap)
            dym = np.where(inside, dy / R, dym)
        body = np.clip(1 - dmap, 0, 1)
        rim = _smooth(0.82, 0.98, dmap)
        hi = np.exp(-(((dym - 0.35) / 0.25) ** 2)) * body  # a sheen on the exposed lower half of each scale
        tone = 0.40 + 0.30 * body ** 0.5 + 0.18 * hi - 0.28 * rim + 0.03 * (fnoise(n, 1.0, 1) - 0.5)
        hgt = body ** 0.5 - 0.4 * rim
        return np.stack([tone, tone * 0.97, tone * 0.97], -1), normal_from_height(hgt, 5.0)
    raise ValueError(kind)


def make(kind):
    if kind in _cache:
        return _cache[kind]
    if kind == "plaster":  # warm off-white stucco: soft mottling + fine grain (Studio tints it per building)
        n = 1024
        m = fnoise(n, 2.4, 3)
        g = fnoise(n, 0.9, 1)
        h = 0.65 * m + 0.35 * g
        base = 0.9 + 0.08 * (m - 0.5) + 0.04 * (g - 0.5)
        stain = np.clip((fnoise(n, 3.0, 2) - 0.62) * 2.2, 0, 1)
        col = np.stack([base - 0.05 * stain, base - 0.06 * stain, base - 0.08 * stain], -1)
        nor = normal_from_height(h, 2.2)
    elif kind == "stone":  # cream ashlar blocks with grout (4 courses per 8 studs)
        n = 1024
        mask, vals = blocks(n, 4, 2, 1.2)
        grain = fnoise(n, 1.2, 1)
        m = fnoise(n, 2.2, 3)
        tone = 0.84 + 0.08 * (vals[..., None] - 0.5) + 0.06 * (grain[..., None] - 0.5) + 0.04 * (m[..., None] - 0.5)
        col = tone * np.array([1.0, 0.95, 0.85]) * (0.62 + 0.38 * mask[..., None])
        h = mask * 0.8 + 0.2 * grain
        nor = normal_from_height(h, 5.0)
    elif kind == "limestone":  # smooth carved trim: very fine grain
        n = 512
        g = fnoise(n, 1.1, 1)
        m = fnoise(n, 2.4, 2)
        tone = 0.95 + 0.04 * (g - 0.5) + 0.03 * (m - 0.5)
        col = np.stack([tone, tone * 0.975, tone * 0.93], -1)
        nor = normal_from_height(0.6 * g + 0.4 * m, 1.2)
    elif kind == "clay":  # terracotta with per-tile variation and sun fading
        n = 512
        mask, vals = blocks(n, 9, 9, 0.6, offset=True)
        m = fnoise(n, 2.2, 2)
        g = fnoise(n, 1.0, 1)
        v = vals[..., None]
        col = np.array([0.80, 0.40, 0.25]) * (0.82 + 0.25 * (v - 0.5) + 0.12 * (m[..., None] - 0.5)) + 0.05 * (g[..., None] - 0.5)
        col = col * (0.8 + 0.2 * mask[..., None])
        nor = normal_from_height(mask * 0.5 + 0.5 * g, 2.0)
    elif kind == "wood":  # painted-oak planks with grain
        n = 512
        x = np.arange(n)[None, :] / n
        y = np.arange(n)[:, None] / n
        warp = fnoise(n, 2.0, 2)
        grain = 0.5 + 0.5 * np.sin((x * 60 + warp * 6) * np.pi)
        plank = np.clip(np.abs(((y * 8) % 1) - 0.5) * 2 * 30 - 28.5, 0, 1)
        tone = 0.75 + 0.18 * grain + 0.07 * (fnoise(n, 1.0, 1) - 0.5)
        col = np.stack([tone * 0.62, tone * 0.43, tone * 0.27], -1) * (1 - 0.35 * plank[..., None])
        nor = normal_from_height(grain * 0.4 + plank * 0.6, 2.5)
    elif kind == "woodgrain":  # NEUTRAL light grain for Studio to tint (trim, shutters, awnings): wavy streaks + fine pores
        n = 512
        x = np.arange(n)[None, :] / n
        y = np.arange(n)[:, None] / n
        warp = fnoise(n, 2.0, 2)
        grain = 0.5 + 0.5 * np.sin((x * 46 + warp * 7 + y * 2) * np.pi * 2)
        pores = fnoise(n, 0.8, 1)
        tone = 0.86 + 0.10 * (grain - 0.5) + 0.05 * (pores - 0.5)
        col = np.stack([tone, tone, tone], -1)
        nor = normal_from_height(grain * 0.5 + pores * 0.5, 1.6)
    elif kind == "shingle":  # NEUTRAL roof shingles (rows of tiles, a little variation) so the roof colour can be set by tint
        n = 512
        mask, vals = blocks(n, 12, 12, 0.7, offset=True)
        m = fnoise(n, 2.2, 2)
        v = vals[..., None]
        tone = (0.80 + 0.14 * (v - 0.5) + 0.08 * (m[..., None] - 0.5)) * (0.62 + 0.38 * mask[..., None])
        col = np.concatenate([tone, tone, tone], -1)
        nor = normal_from_height(mask * 0.6 + 0.4 * m, 2.6)
    elif kind == "pearl":  # NEUTRAL capiz / mother-of-pearl: near white with a soft iridescent swirl (a faint pink / teal drift)
        n = 512
        sw = fnoise(n, 2.6, 2)
        fine = fnoise(n, 1.2, 1)
        base = 0.93 + 0.04 * (fine - 0.5)
        col = np.stack([base + 0.030 * np.sin(sw * 9), base + 0.012 * np.sin(sw * 9 + 2.1), base + 0.034 * np.sin(sw * 9 + 4.2)], -1)
        nor = normal_from_height(0.6 * sw + 0.4 * fine, 1.2)
    elif kind == "velvet":  # NEUTRAL velvet: very fine pile with a soft sheen blotch
        n = 512
        pile = fnoise(n, 0.5, 1)
        sheen = fnoise(n, 3.0, 2)
        tone = 0.74 + 0.16 * (pile - 0.5) + 0.10 * (sheen - 0.5)
        col = np.stack([tone, tone, tone], -1)
        nor = normal_from_height(pile, 0.9)
    elif kind == "brass":  # NEUTRAL brushed metal: long horizontal streaks
        n = 512
        w = rng.standard_normal((n, n))
        f = np.fft.fftfreq(n) * n
        amp = 1.0 / np.maximum(np.abs(f[None, :]), 1.0) ** 0.1 / np.maximum(np.abs(f[:, None]), 1.0) ** 0.9
        amp[0, 0] = 0
        streak = np.real(np.fft.ifft2(np.fft.fft2(w) * amp))
        streak = (streak - streak.min()) / (streak.max() - streak.min())
        tone = 0.80 + 0.18 * (streak - 0.5) + 0.04 * (fnoise(n, 2.5, 2) - 0.5)
        col = np.stack([tone, tone * 0.99, tone * 0.96], -1)
        nor = normal_from_height(streak, 0.8)
    elif kind == "goldleaf":  # NEUTRAL gold leaf: irregular foil flakes of slightly different brightness with hairline edges
        n = 512
        mask, vals = blocks(n, 7, 7, 0.35, offset=True)
        warp = fnoise(n, 2.2, 2)
        v = vals[..., None]
        tone = (0.82 + 0.16 * (v - 0.5) + 0.08 * (warp[..., None] - 0.5)) * (0.78 + 0.22 * mask[..., None])
        col = np.concatenate([tone, tone * 0.99, tone * 0.94], -1)
        nor = normal_from_height(mask * 0.5 + 0.5 * warp, 1.4)
    elif kind == "marblewall":  # NEUTRAL veined white marble
        n = 512
        x = np.arange(n)[None, :] / n
        y = np.arange(n)[:, None] / n
        warp = fnoise(n, 2.2, 2)
        veins = np.abs(np.sin((x * 2 + y * 3 + warp * 3.0) * np.pi)) ** 0.18
        vein2 = np.abs(np.sin((x * 5 - y * 2 + warp * 2.0) * np.pi)) ** 0.4
        tone = 0.96 - 0.16 * (1 - veins) - 0.05 * (1 - vein2) + 0.02 * (fnoise(n, 1.0, 1) - 0.5)
        col = np.stack([tone, tone, tone], -1)
        nor = normal_from_height(0.3 * veins, 0.6)
    elif kind == "whitewash":  # NEUTRAL lime wash: horizontal brush streaks over soft mottling, fine pits and a few hairline cracks (Beach House walls)
        n = 512
        wrng = np.random.default_rng(7)
        rows = wrng.random(n)
        rows = np.convolve(np.r_[rows[-6:], rows, rows[:6]], np.ones(13) / 13, "valid")  # smooth, wrapped so it tiles
        streak = rows[:, None] * np.ones((1, n))
        m = fnoise(n, 2.0, 2)
        pits = fnoise(n, 0.7, 1)
        sn = (streak - streak.min()) / (np.ptp(streak) + 1e-6)
        h = 0.4 * m + 0.4 * sn + 0.2 * pits
        base = 0.89 + 0.05 * (m - 0.5) + 0.12 * (sn - 0.5) + 0.05 * (pits - 0.5)
        crack = np.clip((fnoise(n, 2.8, 3) - 0.72) * 3.0, 0, 1)
        col = np.stack([base - 0.03 * crack, base - 0.035 * crack, base - 0.05 * crack], -1)
        nor = normal_from_height(h, 3.2)
    elif kind == "banig":  # NEUTRAL woven mat (banig / rattan): 8 x 8 plain weave of rounded straw strips, slightly different tone per strip
        n = 512
        cells = 8
        s = n // cells
        y = np.arange(n)[:, None]
        x = np.arange(n)[None, :]
        ci, cj = y // s, x // s
        fy, fx = (y % s) / s, (x % s) / s
        over_h = ((ci + cj) % 2 == 0)
        ph = np.sin(np.pi * fy) ** 0.6
        pv = np.sin(np.pi * fx) ** 0.6
        h = np.where(over_h, 0.6 + 0.4 * ph, 0.6 + 0.4 * pv)
        tone = 0.80 + 0.14 * (((ci * 7 + cj * 3) % 5) / 4.0) + 0.04 * (fnoise(n, 0.8, 1) - 0.5)
        edge = np.where(over_h, ph, pv)
        shade = 0.45 + 0.55 * edge  # dark gaps between the strips
        v = tone * shade
        col = np.stack([v, v * 0.97, v * 0.90], -1)
        nor = normal_from_height(h, 4.0)
    elif kind == "arcadegrid":  # NEUTRAL arcade wall: a bright 8 x 8 grid of thin lines over a calm panel, faint CRT scanlines and a soft vignette per cell
        n = 512
        y = np.arange(n)[:, None]
        x = np.arange(n)[None, :]
        cell = n // 8
        gy, gx = (y % cell), (x % cell)
        line = np.maximum((gy < 3).astype(float) + np.zeros((1, n)), (gx < 3).astype(float) + np.zeros((n, 1)))
        line = np.clip(line, 0, 1)
        scan = 0.93 + 0.07 * ((y % 4) < 2) + np.zeros((1, n))
        cy, cx = (gy / cell - 0.5), (gx / cell - 0.5)
        vig = 1.0 - 0.28 * np.clip((cy ** 2 + cx ** 2) * 3.2, 0, 1)
        base = (0.62 + 0.04 * (fnoise(n, 1.0, 2) - 0.5)) * scan * vig
        v = np.where(line > 0, 1.0, base)
        col = np.stack([v, v, v], -1)
        h = 0.5 + 0.5 * line + np.zeros((n, n))
        nor = normal_from_height(h, 1.6)
    elif kind == "logwall":  # NEUTRAL log-cabin wall: 8 horizontal logs per tile, round shading, grain along the log, dark chinking between them
        n = 512
        rows = 8
        rs = n // rows
        y = np.arange(n)[:, None]
        x = np.arange(n)[None, :]
        ri = y // rs
        fy = (y % rs) / rs
        prof = np.sin(np.pi * fy) ** 0.55
        grain = fnoise(n, 1.4, 6)
        streak = np.sin((x / n * 6 + ri * 1.7 + grain * 3.0) * np.pi * 2)
        tone = 0.74 + 0.1 * ((ri * 5 % 3) / 2.0) + 0.06 * streak + 0.06 * (fnoise(n, 1.0, 3) - 0.5)
        knot = np.exp(-(((x - (ri * 97 % n)) / 18.0) ** 2 + ((fy - 0.5) / 0.18) ** 2)) * 0.18
        v = np.clip(tone * (0.5 + 0.5 * prof) - knot, 0, 1)
        col = np.stack([v, v * 0.96, v * 0.9], -1)
        h = 0.3 + 0.7 * prof + 0.03 * streak
        nor = normal_from_height(h, 3.4)
    elif kind == "walnut":  # NEUTRAL furniture walnut for small props (reveal case, bench): long flowing grain, cathedral figure, dark pore streaks, gentle relief
        n = 1024
        x = np.arange(n)[None, :] / n
        y = np.arange(n)[:, None] / n
        warp = fnoise(n, 2.6, 2)
        fine = fnoise(n, 1.0, 1)
        rings = 0.5 + 0.5 * np.sin((y * 9 + warp * 2.2 + 0.25 * np.sin(x * np.pi * 2 * 2)) * np.pi * 2)
        figure = rings ** 2.2
        streak = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * (1.0 / np.maximum(np.abs(np.fft.fftfreq(n) * n)[None, :], 1.0) ** 1.4 / np.maximum(np.abs(np.fft.fftfreq(n) * n)[:, None], 1.0) ** 0.15)))
        streak = (streak - streak.min()) / (streak.max() - streak.min())
        fx, fy = np.abs(np.fft.fftfreq(n) * n)[None, :], np.abs(np.fft.fftfreq(n) * n)[:, None]
        dash = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * (1.0 / np.maximum(fx, 1.0) ** 0.9 / np.maximum(fy, 1.0) ** 0.05)))  # pores = thin dashes along the grain
        dash = (dash - dash.min()) / (dash.max() - dash.min())
        pores = np.clip((dash - 0.62) * 5, 0, 1)
        tone = 0.80 - 0.22 * figure + 0.10 * (streak - 0.5) - 0.12 * pores + 0.04 * (fine - 0.5)
        col = np.stack([tone, tone, tone], -1)
        nor = normal_from_height(0.35 * figure + 0.25 * streak - 0.25 * pores, 0.35)
    elif kind == "marble":  # cream/sand marble floor tiles, 2 x 2 studs, with veins
        n = 1024
        mask, vals = blocks(n, 4, 4, 0.5, offset=False)
        y = np.arange(n)[:, None] / n
        x = np.arange(n)[None, :] / n
        cheq = ((np.floor(y * 4) + np.floor(x * 4)) % 2)
        veins = np.abs(np.sin((x * 3 + y * 2 + fnoise(n, 2.0, 2) * 2.5) * np.pi * 2)) ** 0.25
        tone = 0.9 - 0.12 * cheq - 0.1 * (1 - veins) * 0.6
        col = np.stack([tone, tone * 0.95, tone * 0.86], -1) * (0.7 + 0.3 * mask[..., None])
        nor = normal_from_height(mask, 3.0)
    elif kind == "slate":  # NEUTRAL dark cleft stone (Runic Antique skins): layered cleavage bands, chisel pits, a few hairline cracks
        n = 512
        y = np.arange(n)[:, None] / n
        warp = fnoise(n, 2.0, 2)
        bands = 0.5 + 0.5 * np.sin((y * 9 + warp * 1.6) * np.pi * 2)
        pits = np.clip((fnoise(n, 0.6, 1) - 0.72) * 4, 0, 1)
        crack = np.clip(1 - np.abs(fnoise(n, 2.6, 3) - 0.5) * 60, 0, 1)
        h = 0.45 * bands + 0.35 * warp - 0.3 * pits - 0.5 * crack
        tone = 0.78 + 0.12 * (bands - 0.5) + 0.1 * (warp - 0.5) - 0.18 * pits - 0.3 * crack
        col = np.stack([tone * 0.98, tone * 0.97, tone], -1)
        nor = normal_from_height(h, 2.4)
    elif kind == "starfield":  # NEUTRAL night sky (Cosmic Harmony): soft cloud mottling; tinted() adds the stars on top
        n = 512
        cloud = fnoise(n, 2.6, 2)
        tone = 0.55 + 0.6 * cloud ** 1.6
        col = np.stack([tone, tone, tone], -1)
        nor = normal_from_height(cloud * 0.2, 0.3)
    elif kind in SET_FINISHES:  # skin-set theme walls (2026-12-05): see set_finish()
        col, nor = set_finish(kind)
    else:
        raise ValueError(kind)
    _raw[kind] = (col, nor)
    out = (to_image(f"T_{kind}_color", col), to_image(f"T_{kind}_normal", nor, non_color=True))
    _cache[kind] = out
    return out


ROUGH = {"plaster": 0.9, "stone": 0.85, "limestone": 0.6, "clay": 0.8, "wood": 0.7, "marble": 0.35, "woodgrain": 0.7, "shingle": 0.85, "pearl": 0.3, "velvet": 0.95, "brass": 0.35, "goldleaf": 0.3, "marblewall": 0.25, "whitewash": 0.9, "banig": 0.8, "arcadegrid": 0.35, "logwall": 0.85, "slate": 0.85, "starfield": 0.3, "walnut": 0.4,
         "gildedpanel": 0.4, "celestialstar": 0.3, "machucatile": 0.6, "runestone": 0.85, "hullplanks": 0.75, "nebula": 0.35, "sakura": 0.35, "capiz": 0.25, "dragonscale": 0.4}


def apply(obj, kind, name=None, tint=None):
    """Give obj one textured material (its UVs must already be set, e.g. with uv_box)."""
    col, nor = make(kind)
    mat = bpy.data.materials.new(name or f"M_{kind}")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tc = nt.nodes.new("ShaderNodeTexImage")
    tc.image = col
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = nor
    nm = nt.nodes.new("ShaderNodeNormalMap")
    if tint:  # multiply by a constant colour: the glTF exporter writes it as baseColorFactor
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs[7].default_value = (tint[0], tint[1], tint[2], 1.0)
        nt.links.new(tc.outputs["Color"], mix.inputs[6])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    else:
        nt.links.new(tc.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = ROUGH[kind]
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return mat


_tinted = {}


def tinted(kind, hexstr):
    """A colour map with the tint baked into the pixels (Import 3D keeps images but not the multiply), shared per (kind, colour).
    Studio's SurfaceAppearance then shows the real colour without any per-part tinting."""
    key = (kind, hexstr)
    if key in _tinted:
        return _tinted[key]
    make(kind)
    col, _ = _raw[kind]
    r, g, b = (int(hexstr[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    out = col * np.array([r, g, b])[None, None, :]
    if kind == "starfield":  # stars stay white whatever the sky colour
        srng = np.random.default_rng(int(hexstr, 16) % 9973)
        n = out.shape[0]
        stars = np.zeros((n, n))
        idx = srng.integers(0, n, (int(n * n * 0.0025), 2))
        stars[idx[:, 0], idx[:, 1]] = srng.random(len(idx)) ** 3 * 0.9 + 0.1
        glow = stars + 0.5 * (np.roll(stars, 1, 0) + np.roll(stars, -1, 0) + np.roll(stars, 1, 1) + np.roll(stars, -1, 1))
        out = out + np.clip(glow, 0, 1)[..., None]
    img = to_image(f"T_{kind}_{hexstr}", out)
    _tinted[key] = img
    return img


def apply_tinted(obj, kind, hexstr, name=None, roughness=None, metallic=0.0):
    """Like apply(), but the colour map is a tinted copy (see tinted()); the normal map is shared per kind."""
    col = tinted(kind, hexstr)
    _, nor = make(kind)
    mat = bpy.data.materials.new(name or f"M_{kind}_{hexstr}")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tc = nt.nodes.new("ShaderNodeTexImage")
    tc.image = col
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = nor
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tc.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = ROUGH[kind] if roughness is None else roughness
    bsdf.inputs["Metallic"].default_value = metallic
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return mat
