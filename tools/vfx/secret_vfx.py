"""Secret-tier VFX textures (2026-12-04, Ace + Claude): our own art for the Perlas ng Silangan / Bakunawa Eclipse effects and the
SECRET reveal. Pure numpy + Pillow, white on transparent (ParticleEmitter / Beam / ImageLabel colours tint them), except where noted.

Run:  py tools/vfx/secret_vfx.py      -> assets/vfx/secret/*.png
Then upload them (Studio MCP upload_image or Asset Manager) and put the ids in src/Client/SecretFx.luau (TEX).
"""
import os

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "vfx", "secret")
rng = np.random.default_rng(7)


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    return (x + 0.5) / w * 2 - 1, (y + 0.5) / h * 2 - 1  # -1..1, y down


def save(name, alpha, rgb=None):
    alpha = np.clip(alpha, 0, 1)
    h, w = alpha.shape
    img = np.zeros((h, w, 4), np.float32)
    img[..., :3] = 1.0 if rgb is None else np.clip(rgb, 0, 1)
    img[..., 3] = alpha
    Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"))
    print("wrote", name)


def smooth_noise(w, h, cells, octaves=4, seed=0, tile=True):
    """Fractal value noise, tileable."""
    r = np.random.default_rng(seed)
    total = np.zeros((h, w), np.float32)
    amp, norm = 1.0, 0.0
    for o in range(octaves):
        n = cells * (2 ** o)
        g = r.random((n, n)).astype(np.float32)
        ys = np.linspace(0, n, h, endpoint=False)
        xs = np.linspace(0, n, w, endpoint=False)
        y0, x0 = np.floor(ys).astype(int), np.floor(xs).astype(int)
        fy, fx = ys - y0, xs - x0
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        y1, x1 = (y0 + 1) % n, (x0 + 1) % n
        a = g[y0][:, x0]
        b = g[y0][:, x1]
        c_ = g[y1][:, x0]
        d = g[y1][:, x1]
        top = a + (b - a) * fx[None, :]
        bot = c_ + (d - c_) * fx[None, :]
        total += (top + (bot - top) * fy[:, None]) * amp
        norm += amp
        amp *= 0.5
    return total / norm


def ember():
    x, y = grid(128, 128)
    # a teardrop: wider at the bottom, a tail upward (particles fly up)
    yy = y + 0.15
    wdt = 0.28 + 0.22 * np.clip((yy + 1) / 2, 0, 1)
    d = np.sqrt((x / wdt) ** 2 + (yy / 0.85) ** 2)
    core = np.exp(-(d ** 2) * 6)
    halo = np.exp(-(d ** 2) * 1.6) * 0.45
    save("ember", core + halo)


def bubble():
    x, y = grid(128, 128)
    r = np.sqrt(x * x + y * y)
    rim = np.exp(-((r - 0.82) / 0.07) ** 2)
    fill = np.where(r < 0.82, 0.07 + 0.12 * r, 0)
    ang = np.arctan2(y, x)
    hi = np.exp(-((r - 0.6) / 0.09) ** 2) * np.exp(-((ang + 2.3) / 0.45) ** 2)  # highlight arc top-left
    dot = np.exp(-(((x - 0.3) ** 2 + (y - 0.38) ** 2) / 0.006)) * 0.8
    save("bubble", rim * 0.85 + fill + hi + dot)


def ray():
    x, y = grid(128, 256)
    prof = np.exp(-(x / 0.42) ** 2)
    streaks = np.zeros_like(x)
    for cx, wd, a in ((-0.35, 0.05, 0.5), (-0.1, 0.03, 0.8), (0.18, 0.06, 0.6), (0.4, 0.025, 0.5)):
        streaks += a * np.exp(-((x - cx) / wd) ** 2)
    fade = np.clip((y + 1) / 0.5, 0, 1) * np.clip((1 - y) / 0.25, 0, 1)  # soft at both ends
    n = smooth_noise(128, 256, 3, 3, seed=3)
    save("ray", (prof * 0.55 + streaks * prof * 0.6) * fade * (0.7 + 0.5 * n))


def glint():
    x, y = grid(128, 128)
    r = np.sqrt(x * x + y * y) + 1e-6
    spike = np.exp(-np.abs(y) / 0.018) * np.exp(-np.abs(x) * 2.2) + np.exp(-np.abs(x) / 0.018) * np.exp(-np.abs(y) * 2.2)
    u, v = (x + y) / 1.414, (x - y) / 1.414
    diag = (np.exp(-np.abs(v) / 0.014) * np.exp(-np.abs(u) * 5) + np.exp(-np.abs(u) / 0.014) * np.exp(-np.abs(v) * 5)) * 0.5
    halo = np.exp(-(r / 0.22) ** 2) * 0.9 + np.exp(-(r / 0.5) ** 2) * 0.18
    save("glint", spike + diag + halo)


