"""Dusty Finds: draws the flat cartoon "Depot" icon for the Travel window (Sean, 2026-11-29: match the other icons, not 3D).

Same look as the Figma multicolour icons (Home, Museum, Jeepney, Tricycle): flat fills, a thick dark-brown ink outline, no
shading. Drawn with numpy shapes (convex polygons, circles) at 2x and scaled down for smooth edges, saved as a transparent
512 px PNG. Every shape is drawn twice: first grown by the outline width in ink, then its fill on top, so later shapes overlap
earlier ones like a sticker drawing.

Run:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/depot_icon.py
Out: assets/ui/icons/depot.png (upload it, then set UiSkin.ART.Depot to its id)
"""

import os

import bpy
import numpy as np

SIZE = 512
SS = 2  # supersampling
N = SIZE * SS
INK = (0x2B, 0x1A, 0x12)
W = 11  # outline width at 512 px

ys, xs = np.mgrid[0:N, 0:N].astype(np.float32) / SS + 0.5 / SS  # pixel centres in 512-px units
canvas = np.zeros((N, N, 4), dtype=np.float32)


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def poly_mask(points, grow=0.0):
    """Convex polygon (clockwise or not), grown outward by `grow` (exact miter offset of every edge)."""
    pts = np.array(points, dtype=np.float32)
    cx, cy = pts.mean(axis=0)
    mask = np.ones((N, N), dtype=bool)
    for i in range(len(pts)):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % len(pts)]
        nx, ny = y2 - y1, -(x2 - x1)
        length = (nx * nx + ny * ny) ** 0.5
        nx, ny = nx / length, ny / length
        if (cx - x1) * nx + (cy - y1) * ny > 0:  # make the normal point outward
            nx, ny = -nx, -ny
        mask &= (xs - x1) * nx + (ys - y1) * ny <= grow
    return mask


def rect(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def circle_mask(cx, cy, r, grow=0.0):
    return (xs - cx) ** 2 + (ys - cy) ** 2 <= (r + grow) ** 2


def paint(mask, color):
    canvas[mask, 0] = color[0] / 255
    canvas[mask, 1] = color[1] / 255
    canvas[mask, 2] = color[2] / 255
    canvas[mask, 3] = 1.0


def shape(kind, args, color, outline=True):
    make = poly_mask if kind == "poly" else circle_mask
    if outline:
        paint(make(*args, grow=W), INK)
    paint(make(*args), hexc(color))


def arch(x0, x1, y_top, y_bottom, color):
    """A door / window: a rectangle with a half circle on top."""
    r = (x1 - x0) / 2
    cx = (x0 + x1) / 2
    paint(poly_mask(rect(x0, y_top, x1, y_bottom), grow=W) | circle_mask(cx, y_top, r, grow=W), INK)
    paint(poly_mask(rect(x0, y_top, x1, y_bottom)) | circle_mask(cx, y_top, r), hexc(color))


# ===== the Depot, front view =====
ORANGE, ORANGE_DARK = "#E8743B", "#C4552A"
GOLD, CREAM, STONE = "#F6C85A", "#FFF1D2", "#D9C9AE"
GLASS, DOOR, RED = "#6FB6DE", "#6B3A1E", "#C8323A"

shape("poly", [rect(58, 410, 454, 446)], STONE)  # the steps
shape("poly", [rect(84, 232, 428, 414)], GOLD)  # the hall
shape("poly", [[(56, 240), (456, 240), (392, 160), (120, 160)]], ORANGE)  # the long tiled roof
for x in (150, 362):  # side windows
    arch(x - 26, x + 26, 300, 366, GLASS)
shape("poly", [rect(188, 132, 324, 300)], CREAM)  # the clock tower
shape("poly", [[(176, 140), (336, 140), (256, 70)]], ORANGE_DARK)  # its pointed roof
shape("circle", [256, 196, 40], "#FFFFFF")  # the clock face
paint(poly_mask(rect(252, 166, 260, 198)), INK)  # hour hand
paint(poly_mask(rect(254, 192, 284, 200)), INK)  # minute hand
paint(circle_mask(256, 196, 7), INK)
shape("poly", [rect(198, 262, 314, 290)], RED)  # the sign band
for x in (218, 238, 256, 274, 294):  # "DEPOT" letters, as gold dots
    paint(circle_mask(x, 276, 4.5), hexc(GOLD))
arch(222, 290, 340, 414, DOOR)  # the front door
paint(poly_mask(rect(253, 312, 259, 414)), INK)  # its middle line

# ===== scale down (average the 2x2 blocks) and save =====
img = canvas.reshape(SIZE, SS, SIZE, SS, 4).mean(axis=(1, 3))
rgb_premult = img[..., :3] * img[..., 3:4]
alpha = img[..., 3:4]
img[..., :3] = np.where(alpha > 0, rgb_premult / np.maximum(alpha, 1e-6), 0)
img = np.flipud(img)  # Blender images start at the bottom row

out_dir = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "icons")
os.makedirs(out_dir, exist_ok=True)
path = os.path.abspath(os.path.join(out_dir, "depot.png"))
image = bpy.data.images.new("depot_icon", SIZE, SIZE, alpha=True)
image.pixels = img.astype(np.float32).ravel().tolist()
image.filepath_raw = path
image.file_format = "PNG"
image.save()
print("saved", path)