def scale_ribbon():
    """Tileable along X: overlapping dragon scales, bright rims, the edges fade (for the spirit serpent Beam)."""
    w, h = 256, 128
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    sx, sy = 32.0, 32.0
    best = np.full((h, w), 9.0, np.float32)
    rim = np.zeros((h, w), np.float32)
    for row in range(-1, int(h / sy) + 2):
        for col in range(-1, int(w / sx) + 2):
            cx = col * sx + (sx / 2 if row % 2 else 0)
            cy = row * sy * 0.8
            dx = ((x - cx + w / 2) % w) - w / 2
            d = np.sqrt(dx ** 2 + ((y - cy) * 1.15) ** 2) / (sx * 0.62)
            below = (y - cy) > -sy * 0.15
            mask = below & (d < best)
            best = np.where(mask, d, best)
    rim = np.exp(-((best - 0.95) / 0.09) ** 2)
    body = np.clip(1.0 - best, 0, 1) * 0.35 + 0.18
    yy = (y + 0.5) / h * 2 - 1
    edge = np.exp(-(yy / 0.62) ** 4)
    save("scale_ribbon", (body + rim * 0.9) * edge)


def smoke():
    x, y = grid(128, 128)
    n = smooth_noise(128, 128, 4, 5, seed=11)
    r = np.sqrt(x * x + y * y)
    mask = np.clip(1 - r, 0, 1) ** 1.4
    save("smoke", np.clip((n - 0.35) * 2.2, 0, 1) * mask)


def corona():
    x, y = grid(256, 256)
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)
    n = smooth_noise(256, 256, 6, 3, seed=5)
    rays = 0.55 + 0.45 * np.sin(ang * 18 + n * 4) * np.sin(ang * 7 - n * 3)
    ring = np.exp(-((r - 0.48) / 0.035) ** 2)
    flare = np.exp(-np.clip(r - 0.48, 0, None) / 0.16) * (r > 0.46) * rays
    inner = np.where(r < 0.46, 0, 1)
    save("corona", (ring + flare * 0.9) * inner)


def caustics():
    """Tileable water-light network for the floor under a Perlas piece."""
    w = 256
    acc = np.zeros((w, w), np.float32)
    for seed, cells in ((21, 5), (22, 7)):
        n = smooth_noise(w, w, cells, 3, seed=seed)
        acc += np.exp(-((n - 0.5) / 0.028) ** 2)
    save("caustics", np.clip(acc, 0, 1) * 0.9)


def sunburst():
    x, y = grid(512, 512)
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)
    rays = (np.cos(ang * 24) * 0.5 + 0.5) ** 6
    fall = np.exp(-(r / 0.75) ** 2)
    save("sunburst", rays * fall * 0.85 + np.exp(-(r / 0.18) ** 2) * 0.5)


def capiz():
    """Perlas floor (2026-12-04, Ace: the sea caustics looked generic): a capiz-shell window inlay seen from above, the Filipino
    classic. A diamond lattice of pearly panes (each pane brighter in the middle, with a faint shell grain), thin lattice bars,
    inside an oval with a scalloped shell rim. White on transparent; the game tints it with a slowly shifting pearl gradient."""
    w = 512
    x, y = grid(w, w)
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)
    # diamond lattice: rotate 45 degrees, square cells
    u, v = (x + y) / 1.414, (x - y) / 1.414
    cells = 7.0
    fu, fv = (u * cells) % 1.0, (v * cells) % 1.0
    du, dv = np.minimum(fu, 1 - fu), np.minimum(fv, 1 - fv)
    edge = np.minimum(du, dv)  # 0 at a bar, 0.5 in a pane's middle
    bar = np.exp(-(edge / 0.035) ** 2)
    flat = np.clip(edge / 0.1, 0, 1)  # flat frosted pane, a soft step down to the bar
    grain = smooth_noise(w, w, 22, 4, seed=31)
    swirl = 0.5 + 0.5 * np.sin((u * cells * 3.1 + v * cells * 1.7) + grain * 6)  # the shell's own wavy grain
    pane = (0.3 + 0.16 * flat) * (0.82 + 0.18 * swirl) * (0.85 + 0.3 * grain)
    inside = np.clip((0.78 - r) / 0.06, 0, 1)
    # scalloped rim: 28 shell bumps round the oval, with ribs
    scallop_r = 0.84 + 0.03 * np.abs(np.cos(ang * 14))  # rounded shell bumps, not spikes
    rim = np.exp(-((r - scallop_r) / 0.012) ** 2) * 0.7
    ribs = np.clip((scallop_r - r) / 0.06, 0, 1) * np.clip((r - 0.79) / 0.02, 0, 1) * (0.25 + 0.2 * np.cos(ang * 84))
    inner_line = np.exp(-((r - 0.78) / 0.012) ** 2) * 0.9
    centre = np.exp(-(r / 0.16) ** 2) * 0.35  # a pearl of light in the middle
    a = (pane * (1 - bar) + bar * 0.08) * inside * 0.75 + rim * 0.9 + ribs + inner_line + centre
    save("capiz", np.clip(a, 0, 1))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for f in (ember, bubble, ray, glint, scale_ribbon, smoke, corona, caustics, sunburst, capiz):
        f()
