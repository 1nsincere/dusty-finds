"""Dusty Finds: shelf, pedestal and cashier skins (Blender 5.x, headless). Built from Sean's design sheets (assets/skin-designs).

Run:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/skins.py
Env:
  DF_SKINS        comma list of skin ids to build (default: all)
  DF_PREVIEW_DIR  where preview PNGs go (default assets/previews/skins)
  DF_EXPORT=1     also export assets/models/Skins.glb (the selected skins)
  DF_EXPORT_PATH  export to this .glb instead (so a theme pack does not overwrite Skins.glb)
  DF_KEEP=path    save the built scene as a .blend (to open and tweak by hand)

Rules (docs/10, Studio contract): 1 Blender unit = 1 stud. Origin = bottom centre, front faces -Y, Z up.
  Shelf    11.2 (X) x 4.2 (Y) x 4.2 (Z)      Pedestal 2.8 x 2.8 x 4.2
  Cashier  8.04 x 2.51, counter top at 3.13, register to 4.2 (scaled in game to each shop's counter)
  The top is flat at exactly Z = 4.2 (items sit there); nothing sticks out more than 0.15 past the footprint.
One object per material per skin, named <SkinId>_<Part>: Body / Dark / Brass / Trim / Glow ... (Glow -> Neon in Roblox).
"""

import math
import os
import sys

import bmesh
import bpy

sys.path.insert(0, os.path.dirname(__file__))
import common as c  # noqa: E402
import textures as tx  # noqa: E402

TOP = 4.2

# Textured parts (2026-12-04, the Legendary / Relic / Mythic texture pass): skin set -> part -> (texture kind, baked colour).
# The colour is baked into the image (textures.tinted), Import 3D turns each into a SurfaceAppearance. Neon / Glass parts,
# metal parts (Gold / Brass: a colour map alone is not metallic in Roblox, the Metal material reads better) and parts the
# game recolours at run time (Cosmic Nebula / NebulaCore) stay plain. DF_NO_TEX=1 builds without textures.
SET_TEXTURES = {
    "Gilded": {"Wood": ("woodgrain", "7A4A2A"), "WoodDark": ("woodgrain", "4A2C18"),
               "Marble": ("marblewall", "FFFBF2"), "Velvet": ("velvet", "8E2445")},
    "Runic": {"Body": ("slate", "7A7488"), "Dark": ("slate", "4B4458"),
              "Wood": ("woodgrain", "6E5642")},
    "Celestial": {"Marble": ("marblewall", "FFFBF2"), "Teal": ("marblewall", "2A8F8C")},
    "Cosmic": {"Space": ("starfield", "1C2358"), "Violet": ("starfield", "47307E"), "Void": ("starfield", "0C0E2A")},
    "Sakura": {"Marble": ("marblewall", "FFE8EF"), "Pink": ("pearl", "F7A8C8"), "Soft": ("pearl", "FFD6E6"),
               "Plum": ("marblewall", "7A3A62")},
    # 2026-12-04 luxury sets: polished mahogany grain, navy leather; mother-of-pearl swirl (lacquer stays plain: it must gloss)
    "Galleon": {"Wood": ("woodgrain", "5A2418"), "WoodDark": ("woodgrain", "3A160E"), "Leather": ("velvet", "1E2A4A")},
    "Kitsune": {"Ivory": ("marblewall", "F8F2E8")},  # Secret v2 (the shrine's plaster walls); lacquer stays plain
    "Perlas": {"Pearl": ("pearl", "F4ECE8"), "Blush": ("pearl", "E79AB6"), "Aqua": ("pearl", "2F8A96"), "Deep": ("pearl", "143C49")},
}
UV_STUDS = 4.0  # one texture tile per 4 studs on a skin (finer than the town's 8)


def skin_set(skin_id: str) -> str:
    for kind in ("Shelf", "Pedestal", "Cashier"):
        if skin_id.startswith(kind):
            return skin_id[len(kind):]
    return skin_id


def uv_box(obj, size: float = UV_STUDS):
    """Box-project UVs in world units (each face takes the two axes it faces least), so textures keep their scale."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        ax = max(range(3), key=lambda i: abs(f.normal[i]))
        for lp in f.loops:
            co = obj.matrix_world @ lp.vert.co
            uv = (co.y, co.z) if ax == 0 else ((co.x, co.z) if ax == 1 else (co.x, co.y))
            lp[layer].uv = (uv[0] / size, uv[1] / size)
    bm.to_mesh(obj.data)
    bm.free()


# ===== helpers =====

def hexmat(name: str, hexstr: str, emission: float = 0.0, metallic: float = 0.0, roughness: float = 0.6):
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    rgba = c.hex_to_rgba(hexstr)
    mat.diffuse_color = rgba
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if emission > 0:
            bsdf.inputs["Emission Color"].default_value = rgba
            bsdf.inputs["Emission Strength"].default_value = emission
    return mat


class Skin:
    """Collects boxes per material and joins each group into one object."""

    def __init__(self, skin_id: str):
        self.id = skin_id
        self.groups = {}  # part -> [objects]
        self.mats = {}

    def mat(self, part: str, hexstr: str, **kw):
        self.mats[part] = (hexstr, kw)

    def box(self, part: str, size, center, rot_z: float = 0.0, rot_y: float = 0.0, rot_x: float = 0.0):
        o = c.box(f"{self.id}_{part}", size, center)
        if rot_x or rot_y or rot_z:
            o.rotation_euler = (rot_x, rot_y, rot_z)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.select_all(action="DESELECT")
            o.select_set(True)
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
        self.groups.setdefault(part, []).append(o)
        return o

    def add(self, part: str, obj):
        self.groups.setdefault(part, []).append(obj)
        return obj

    def build(self):
        out = []
        for part, objs in self.groups.items():
            obj = c.join(objs, f"{self.id}_{part}") if len(objs) > 1 else objs[0]
            obj.name = f"{self.id}_{part}"
            obj.data.name = obj.name + "_mesh"
            hexstr, kw = self.mats[part]
            tex = None if os.environ.get("DF_NO_TEX") else SET_TEXTURES.get(skin_set(self.id), {}).get(part)
            if tex:
                uv_box(obj)
                tx.apply_tinted(obj, tex[0], tex[1], name=f"{self.id}_{part}_mat", roughness=kw.get("roughness"),
                                metallic=kw.get("metallic", 0.0))
            else:
                obj.data.materials.clear()
                obj.data.materials.append(hexmat(f"{self.id}_{part}_mat", hexstr, **kw))
            out.append(obj)
        return out


def rune_band(s: Skin, part: str, x0: float, x1: float, y: float, z: float, height: float = 0.26, face: str = "front"):
    """A row of small glyph blocks along a face (front: -Y side at y; side: x fixed = y argument, running along Y)."""
    n = max(3, int((x1 - x0) / 0.34))
    step = (x1 - x0) / n
    for i in range(n):
        t = x0 + step * (i + 0.5)
        h = height * (0.7 + 0.3 * ((i * 7) % 3) / 2)
        w = step * 0.45
        if face == "front":
            s.box(part, (w, 0.04, h), (t, y, z))
            if i % 2 == 0:  # a small crossbar so it reads as a glyph, not a dash
                s.box(part, (step * 0.55, 0.04, 0.05), (t, y, z + h * 0.15))
        else:
            s.box(part, (0.04, w, h), (y, t, z))
            if i % 2 == 0:
                s.box(part, (0.04, step * 0.55, 0.05), (y, t, z + h * 0.15))


# ===== RUNIC ANTIQUE (Relic) =====

SLATE, SHADOW, BRASS, RUNE = "4A4552", "312D3A", "E3B23C", "8E6CEF"


def shelf_runic():
    s = Skin("ShelfRunic")
    s.mat("Body", SLATE, roughness=0.85)
    s.mat("Dark", SHADOW, roughness=0.9)
    s.mat("Brass", BRASS, metallic=0.9, roughness=0.35)
    s.mat("Glow", RUNE, emission=3.0)
    L, D = 11.2, 4.2
    # plinth, body, slab
    s.box("Dark", (L, D, 0.45), (0, 0, 0.225))
    s.box("Brass", (L - 0.2, D - 0.2, 0.08), (0, 0, 0.49))
    s.box("Body", (L - 0.4, D - 0.4, 3.07), (0, 0, 0.53 + 3.07 / 2))
    s.box("Brass", (L - 0.2, D - 0.2, 0.08), (0, 0, 3.64))
    s.box("Body", (L, D, 0.51), (0, 0, 3.68 + 0.51 / 2))
    # top: three flush shadow-stone squares where the items stand (top stays exactly 4.2)
    for x in (-3.5, 0.0, 3.5):
        s.box("Dark", (2.6, 2.6, 0.01), (x, 0, TOP - 0.005))
    # long faces: three framed panels with aged-brass pilasters between them (Sean's spec, 2026-11-24);
    # the front (-Y) corner pillars carry a column of small inlaid crystal dots (glow)
    fy, by = -(D - 0.4) / 2, (D - 0.4) / 2
    for side, y in (("front", fy), ("back", by)):
        sign = -1 if side == "front" else 1
        for x in (-3.55, 0.0, 3.55):
            s.box("Dark", (2.9, 0.06, 2.3), (x, y + sign * 0.03, 1.95))
            s.box("Body", (2.5, 0.08, 1.9), (x, y + sign * 0.05, 1.95))
        for x in (-5.3, -1.775, 1.775, 5.3):
            s.box("Brass", (0.5, 0.1, 3.0), (x, y + sign * 0.05, 2.1))
            if side == "front" and abs(x) > 5:
                for i in range(7):
                    s.box("Glow", (0.16, 0.05, 0.16), (x, y - 0.11, 0.9 + i * 0.4))
        if side == "front":
            for x in (-3.55, 0.0, 3.55):
                rune_band(s, "Glow", x - 1.25, x + 1.25, y - 0.09, 3.32)
    # short faces: one framed panel each, with a rune band
    for sign in (-1, 1):
        x = sign * (L - 0.4) / 2
        s.box("Dark", (0.06, 2.9, 2.3), (x + sign * 0.03, 0, 1.95))
        s.box("Body", (0.08, 2.5, 1.9), (x + sign * 0.05, 0, 1.95))
        rune_band(s, "Glow", -1.25, 1.25, x + sign * 0.09, 3.32, face="side")
    runic_crown(s, "Shelf")  # premium crown (2026-12-05)
    return s.build()


def pedestal_runic():
    s = Skin("PedestalRunic")
    s.mat("Body", SLATE, roughness=0.85)
    s.mat("Dark", SHADOW, roughness=0.9)
    s.mat("Brass", BRASS, metallic=0.9, roughness=0.35)
    s.mat("Glow", RUNE, emission=3.0)
    W = 2.8
    # stepped bottom cap (two steps) and stepped top cap (Sean's spec, 2026-11-24)
    s.box("Dark", (W, W, 0.35), (0, 0, 0.175))
    s.box("Dark", (2.55, 2.55, 0.25), (0, 0, 0.35 + 0.125))
    s.box("Body", (2.3, 2.3, 2.85), (0, 0, 0.6 + 2.85 / 2))
    s.box("Body", (2.55, 2.55, 0.2), (0, 0, 3.45 + 0.1))
    s.box("Body", (W, W, 0.55), (0, 0, 3.65 + 0.55 / 2))
    s.box("Dark", (2.3, 2.3, 0.01), (0, 0, TOP - 0.005))
    # subtle aged-brass inlays down the four column corners
    for cx in (-1.15, 1.15):
        for cy in (-1.15, 1.15):
            s.box("Brass", (0.09, 0.09, 2.85), (cx, cy, 0.6 + 2.85 / 2))
    # every face: two pilasters, a dark channel between them with a stacked rune, a brass chevron under the cap
    for k in range(4):
        ang = k * math.pi / 2
        ca, sa = math.cos(ang), math.sin(ang)

        def at(u, v, z):  # u along the face, v outward from the face (face normal = -Y rotated by ang)
            return (u * ca + v * sa, u * sa - v * ca, z)

        rot = ang
        for u in (-0.9, 0.9):
            s.box("Body", (0.45, 0.12, 2.85), at(u, 1.15 + 0.06, 0.6 + 2.85 / 2), rot_z=rot)
        s.box("Dark", (1.1, 0.04, 2.7), at(0, 1.15 + 0.02, 2.0), rot_z=rot)
        # the rune: a vertical stroke with two short arms, an arch and an angle (simplified glyphs from the sheet)
        s.box("Glow", (0.1, 0.05, 0.9), at(-0.12, 1.2, 2.75), rot_z=rot)
        s.box("Glow", (0.34, 0.05, 0.09), at(0.05, 1.2, 3.1), rot_z=rot)
        s.box("Glow", (0.28, 0.05, 0.09), at(0.02, 1.2, 2.85), rot_z=rot)
        s.box("Glow", (0.1, 0.05, 0.6), at(-0.15, 1.2, 1.95), rot_z=rot)
        s.box("Glow", (0.1, 0.05, 0.6), at(0.15, 1.2, 1.95), rot_z=rot)
        s.box("Glow", (0.4, 0.05, 0.09), at(0.0, 1.2, 2.22), rot_z=rot)
        s.box("Glow", (0.1, 0.05, 0.45), at(-0.06, 1.2, 1.25), rot_z=rot + 0.0, rot_y=0.0)
        s.box("Glow", (0.32, 0.05, 0.09), at(0.06, 1.2, 1.05), rot_z=rot)
        # recessed rune border round the top rim (on the top cap)
        u0, u1 = -1.2, 1.2
        n = 7
        for i in range(n):
            u = u0 + (u1 - u0) * (i + 0.5) / n
            s.box("Glow", (0.14, 0.04, 0.24 if i % 2 == 0 else 0.18), at(u, 1.42, 3.92), rot_z=rot)
    runic_crown(s, "Pedestal")  # premium crown (2026-12-05)
    return s.build()


# ===== CELESTIAL ASCENSION (Mythic) =====

MARBLE, TEAL, GOLD, WARM = "F2ECE1", "1F7A7A", "E3B23C", "FFF2CC"


def wing(s: Skin, face: str, plane: float, u_root: float, z_root: float, toward: int, lengths, angles, widths,
         thick: float = 0.08, ridge: bool = True, z_step: float = 0.12):
    """A low-poly wing relief: feather blades fanning up from a root, lying flat on a face.
    face: "front" (-Y), "back" (+Y), "left" (-X), "right" (+X); plane = the face's distance from the centre;
    u = position along the face (X for front/back, Y for left/right); toward = -1/+1, the way the feathers fan."""
    normal = {"front": (0, -1), "back": (0, 1), "left": (-1, 0), "right": (1, 0)}[face]
    for i, (length, ang, width) in enumerate(zip(lengths, angles, widths)):
        a = math.radians(ang)
        du, dz = toward * math.cos(a), math.sin(a)
        zr = z_root + i * z_step
        cu, cz = u_root + du * length / 2, zr + dz * length / 2
        # the ridge runs along the blade's outer edge (perpendicular in the face plane, on the side away from the
        # next feather: up for rising fans, down for folded wings)
        pu, pz = -dz * toward, abs(du)
        if dz < 0:
            pu, pz = -pu, -pz
        ru, rz = cu + pu * width / 2, cz + pz * width / 2
        for part, off, t, w, u0, z0 in (("Brass", thick / 2, thick, width, cu, cz),
                                         ("Glow", thick + 0.025, 0.05, 0.06, ru, rz)):
            if part == "Glow" and not ridge:
                continue
            n = plane + off
            if face in ("front", "back"):
                center = (u0, normal[1] * n, z0)
                s.box(part, (length, t, w), center, rot_y=-math.atan2(dz, du))
            else:
                center = (normal[0] * n, u0, z0)
                s.box(part, (t, length, w), center, rot_x=math.atan2(dz, du))


def shelf_celestial():
    s = Skin("ShelfCelestial")
    s.mat("Marble", MARBLE, roughness=0.25)
    s.mat("Teal", TEAL, roughness=0.5)
    s.mat("Brass", GOLD, metallic=0.9, roughness=0.3)
    s.mat("Glow", WARM, emission=3.0)
    L, D = 11.2, 4.2
    # teal plinth with a brass strip, teal body, marble panels front and back, brass neck ring (glow), marble top
    s.box("Teal", (L, D, 0.45), (0, 0, 0.225))
    s.box("Brass", (L - 0.2, D - 0.2, 0.07), (0, 0, 0.485))
    s.box("Teal", (L - 0.4, D - 0.4, 3.08), (0, 0, 0.52 + 3.08 / 2))
    s.box("Glow", (L - 0.25, D - 0.25, 0.1), (0, 0, 3.65))
    s.box("Marble", (L, D, 0.49), (0, 0, 3.7 + 0.49 / 2))  # 4.19: the flush inlays make the top exactly 4.2
    for x in (-3.5, 0.0, 3.5):  # flush teal squares where the items stand
        s.box("Teal", (2.4, 2.4, 0.01), (x, 0, TOP - 0.005))
    for sign in (-1, 1):
        y = sign * (D - 0.4) / 2
        s.box("Marble", (L - 1.6, 0.06, 2.6), (0, y + sign * 0.03, 2.05))
        s.box("Teal", (0.9, 0.08, 0.45), (0, y + sign * 0.05, 3.15), rot_y=math.radians(45) if False else 0.0)
        for z in (0.78, 3.33):  # gold frame lines round the marble panel
            s.box("Brass", (L - 1.5, 0.08, 0.06), (0, y + sign * 0.05, z))
    # golden corner pilasters; folded wings at the top of each front corner and on both ends (sheet: wings sweep
    # down and inward from the top corners, broad overlapping feathers)
    for sx in (-1, 1):
        for sy in (-1, 1):
            s.box("Brass", (0.32, 0.32, 3.1), (sx * (L - 0.5) / 2, sy * (D - 0.5) / 2, 2.05))
        wing(s, "front", (D - 0.4) / 2, sx * 5.1, 3.35, -sx, (2.5, 2.4, 2.15, 1.8, 1.4), (-8, -24, -40, -56, -72),
             (0.42, 0.42, 0.4, 0.36, 0.32), z_step=-0.08)
    for face in ("left", "right"):
        wing(s, face, (L - 0.4) / 2, -1.7, 3.35, 1, (2.2, 2.05, 1.85, 1.55, 1.2), (-8, -24, -40, -56, -72),
             (0.38, 0.38, 0.36, 0.32, 0.28), z_step=-0.08)
    return s.build()


def pedestal_celestial():
    s = Skin("PedestalCelestial")
    s.mat("Marble", MARBLE, roughness=0.25)
    s.mat("Teal", TEAL, roughness=0.5)
    s.mat("Brass", GOLD, metallic=0.9, roughness=0.3)
    s.mat("Glow", WARM, emission=3.0)
    W = 2.8
    s.box("Brass", (W, W, 0.22), (0, 0, 0.11))
    s.box("Marble", (2.6, 2.6, 0.33), (0, 0, 0.22 + 0.165))
    s.box("Teal", (2.2, 2.2, 2.95), (0, 0, 0.55 + 2.95 / 2))
    for cx in (-0.86, 0.86):  # marble corner pilasters round the teal core (a hair proud of it: no flicker)
        for cy in (-0.86, 0.86):
            s.box("Marble", (0.52, 0.52, 2.95), (cx, cy, 0.55 + 2.95 / 2))
    s.box("Glow", (2.42, 2.42, 0.11), (0, 0, 3.555))  # thin brass neck ring under the top slab (glows)
    s.box("Marble", (W, W, 0.58), (0, 0, 3.61 + 0.58 / 2))  # 4.19: the flush gold frame makes the top exactly 4.2
    # gold inlay frame on the top (flush), marble in the middle
    for k in range(4):
        ang = k * math.pi / 2
        x, y = 1.15 * math.cos(ang), 1.15 * math.sin(ang)
        s.box("Brass", (0.08 if k % 2 == 0 else 2.38, 2.38 if k % 2 == 0 else 0.08, 0.01), (x, y, TOP - 0.005))
    s.box("Marble", (2.3, 2.3, 0.01), (0, 0, TOP - 0.005))
    # gold arch lines on each face round the teal panel, and a wing on both edges of every face (hugging the corners)
    for face in ("front", "back", "left", "right"):
        n = 1.1
        for u in (-0.58, 0.58):
            if face in ("front", "back"):
                y = (-1 if face == "front" else 1) * (n + 0.02)
                s.box("Brass", (0.06, 0.04, 2.7), (u, y, 2.0))
            else:
                x = (-1 if face == "left" else 1) * (n + 0.02)
                s.box("Brass", (0.04, 0.06, 2.7), (x, u, 2.0))
        for u_root, toward in ((1.02, -1), (-1.02, 1)):
            wing(s, face, n + 0.02, u_root, 3.3, toward, (1.25, 1.2, 1.1, 0.95, 0.8), (-12, -30, -48, -64, -80),
                 (0.3, 0.3, 0.28, 0.26, 0.24), z_step=-0.07)
    return s.build()


# ===== COSMIC HARMONY (Mythic) =====

C_TEAL, C_CORAL, C_DEEP, C_GOLD, C_CRYSTAL, C_STAR, C_ALABASTER = "1F7A7A", "D2694A", "123F45", "E3B23C", "8CE8E8", "FFF2CC", "F7F1E3"


def cosmic_mats(s: Skin):
    # galaxy remake (Sean, 2026-11-24): deep space body, nebula clouds the game colour-shifts (pink/violet/cyan)
    s.mat("Space", "141838", roughness=0.25)  # deep navy
    s.mat("Violet", "35205F", roughness=0.25)  # deep purple
    s.mat("Void", "07081A", roughness=0.4)  # near black
    s.mat("Nebula", "B0479F", roughness=0.2)  # pink cloud (shifts in game)
    s.mat("NebulaCore", "F08CD8", emission=1.5)  # bright cloud heart (neon, shifts in game)
    s.mat("Brass", C_GOLD, metallic=0.9, roughness=0.3)
    s.mat("Glow", C_CRYSTAL, emission=3.0)  # crystal wings (cyan neon)
    s.mat("Star", C_STAR, emission=3.0)  # star lines, star dots, item-spot borders (starlight neon)


def crystal(s: Skin, part: str, center, length: float, width: float, lean_dir, lean_deg: float, spin_deg: float = 45.0):
    """A faceted crystal shard (4-sided bipyramid), standing up and leaning lean_deg toward lean_dir (x, y)."""
    import mathutils

    o = c.sphere(f"{s.id}_{part}", 1.0, center, scale=(width / 2, width / 2, length / 2), segments=4, rings=2)
    lx, ly = lean_dir
    axis = mathutils.Vector((-ly, lx, 0.0))
    rot = mathutils.Matrix.Rotation(math.radians(spin_deg), 4, "Z")
    if axis.length > 1e-6:
        rot = mathutils.Matrix.Rotation(math.radians(lean_deg), 4, axis.normalized()) @ rot
    o.rotation_euler = rot.to_euler()
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    s.add(part, o)
    return o


def tri_panel(s: Skin, part_of, face: str, plane: float, u0: float, u1: float, z0: float, z1: float, nu: int, nz: int,
              seed: int):
    """A faceted low-poly panel: a jittered triangle grid lying on a face; part_of(un, zn, k) picks each triangle's
    material group. Each group becomes one flat mesh object, facing out of the face."""
    import random

    rng = random.Random(seed)
    normal = {"front": (0, -1), "back": (0, 1), "left": (-1, 0), "right": (1, 0)}[face]
    n = plane + 0.02
    du, dz = (u1 - u0) / nu, (z1 - z0) / nz
    grid = {}
    for i in range(nu + 1):
        for j in range(nz + 1):
            ju = rng.uniform(-0.32, 0.32) * du if 0 < i < nu else 0.0
            jz = rng.uniform(-0.32, 0.32) * dz if 0 < j < nz else 0.0
            grid[(i, j)] = (u0 + i * du + ju, z0 + j * dz + jz)

    def world(uz):
        u, z = uz
        if face in ("front", "back"):
            return (u, normal[1] * n, z)
        return (normal[0] * n, u, z)

    outward = (normal[0], normal[1], 0.0)
    groups = {}
    k = 0
    for i in range(nu):
        for j in range(nz):
            a, b, cc, d = grid[(i, j)], grid[(i + 1, j)], grid[(i + 1, j + 1)], grid[(i, j + 1)]
            tris = ((a, b, cc), (a, cc, d)) if (i + j) % 2 == 0 else ((a, b, d), (b, cc, d))
            for t in tris:
                cu = sum(p[0] for p in t) / 3
                cz = sum(p[1] for p in t) / 3
                part = part_of((cu - u0) / (u1 - u0), (cz - z0) / (z1 - z0), k)
                k += 1
                p1, p2, p3 = (world(p) for p in t)
                # face the triangle out of the panel
                e1 = (p2[0] - p1[0], p2[1] - p1[1], p2[2] - p1[2])
                e2 = (p3[0] - p1[0], p3[1] - p1[1], p3[2] - p1[2])
                cross = (e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0])
                if cross[0] * outward[0] + cross[1] * outward[1] < 0:
                    p2, p3 = p3, p2
                groups.setdefault(part, []).append((p1, p2, p3))
    for part, tris in groups.items():
        verts, faces = [], []
        for t in tris:
            base = len(verts)
            verts.extend(t)
            faces.append((base, base + 1, base + 2))
        me = bpy.data.meshes.new(f"{s.id}_{part}_panel")
        me.from_pydata(verts, [], faces)
        me.update()
        ob = bpy.data.objects.new(f"{s.id}_{part}", me)
        bpy.context.collection.objects.link(ob)
        s.add(part, ob)


def nebula_part(seed: float):
    """Deep space with a nebula cloud swirling through it, a bright heart, dark voids and purple dust."""

    def pick(un, zn, k):
        swirl = math.sin(3.1 * un + 2.3 * zn + seed) + 0.6 * math.sin(5.3 * zn - 2.2 * un + seed * 1.7)
        if swirl > 1.05:
            return "NebulaCore"
        if swirl > 0.45:
            return "Nebula"
        if swirl < -0.95:
            return "Void"
        return "Violet" if k % 4 == 0 else "Space"

    return pick


def nebula(s: Skin, face: str, plane: float, u0: float, u1: float, z0: float, z1: float, cols: int, rows: int, seed: int):
    """A nebula panel: faceted triangles in deep teal / teal / coral / light coral, a few starlight dots, gold frame."""
    tri_panel(s, nebula_part(seed * 1.3), face, plane, u0, u1, z0, z1, cols, rows, seed)
    normal = {"front": (0, -1), "back": (0, 1), "left": (-1, 0), "right": (1, 0)}[face]
    nn = plane + 0.06
    # gold filigree frame with little corner brackets
    w = 0.08
    um, zm = (u0 + u1) / 2, (z0 + z1) / 2
    lu, lz = u1 - u0, z1 - z0
    pieces = [((um, z0 - w / 2), (lu + 2 * w, w)), ((um, z1 + w / 2), (lu + 2 * w, w)),
              ((u0 - w / 2, zm), (w, lz)), ((u1 + w / 2, zm), (w, lz))]
    for cu, cz in ((u0 + 0.22, z0 + 0.22), (u1 - 0.22, z0 + 0.22), (u0 + 0.22, z1 - 0.22), (u1 - 0.22, z1 - 0.22)):
        pieces.append(((cu, cz), (0.26, 0.06)))
        pieces.append(((cu, cz), (0.06, 0.26)))
    for (cu, cz), (su, sz) in pieces:
        if face in ("front", "back"):
            s.box("Brass", (su, 0.05, sz), (cu, normal[1] * nn, cz))
        else:
            s.box("Brass", (0.05, su, sz), (normal[0] * nn, cu, cz))
    # a scatter of starlight dots
    import random

    rng = random.Random(seed * 101)
    for _ in range(max(6, int(lu * lz * 3.2))):
        cu, cz = rng.uniform(u0 + 0.15, u1 - 0.15), rng.uniform(z0 + 0.15, z1 - 0.15)
        sz = rng.choice((0.05, 0.06, 0.09))
        if face in ("front", "back"):
            s.box("Star", (sz, 0.03, sz), (cu, normal[1] * (plane + 0.04), cz), rot_y=math.radians(45))
        else:
            s.box("Star", (0.03, sz, sz), (normal[0] * (plane + 0.04), cu, cz), rot_x=math.radians(45))


def star_line(s: Skin, face: str, plane: float, u0: float, u1: float, z: float):
    """A gold-rimmed starlight filigree line along a face."""
    normal = {"front": (0, -1), "back": (0, 1), "left": (-1, 0), "right": (1, 0)}[face]
    length = u1 - u0
    um = (u0 + u1) / 2
    for part, n, size_n, h in (("Brass", plane + 0.04, 0.06, 0.16), ("Star", plane + 0.08, 0.04, 0.06)):
        if face in ("front", "back"):
            s.box(part, (length, size_n, h), (um, normal[1] * n, z))
        else:
            s.box(part, (size_n, length, h), (normal[0] * n, um, z))


def top_spot(s: Skin, x: float, y: float, size: float = 2.8):
    """A 2.8 x 2.8 item spot on the top: starlight border (glow) round a coral-and-teal inlay, all flush at 4.2."""
    b = 0.1
    half = size / 2 - b / 2
    for dx, dy, sx, sy in ((0, -half, size, b), (0, half, size, b), (-half, 0, b, size - 2 * b), (half, 0, b, size - 2 * b)):
        s.box("Star", (sx, sy, 0.01), (x + dx, y + dy, TOP - 0.005))
    s.box("Space", (size - 2 * b, size - 2 * b, 0.01), (x, y, TOP - 0.005))


def shelf_cosmic():
    s = Skin("ShelfCosmic")
    cosmic_mats(s)
    L, D = 11.2, 4.2
    s.box("Violet", (L, D, 0.42), (0, 0, 0.21))  # purple plinth
    s.box("Brass", (L - 0.2, D - 0.2, 0.08), (0, 0, 0.46))
    s.box("Void", (L - 1.0, D - 0.4, 3.1), (0, 0, 0.5 + 3.1 / 2))
    s.box("Brass", (L - 0.2, D - 0.2, 0.09), (0, 0, 3.645))
    s.box("Space", (L, D, 0.5), (0, 0, 3.69 + 0.5 / 2))  # 4.19; the flush spots make the top exactly 4.2
    for x in (-3.5, 0.0, 3.5):
        top_spot(s, x, 0.0)
    fy = (D - 0.4) / 2
    # front: three nebula panels between teal crystal pillars, star filigree lines above and below
    for i, x in enumerate((-3.55, 0.0, 3.55)):
        nebula(s, "front", fy, x - 1.4, x + 1.4, 0.8, 3.25, 7, 6, seed=i + 1)
    for x in (-1.775, 1.775):  # the outer corners are the crystal wings
        s.box("Space", (0.42, 0.1, 3.0), (x, -(fy + 0.05), 2.05))
    star_line(s, "front", fy, -5.05, 5.05, 3.42)
    star_line(s, "front", fy, -5.05, 5.05, 0.62)
    # ends: one nebula panel each with filigree lines
    for face in ("left", "right"):
        nebula(s, face, (L - 1.0) / 2, -1.45, 1.45, 0.8, 3.25, 6, 6, seed=7 if face == "left" else 9)
        star_line(s, face, (L - 1.0) / 2, -1.5, 1.5, 3.42)
        star_line(s, face, (L - 1.0) / 2, -1.5, 1.5, 0.62)
    # back (against the wall): plain teal panel with one filigree line
    s.box("Space", (L - 1.2, 0.06, 2.6), (0, fy + 0.03, 2.05))
    star_line(s, "back", fy, -5.05, 5.05, 3.42)
    # faceted crystal wings on all four vertical corners (cyan glow), leaning outward, inside the 0.15 rim
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = sx * (L / 2 - 0.42), sy * (D / 2 - 0.36)  # body cut back at the ends: the wings stand clear
            d = (sx * 0.7071, sy * 0.7071)
            crystal(s, "Glow", (cx, cy, 2.3), 3.0, 0.6, d, 4)
            crystal(s, "Glow", (cx, cy - sy * 0.42, 1.75), 1.9, 0.42, (sx * 0.3, -sy * 0.95), 12)
            crystal(s, "Glow", (cx - sx * 0.45, cy, 1.85), 1.7, 0.4, (-sx * 0.95, sy * 0.3), 12)
            crystal(s, "Glow", (cx - sx * 0.25, cy - sy * 0.25, 3.05), 0.9, 0.3, (-sx * 0.7, -sy * 0.7), 18)
    cosmic_crown(s, "Shelf")  # premium crown (2026-12-05)
    return s.build()


def pedestal_cosmic():
    s = Skin("PedestalCosmic")
    cosmic_mats(s)
    W = 2.8
    s.box("Violet", (W, W, 0.42), (0, 0, 0.21))
    s.box("Brass", (2.6, 2.6, 0.1), (0, 0, 0.47))
    s.box("Void", (2.3, 2.3, 2.9), (0, 0, 0.52 + 2.9 / 2))
    s.box("Brass", (2.55, 2.55, 0.1), (0, 0, 3.47))
    s.box("Space", (W, W, 0.67), (0, 0, 3.52 + 0.67 / 2))  # 4.19
    s.box("Nebula", (2.82, 2.82, 0.16), (0, 0, 3.62))  # a nebula band (colour-shifts in game) through the top slab
    top_spot(s, 0.0, 0.0, 2.8)
    for k, face in enumerate(("front", "back", "left", "right")):
        nebula(s, face, 1.15, -0.82, 0.82, 0.8, 3.25, 4, 6, seed=k + 3)
        star_line(s, face, 1.15, -1.0, 1.0, 3.38)
        star_line(s, face, 1.15, -1.0, 1.0, 0.66)
        # recessed nebula core facets (glow): a small diamond of starlight at the heart of each panel
        n = 1.15 + 0.07
        nx, ny = {"front": (0, -1), "back": (0, 1), "left": (-1, 0), "right": (1, 0)}[face]
        for dz, du, sz in ((2.1, 0, 0.26), (1.8, -0.2, 0.16), (2.35, 0.22, 0.14)):
            if face in ("front", "back"):
                s.box("Star", (sz, 0.04, sz), (du, ny * n, dz), rot_y=math.radians(45))
            else:
                s.box("Star", (0.04, sz, sz), (nx * n, du, dz), rot_x=math.radians(45))
    # faceted crystal wings along all four vertical edges (cyan glow), flush with the corners
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = sx * 1.16, sy * 1.16
            d = (sx * 0.7071, sy * 0.7071)
            crystal(s, "Glow", (cx, cy, 2.2), 2.4, 0.46, d, 4)
            crystal(s, "Glow", (cx, cy - sy * 0.3, 1.5), 1.3, 0.3, (sx * 0.3, -sy * 0.95), 12)
            crystal(s, "Glow", (cx - sx * 0.3, cy, 1.6), 1.2, 0.28, (-sx * 0.95, sy * 0.3), 12)
            crystal(s, "Glow", (cx, cy, 3.15), 0.8, 0.26, d, 14)
    cosmic_crown(s, "Pedestal")  # premium crown (2026-12-05)
    return s.build()


# ===== CASHIER COUNTERS (Plots.PlotN.ShopProps.CashCounter) =====
# Sized to the classic counter in Plot1 (Body 8.04 x 2.51 x 3.13, register on top to 4.2); the game scales the model to
# each shop's counter (Plots 2-6 are 1.34x bigger). Front (-Y) = the customer side, back (+Y) = the owner side (open
# shelves). The register sits left of centre as the customer sees it (-X) with its keys and drawer toward the owner.

CW, CD, CH = 8.04, 2.51, 3.13


def cyl(s: Skin, part: str, radius: float, height: float, center, verts: int = 12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=height, location=center)
    o = bpy.context.active_object
    o.name = f"{s.id}_{part}"
    s.add(part, o)
    return o


def counter_shell(s: Skin, top_part: str, core_part: str, frame_part: str, trim_part: str,
                  plinth_part: str = "", upright_part: str = "", shelf_part: str = "", back_part: str = ""):
    """The shape every cashier skin shares: plinth, solid customer half, open owner half with 3 bays and 2 shelves,
    a top slab overhanging 0.1, end walls. Returns the customer face's y (front of the core) and the bays' centre y.
    plinth / upright / shelf / back parts default to frame_part."""
    plinth_part = plinth_part or frame_part
    upright_part = upright_part or frame_part
    shelf_part = shelf_part or frame_part
    back_part = back_part or frame_part
    y_f = -CD / 2 + 0.1
    s.box(plinth_part, (CW, CD, 0.3), (0, 0, 0.15))  # plinth
    s.box(trim_part, (CW - 0.1, 0.05, 0.08), (0, -CD / 2 - 0.0, 0.33))  # trim line on the plinth (front)
    s.box(core_part, (CW - 0.4, 1.3, 2.55), (0, y_f + 0.65, 0.3 + 2.55 / 2))  # solid customer half
    for sx in (-1, 1):  # end walls, full depth
        s.box(core_part, (0.2, CD - 0.2, 2.55), (sx * (CW / 2 - 0.2), 0, 0.3 + 2.55 / 2))
    y_back0, y_back1 = y_f + 1.3, CD / 2 - 0.1
    yb = (y_back0 + y_back1) / 2
    db = y_back1 - y_back0
    for x in (-1.34, 1.34):  # uprights between the 3 owner bays
        s.box(upright_part, (0.22, db, 2.55), (x, yb, 0.3 + 2.55 / 2))
    s.box(shelf_part, (CW - 0.6, db, 0.1), (0, yb, 0.35))  # bottom shelf
    s.box(shelf_part, (CW - 0.6, db, 0.1), (0, yb, 1.55))  # middle shelf
    s.box(back_part, (CW - 0.6, 0.04, 2.5), (0, y_back0 + 0.02, 1.6))  # back of the bays
    s.box(trim_part, (CW - 0.1, CD - 0.1, 0.08), (0, 0, 2.81))  # band right under the top
    s.box(top_part, (CW + 0.2, CD + 0.2, 0.28), (0, 0, CH - 0.14))  # top slab, flat at CH
    return y_f, yb


def cashier_runic():
    s = Skin("CashierRunic")
    s.mat("Body", SLATE, roughness=0.85)
    s.mat("Dark", SHADOW, roughness=0.9)
    s.mat("Brass", BRASS, metallic=0.9, roughness=0.35)
    s.mat("Glow", RUNE, emission=3.0)
    s.mat("Paper", "C8A878", roughness=0.9)
    s.mat("Wood", "5A4636", roughness=0.85)
    s.mat("Iron", "3A3D42", metallic=0.7, roughness=0.5)
    s.mat("Bronze", "8C6A2F", metallic=0.9, roughness=0.4)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    y_f, yb = counter_shell(s, "Body", "Body", "Dark", "Brass")

    # customer face: 3 framed slate panels with a carved rune frieze above each, glowing pilasters between them
    for x in (-2.48, 0.0, 2.48):
        s.box("Dark", (2.1, 0.06, 1.7), (x, y_f - 0.03, 1.35))
        s.box("Body", (1.8, 0.08, 1.4), (x, y_f - 0.05, 1.35))
        s.box("Dark", (2.1, 0.05, 0.34), (x, y_f - 0.025, 2.45))
        rune_band(s, "Glow", x - 0.95, x + 0.95, y_f - 0.07, 2.45, height=0.2)
    for x in (-3.72, -1.24, 1.24, 3.72):
        s.box("Dark", (0.3, 0.1, 2.4), (x, y_f - 0.05, 1.55))
        s.box("Glow", (0.1, 0.05, 1.9), (x, y_f - 0.12, 1.5))
    # end faces: framed panel + rune band
    for sx in (-1, 1):
        xf = sx * (CW / 2 - 0.1)
        s.box("Dark", (0.06, 1.9, 1.7), (xf + sx * 0.03, 0, 1.35))
        s.box("Body", (0.08, 1.6, 1.4), (xf + sx * 0.05, 0, 1.35))
        rune_band(s, "Glow", -0.85, 0.85, xf + sx * 0.08, 2.45, height=0.2, face="side")

    # owner bays: rune-stamped parchment bags + stacks on the middle shelf, iron-bound relic boxes below
    for x in (-3.0, -2.35):
        s.box("Paper", (0.5, 0.4, 0.75), (x, yb, 1.6 + 0.375))
        s.box("Glow", (0.18, 0.03, 0.18), (x, yb + 0.21, 1.95))
    for x in (-0.45, 0.35):
        for k in range(5):
            s.box("Paper", (0.6, 0.5, 0.07), (x + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    for x in (-3.15, -2.15, -0.25, 2.05, 3.05):
        s.box("Wood", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
        for dx in (-0.25, 0.25):
            s.box("Iron", (0.08, 0.74, 0.58), (x + dx, yb, 0.4 + 0.29))
    # cash drawer under the top in the owner's right bay (purple bills)
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Glow" if i < 3 else "Iron", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))

    # --- on the top (z = CH) ---
    rx, top = -2.3, CH
    s.box("Dark", (1.9, 1.45, 0.3), (rx, 0.15, top + 0.15))  # register base
    s.box("Brass", (1.96, 1.5, 0.06), (rx, 0.15, top + 0.31))
    s.box("Body", (1.8, 1.1, 0.42), (rx, 0.0, top + 0.55))  # carved slate body
    rune_band(s, "Glow", rx - 0.75, rx + 0.75, -0.56, top + 0.55, height=0.2)  # rune keys face the customer
    s.box("Dark", (1.3, 0.55, 0.06), (rx, 0.6, top + 0.79))  # key deck toward the owner
    for r in range(2):
        for k in range(4):
            s.box("Receipt", (0.22, 0.16, 0.05), (rx - 0.45 + k * 0.3, 0.48 + r * 0.24, top + 0.84))
    s.box("Brass", (0.1, 0.1, 0.3), (rx, -0.35, top + 0.91))  # display pole
    s.box("Dark", (0.8, 0.14, 0.3), (rx, -0.38, top + 0.92))
    s.box("Glow", (0.64, 0.03, 0.18), (rx, -0.46, top + 0.92))  # price display (customer side)
    s.box("Dark", (1.7, 0.3, 0.24), (rx, 1.05, top + 0.13))  # register drawer toward the owner
    s.box("Brass", (0.25, 0.04, 0.06), (rx, 1.21, top + 0.13))
    cyl(s, "Receipt", 0.14, 0.3, (rx + 1.15, 0.45, top + 0.15), verts=10)
    # stone change tray, dark bronze bell, rune-etched glass tip jar
    s.box("Dark", (1.0, 0.6, 0.08), (0.3, 0.1, top + 0.04))
    s.box("Body", (0.84, 0.44, 0.04), (0.3, 0.1, top + 0.08))
    cyl(s, "Dark", 0.24, 0.06, (1.7, 0.1, top + 0.03), verts=14)
    s.add("Bronze", c.sphere(f"{s.id}_Bronze", 0.22, (1.7, 0.1, top + 0.08), scale=(1, 1, 0.8), segments=12, rings=6))
    s.box("Bronze", (0.06, 0.06, 0.1), (1.7, 0.1, top + 0.3))
    cyl(s, "Glass", 0.3, 0.62, (3.15, -0.4, top + 0.31), verts=14)
    s.box("Glow", (0.3, 0.04, 0.2), (3.15, -0.4, top + 0.25))  # the glowing bill inside
    runic_crown(s, "Cashier")  # premium crown (2026-12-05)
    return s.build()


def register_set(s: Skin, P: dict):
    """The cash register and the counter-top props, shared by the newer counters. P maps a role to a part name:
    base, trim, body, deck, keys, pole, frame, screen, drawer, roll, tray, inset, bellbase, bell, jar, bill, collar."""
    rx, top = -2.3, CH
    s.box(P["base"], (1.9, 1.45, 0.3), (rx, 0.15, top + 0.15))
    s.box(P["trim"], (1.96, 1.5, 0.06), (rx, 0.15, top + 0.31))
    s.box(P["body"], (1.8, 1.1, 0.42), (rx, 0.0, top + 0.55))
    s.box(P["deck"], (1.3, 0.55, 0.06), (rx, 0.6, top + 0.79))
    for r in range(2):
        for k in range(4):
            s.box(P["keys"], (0.22, 0.16, 0.05), (rx - 0.45 + k * 0.3, 0.48 + r * 0.24, top + 0.84))
    s.box(P["pole"], (0.1, 0.1, 0.3), (rx, -0.35, top + 0.91))
    s.box(P["frame"], (0.8, 0.14, 0.3), (rx, -0.38, top + 0.92))
    s.box(P["screen"], (0.64, 0.03, 0.18), (rx, -0.46, top + 0.92))  # price display, facing the customer
    s.box(P["drawer"], (1.7, 0.3, 0.24), (rx, 1.05, top + 0.13))
    s.box(P["trim"], (0.25, 0.04, 0.06), (rx, 1.21, top + 0.13))
    cyl(s, "Receipt", 0.14, 0.3, (rx + 1.15, 0.45, top + 0.15), verts=10)
    s.box(P["tray"], (1.0, 0.6, 0.08), (0.3, 0.1, top + 0.04))
    s.box(P["inset"], (0.84, 0.44, 0.04), (0.3, 0.1, top + 0.08))
    cyl(s, P["bellbase"], 0.24, 0.06, (1.7, 0.1, top + 0.03), verts=14)
    s.add(P["bell"], c.sphere(f"{s.id}_{P['bell']}", 0.22, (1.7, 0.1, top + 0.08), scale=(1, 1, 0.8), segments=12, rings=6))
    s.box(P["bell"], (0.06, 0.06, 0.1), (1.7, 0.1, top + 0.3))
    cyl(s, "Glass", 0.3, 0.62, (3.15, -0.4, top + 0.31), verts=14)
    cyl(s, P["collar"], 0.32, 0.08, (3.15, -0.4, top + 0.58), verts=14)
    s.box(P["bill"], (0.3, 0.04, 0.2), (3.15, -0.4, top + 0.25))


def cashier_classic():
    """A plain counter the game repaints for the colour skins (Common .. Legendary): parts Body (panels), Frame
    (core, frames, plinth, shelves), Top (slab) and Trim (stripe + bands) take the skin's colours in SkinModelController;
    the register and props keep their own colours. Default colours = the classic counter (oak, cream, teal)."""
    s = Skin("CashierClassic")
    s.mat("Body", "EFE6D2", roughness=0.6)
    s.mat("Frame", "7A5233", roughness=0.7)
    s.mat("Top", "B07A48", roughness=0.6)
    s.mat("Trim", "1F7A7A", roughness=0.5)
    s.mat("Dark", "23252A", roughness=0.5)
    s.mat("Grey", "9AA0A6", metallic=0.5, roughness=0.4)
    s.mat("Screen", "2B3D2B", roughness=0.2)
    s.mat("Paper", "C8A878", roughness=0.9)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Bell", "C9A227", metallic=0.9, roughness=0.3)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    y_f, yb = counter_shell(s, "Top", "Frame", "Frame", "Trim")
    for x in (-3.06, -1.53, 0.0, 1.53, 3.06):  # 5 framed panels like the classic counter
        s.box("Frame", (1.4, 0.05, 2.1), (x, y_f - 0.025, 1.5))
        s.box("Body", (1.2, 0.08, 1.9), (x, y_f - 0.04, 1.5))
    s.box("Trim", (CW - 0.3, 0.08, 0.2), (0, y_f - 0.04, 2.72))  # stripe under the top
    for sx in (-1, 1):
        xf = sx * (CW / 2 - 0.1)
        s.box("Body", (0.08, 1.7, 1.9), (xf + sx * 0.04, 0, 1.5))
    for x in (-3.0, -2.35):
        s.box("Paper", (0.5, 0.4, 0.75), (x, yb, 1.6 + 0.375))
    for x in (-0.45, 0.35):
        for k in range(5):
            s.box("Paper", (0.6, 0.5, 0.07), (x + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    for x in (-3.15, -2.15, 2.05, 3.05):
        s.box("Paper", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Grey", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Dark", "trim": "Grey", "body": "Dark", "deck": "Grey", "keys": "Receipt", "pole": "Grey",
                     "frame": "Dark", "screen": "Screen", "drawer": "Dark", "tray": "Trim", "inset": "Dark",
                     "bellbase": "Dark", "bell": "Bell", "bill": "Bill", "collar": "Grey"})
    return s.build()


def cashier_celestial():
    s = Skin("CashierCelestial")
    s.mat("Marble", MARBLE, roughness=0.25)
    s.mat("Teal", TEAL, roughness=0.5)
    s.mat("Brass", GOLD, metallic=0.9, roughness=0.3)
    s.mat("Glow", WARM, emission=3.0)
    s.mat("Paper", "D8C49A", roughness=0.85)
    s.mat("Dark", "2E2E33", roughness=0.5)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    y_f, yb = counter_shell(s, "Marble", "Teal", "Teal", "Brass", plinth_part="Brass", upright_part="Brass",
                            shelf_part="Marble", back_part="Marble")
    # customer face: 5 cream marble panels in gold frames on teal, a warm glowing strip under the top lip
    for x in (-3.06, -1.53, 0.0, 1.53, 3.06):
        s.box("Brass", (1.36, 0.05, 2.1), (x, y_f - 0.025, 1.55))
        s.box("Marble", (1.16, 0.08, 1.9), (x, y_f - 0.04, 1.55))
    s.box("Glow", (CW - 0.3, 0.05, 0.07), (0, y_f - 0.03, 2.73))
    # sculpted wing reliefs fanning in from the outer top corners (brass feathers with glowing ridges)
    for sx in (-1, 1):
        wing(s, "front", -y_f + 0.08, sx * 3.66, 2.5, -sx, (1.25, 1.2, 1.1, 0.95, 0.75), (-8, -24, -40, -56, -72),
             (0.26, 0.26, 0.24, 0.22, 0.2), thick=0.06, z_step=-0.06)
    # ends: marble panel in a gold frame
    for sx in (-1, 1):
        xf = sx * (CW / 2 - 0.1)
        s.box("Brass", (0.05, 1.8, 2.1), (xf + sx * 0.025, 0, 1.55))
        s.box("Marble", (0.08, 1.6, 1.9), (xf + sx * 0.04, 0, 1.55))
    # gold edge round the marble top (inside the 0.15 rim)
    for sy in (-1, 1):
        s.box("Brass", (CW + 0.24, 0.03, 0.07), (0, sy * (CD / 2 + 0.115), CH - 0.12))
    for sx in (-1, 1):
        s.box("Brass", (0.03, CD + 0.24, 0.07), (sx * (CW / 2 + 0.115), 0, CH - 0.12))
    # owner bays: cream-gold bags, a paper stack, gilded stock boxes, the drawer with green bills
    for x in (-3.0, -2.35):
        s.box("Paper", (0.5, 0.4, 0.75), (x, yb, 1.6 + 0.375))
    for k in range(5):
        s.box("Paper", (0.6, 0.5, 0.07), (-0.1 + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    for x in (-3.15, -2.15, -0.25, 2.05, 3.05):
        s.box("Brass", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
        s.box("Marble", (0.3, 0.04, 0.15), (x, yb + 0.36, 0.85))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Brass", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    # white marble + gold register, gold keys, gold pole display with a warm glowing screen; teal tray; winged bell
    register_set(s, {"base": "Brass", "trim": "Brass", "body": "Marble", "deck": "Marble", "keys": "Brass",
                     "pole": "Brass", "frame": "Brass", "screen": "Glow", "drawer": "Marble", "tray": "Teal",
                     "inset": "Teal", "bellbase": "Marble", "bell": "Brass", "bill": "Bill", "collar": "Brass"})
    for sx in (-1, 1):  # the bell's little wings
        s.box("Brass", (0.3, 0.04, 0.12), (1.7 + sx * 0.3, 0.1, CH + 0.2), rot_y=sx * math.radians(25))
    return s.build()


def cashier_cosmic():
    s = Skin("CashierCosmic")
    cosmic_mats(s)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Glass", "C9D8F0", roughness=0.05)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    # deep indigo frame, a magenta plinth (Nebula: colour-shifts in game), dark space top
    y_f, yb = counter_shell(s, "Space", "Void", "Space", "Brass", plinth_part="Nebula", back_part="Void")
    # customer face: three faceted nebula panels in gold filigree frames, starlight lines above and below
    for i, x in enumerate((-2.48, 0.0, 2.48)):
        nebula(s, "front", -y_f, x - 1.08, x + 1.08, 0.6, 2.5, 6, 5, seed=i + 11)
    for x in (-1.24, 1.24):
        s.box("Space", (0.3, 0.1, 2.3), (x, y_f - 0.05, 1.55))
    star_line(s, "front", -y_f, -3.7, 3.7, 2.7)
    star_line(s, "front", -y_f, -3.7, 3.7, 0.42)
    # ends: a nebula panel each
    for face in ("left", "right"):
        nebula(s, face, CW / 2 - 0.1, -0.8, 0.8, 0.6, 2.5, 4, 5, seed=21 if face == "left" else 23)
    # faceted ice-cyan crystal wings on the four outer corners (glow), inside the 0.15 rim
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = sx * (CW / 2 - 0.2), sy * (CD / 2 - 0.2)
            d = (sx * 0.7071, sy * 0.7071)
            crystal(s, "Glow", (cx, cy, 1.55), 2.3, 0.4, d, 3)
            crystal(s, "Glow", (cx, cy - sy * 0.3, 1.1), 1.3, 0.28, (sx * 0.3, -sy * 0.95), 10)
            crystal(s, "Glow", (cx - sx * 0.3, cy, 1.2), 1.2, 0.26, (-sx * 0.95, sy * 0.3), 10)
    # starlight zone lines flush on the top (the slab is CH; inlays at CH keep it flat)
    for x0, x1 in ((-0.95, 1.2), (1.4, 3.9)):
        xm, w = (x0 + x1) / 2, x1 - x0
        for dy in (-0.95, 0.95):
            s.box("Star", (w, 0.05, 0.01), (xm, dy, CH - 0.005))
        for xx in (x0, x1):
            s.box("Star", (0.05, 1.95, 0.01), (xx, 0, CH - 0.005))
    # owner bays: star-patterned bags, crystal-clasped boxes, the drawer with green bills
    for x in (-3.0, -2.35):
        s.box("Violet", (0.5, 0.4, 0.75), (x, yb, 1.6 + 0.375))
        for dz in (0.2, 0.45):
            s.box("Brass", (0.08, 0.03, 0.08), (x - 0.1 + dz * 0.3, yb + 0.21, 1.6 + dz + 0.1), rot_y=math.radians(45))
    for k in range(5):
        s.box("Receipt", (0.6, 0.5, 0.07), (-0.1 + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    for x in (-3.15, -2.15, -0.25):
        s.box("Violet", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
        s.box("Brass", (0.82, 0.72, 0.06), (x, yb, 0.62))
        crystal(s, "Glow", (x, yb + 0.37, 0.7), 0.24, 0.12, (0, 0), 0)
    s.box("Void", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Brass", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    # obsidian register with gold trim, glowing star keys, starlight screen, crystal fins; crystal tray; crystal bell
    register_set(s, {"base": "Void", "trim": "Brass", "body": "Void", "deck": "Space", "keys": "Star", "pole": "Brass",
                     "frame": "Void", "screen": "Star", "drawer": "Void", "tray": "Glow", "inset": "Space",
                     "bellbase": "Void", "bell": "Brass", "bill": "NebulaCore", "collar": "Brass"})
    for sx in (-1, 1):
        crystal(s, "Glow", (-2.3 + sx * 0.98, 0.0, CH + 0.5), 0.8, 0.22, (sx, 0), 15)
    crystal(s, "Glow", (1.7, 0.1, CH + 0.42), 0.22, 0.12, (0, 0), 0)  # crystal on the bell
    cosmic_crown(s, "Cashier")  # premium crown (2026-12-05)
    return s.build()


# ===== SAKURA STARLIGHT (Mythic; Sean's sheets "Sakura Starlight (1-3)") =====
# Blush marble, faceted rose-pink / berry-plum crystal panels with glowing diamond facets, gold filigree, rose-quartz
# crystal wings on the corners (glow). Each model also carries a hidden "Gem" (a cut pink diamond) that the game
# clones into the floating diamonds (look.gems in Config.Skins).

S_BLUSH, S_PINK, S_PLUM, S_GLOW, S_SOFT = "F8E8EE", "F49AC2", "5D3554", "FFD1E6", "F8C8DC"


def sakura_mats(s: Skin):
    s.mat("Marble", S_BLUSH, roughness=0.25)
    s.mat("Pink", S_PINK, roughness=0.2)
    s.mat("Soft", S_SOFT, roughness=0.2)
    s.mat("Plum", S_PLUM, roughness=0.35)
    s.mat("Brass", GOLD, metallic=0.9, roughness=0.3)
    s.mat("Glow", S_GLOW, emission=3.0)
    s.mat("Gem", "FF7EB9", emission=3.0)
    s.mat("Diamond", "FF5FAE", emission=3.0)  # glowing pink cut diamonds (Neon in game)
    s.mat("Ice", "FFE6F2", roughness=0.05)  # clear pale diamonds (Glass in game)


def gem(s: Skin, size: float, center):
    """A cut diamond (8 facets): pointed pavilion below, flat table on top. Hidden in the model; the game clones it."""
    r = size / 2
    o = c.lathe(f"{s.id}_Gem", [(0.0, -1.1 * r), (r, 0.0), (0.62 * r, 0.55 * r), (0.0, 0.55 * r)], steps=8)
    o.location = center
    s.add("Gem", o)


def cut_gem(s: Skin, part: str, size: float, center, facing: str = "up", tall: float = 1.0):
    """A cut diamond whose table (flat top) faces `facing` (up / down / front / back / left / right); tall stretches it
    along the vertical. On a face, its pointed back sinks into the body and only the crown stands out (0.55 x radius)."""
    r = size / 2
    o = c.lathe(f"{s.id}_{part}", [(0.0, -1.1 * r), (r, 0.0), (0.62 * r, 0.55 * r), (0.0, 0.55 * r)], steps=8)
    o.scale = (1, 1, tall) if facing in ("up", "down") else ((tall, 1, 1) if facing in ("left", "right") else (1, tall, 1))
    o.rotation_euler = {"up": (0, 0, math.radians(22.5)), "down": (math.pi, 0, 0), "front": (math.pi / 2, 0, 0),
                        "back": (-math.pi / 2, 0, 0), "left": (0, -math.pi / 2, 0), "right": (0, math.pi / 2, 0)}[facing]
    o.location = center
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    s.add(part, o)
    return o


def quad(s: Skin, part: str, pts, outward):
    """One flat 4-sided face (a diamond tile) facing `outward`."""
    p1, p2, p3 = pts[0], pts[1], pts[2]
    e1 = [p2[k] - p1[k] for k in range(3)]
    e2 = [p3[k] - p1[k] for k in range(3)]
    n = (e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0])
    if n[0] * outward[0] + n[1] * outward[1] + n[2] * outward[2] < 0:
        pts = list(reversed(pts))
    me = bpy.data.meshes.new(f"{s.id}_{part}_quad")
    me.from_pydata([tuple(p) for p in pts], [], [(0, 1, 2, 3)])
    me.update()
    ob = bpy.data.objects.new(f"{s.id}_{part}", me)
    bpy.context.collection.objects.link(ob)
    s.add(part, ob)


def harlequin(s: Skin, face: str, plane: float, u0: float, u1: float, z0: float, z1: float, cols: int, rows: int,
              tiles=("Pink", "Soft"), medallion: float = 0.0, tall: float = 1.3):
    """A harlequin diamond panel: pink / blush diamond tiles on berry-plum, glowing studs where the tiles meet, a gold
    frame, and (medallion > 0) a big cut diamond on a gold diamond plate in the middle."""
    nx, ny = {"front": (0, -1), "back": (0, 1), "left": (-1, 0), "right": (1, 0)}[face]
    lu, lz = u1 - u0, z1 - z0
    um, zm = (u0 + u1) / 2, (z0 + z1) / 2

    def at(u, z, off):
        n = plane + off
        return (u, ny * n, z) if face in ("front", "back") else (nx * n, u, z)

    def flat(part, su, sz, u, z, off, rot=0.0):
        if face in ("front", "back"):
            s.box(part, (su, 0.04, sz), at(u, z, off), rot_y=rot)
        else:
            s.box(part, (0.04, su, sz), at(u, z, off), rot_x=rot)

    flat("Plum", lu, lz, um, zm, 0.02)
    w, h = lu / cols, lz / rows
    for i in range(cols):
        for j in range(rows):
            cu, cz = u0 + (i + 0.5) * w, z0 + (j + 0.5) * h
            k = 0.92
            pts = [at(cu - w / 2 * k, cz, 0.045), at(cu, cz + h / 2 * k, 0.045), at(cu + w / 2 * k, cz, 0.045),
                   at(cu, cz - h / 2 * k, 0.045)]
            quad(s, tiles[(i + j) % len(tiles)], pts, (nx, ny, 0))
    for i in range(1, cols):
        for j in range(rows):
            flat("Glow", 0.09, 0.09, u0 + i * w, z0 + (j + 0.5) * h, 0.05, math.radians(45))
    wf = 0.08
    for (u, z), (su, sz) in (((um, z0 - wf / 2), (lu + 2 * wf, wf)), ((um, z1 + wf / 2), (lu + 2 * wf, wf)),
                             ((u0 - wf / 2, zm), (wf, lz)), ((u1 + wf / 2, zm), (wf, lz))):
        flat("Brass", su, sz, u, z, 0.06)
    if medallion > 0:
        plate = medallion * 1.15
        flat("Brass", plate, plate * tall, um, zm, 0.07, math.radians(45))
        cut_gem(s, "Diamond", medallion, at(um, zm, 0.06), face, tall=tall)


def diamond_stack(s: Skin, x: float, y: float, sizes_z, parts=("Diamond", "Ice")):
    """A column of upright cut diamonds on a vertical corner (points down), alternating glowing pink and clear."""
    for k, (size, z) in enumerate(sizes_z):
        cut_gem(s, parts[k % len(parts)], size, (x, y, z), "up", tall=1.35)


def stud_row(s: Skin, face: str, plane: float, u0: float, u1: float, z: float, step: float = 0.6, size: float = 0.12):
    """Glowing diamond studs along a band."""
    nx, ny = {"front": (0, -1), "back": (0, 1), "left": (-1, 0), "right": (1, 0)}[face]
    n = int((u1 - u0) / step)
    for i in range(n + 1):
        u = u0 + i * (u1 - u0) / max(1, n)
        if face in ("front", "back"):
            s.box("Glow", (size, 0.03, size), (u, ny * (plane + 0.02), z), rot_y=math.radians(45))
        else:
            s.box("Glow", (0.03, size, size), (nx * (plane + 0.02), u, z), rot_x=math.radians(45))


def sakura_part(seed: float, light: bool = False):
    """Rose-quartz facets: mostly pink, berry-plum shadows, blush highlights."""

    def pick(un, zn, k):
        v = math.sin(4.1 * un + 2.7 * zn + seed) + 0.5 * math.sin(6.3 * zn - 3.1 * un + seed * 1.9)
        if v > 0.9:
            return "Soft"
        if v < (-0.9 if light else -0.55):
            return "Plum"
        return "Pink"

    return pick


def sakura_panel(s: Skin, face: str, plane: float, u0: float, u1: float, z0: float, z1: float, cols: int, rows: int,
                 seed: int, light: bool = False, crosses: bool = False):
    """A faceted rose-quartz panel in a gold frame with glowing starlight diamond facets (and gold cross-stars)."""
    tri_panel(s, sakura_part(seed * 1.7, light), face, plane, u0, u1, z0, z1, cols, rows, seed)
    normal = {"front": (0, -1), "back": (0, 1), "left": (-1, 0), "right": (1, 0)}[face]
    w = 0.08
    um, zm = (u0 + u1) / 2, (z0 + z1) / 2
    lu, lz = u1 - u0, z1 - z0
    pieces = [((um, z0 - w / 2), (lu + 2 * w, w)), ((um, z1 + w / 2), (lu + 2 * w, w)),
              ((u0 - w / 2, zm), (w, lz)), ((u1 + w / 2, zm), (w, lz))]
    if crosses:
        for cu, cz in ((u0 + 0.22, z0 + 0.22), (u1 - 0.22, z0 + 0.22), (u0 + 0.22, z1 - 0.22), (u1 - 0.22, z1 - 0.22)):
            pieces.append(((cu, cz), (0.24, 0.06)))
            pieces.append(((cu, cz), (0.06, 0.24)))
    nn = plane + 0.06
    for (cu, cz), (su, sz) in pieces:
        if face in ("front", "back"):
            s.box("Brass", (su, 0.05, sz), (cu, normal[1] * nn, cz))
        else:
            s.box("Brass", (0.05, su, sz), (normal[0] * nn, cu, cz))
    import random

    rng = random.Random(seed * 37)
    for _ in range(max(5, int(lu * lz * 2.2))):
        cu, cz = rng.uniform(u0 + 0.15, u1 - 0.15), rng.uniform(z0 + 0.15, z1 - 0.15)
        sz = rng.choice((0.07, 0.09, 0.13))
        if face in ("front", "back"):
            s.box("Glow", (sz, 0.03, sz), (cu, normal[1] * (plane + 0.04), cz), rot_y=math.radians(45))
        else:
            s.box("Glow", (0.03, sz, sz), (normal[0] * (plane + 0.04), cu, cz), rot_x=math.radians(45))


def sakura_spot(s: Skin, x: float, y: float, size: float):
    """An item spot on the top: glowing border round a soft-pink inlay with small diamond inlays on the corners."""
    b = 0.1
    half = size / 2 - b / 2
    for dx, dy, sx, sy in ((0, -half, size, b), (0, half, size, b), (-half, 0, b, size - 2 * b), (half, 0, b, size - 2 * b)):
        s.box("Glow", (sx, sy, 0.01), (x + dx, y + dy, TOP - 0.005))
    s.box("Soft", (size - 2 * b, size - 2 * b, 0.01), (x, y, TOP - 0.006))
    for cx in (-1, 1):
        for cy in (-1, 1):
            s.box("Diamond", (0.26, 0.26, 0.01), (x + cx * (half - 0.36), y + cy * (half - 0.36), TOP - 0.005),
                  rot_z=math.radians(45))


def filigree_gem(s: Skin, face: str, plane: float, u: float, z: float, flip: int = 1, size: float = 0.22):
    """The sheet's gold filigree ornament, as a jewellery setting: a small pink cut diamond on a gold diamond plate with
    short gold arms either side, slightly swept (flip = which way they sweep)."""
    nx, ny = {"front": (0, -1), "back": (0, 1), "left": (-1, 0), "right": (1, 0)}[face]
    n = plane + 0.05
    plate = size * 1.9
    if face in ("front", "back"):
        s.box("Brass", (plate, 0.03, plate), (u, ny * n, z), rot_y=math.radians(45))
    else:
        s.box("Brass", (0.03, plate, plate), (nx * n, u, z), rot_x=math.radians(45))
    for du in (-1, 1):
        a = math.radians(12 * du * flip)
        cu = u + du * (plate * 0.5 + 0.18)
        if face in ("front", "back"):
            s.box("Brass", (0.36, 0.03, 0.05), (cu, ny * n, z), rot_y=-a)
            s.box("Glow", (0.07, 0.03, 0.07), (u + du * (plate * 0.5 + 0.4), ny * (n + 0.005), z - flip * du * 0.0),
                  rot_y=math.radians(45))
        else:
            s.box("Brass", (0.03, 0.36, 0.05), (nx * n, cu, z), rot_x=a)
            s.box("Glow", (0.03, 0.07, 0.07), (nx * (n + 0.005), u + du * (plate * 0.5 + 0.4), z),
                  rot_x=math.radians(45))
    center = (u, ny * (plane + 0.05), z) if face in ("front", "back") else (nx * (plane + 0.05), u, z)
    cut_gem(s, "Diamond", size, center, face, tall=1.3)


def starlight_gems(s: Skin, face: str, plane: float, u0: float, u1: float, z0: float, z1: float, count: int, seed: int):
    """A few small cut diamonds set into a faceted panel (the sheet's starlight diamond facets), pink and clear."""
    import random

    rng = random.Random(seed * 53)
    for k in range(count):
        u = rng.uniform(u0 + 0.3, u1 - 0.3)
        z = rng.uniform(z0 + 0.3, z1 - 0.3)
        size = rng.choice((0.18, 0.22, 0.28))
        nx, ny = {"front": (0, -1), "back": (0, 1), "left": (-1, 0), "right": (1, 0)}[face]
        center = (u, ny * (plane + 0.04), z) if face in ("front", "back") else (nx * (plane + 0.04), u, z)
        cut_gem(s, "Diamond" if k % 3 else "Ice", size, center, face, tall=1.2)


def gem_cluster(s: Skin, face: str, plane: float, u: float, z: float, big: float, tall: float, side: float = 0.0,
                side_gap: float = 0.0, setting: float = 0.18, setting_gap: float = 1.1):
    """The pedestal's centrepiece, for any face: a tall faceted rose-quartz gem with a gold diamond setting above and
    below it, and (side > 0) a smaller tall gem either side, like a jewellery cluster."""
    nx, ny = {"front": (0, -1), "back": (0, 1), "left": (-1, 0), "right": (1, 0)}[face]

    def at(uu, zz):
        n = plane + 0.05
        return (uu, ny * n, zz) if face in ("front", "back") else (nx * n, uu, zz)

    cut_gem(s, "Diamond", big, at(u, z), face, tall=tall)
    if side > 0:
        for du in (-1, 1):
            cut_gem(s, "Ice", side, at(u + du * side_gap, z), face, tall=tall * 0.8)
    filigree_gem(s, face, plane, u, z + setting_gap, flip=1, size=setting)
    filigree_gem(s, face, plane, u, z - setting_gap, flip=-1, size=setting)


def spire(s: Skin, x: float, y: float, base_z: float, height: float, width: float):
    """A crystal spire ("antenna") rising from a top corner: a gold collar, a tall thin rose-quartz crystal (glow), a
    smaller one leaning outward beside it, and a glowing pink cut diamond on the tip. Stands on the corner, clear of
    the item spots; the footprint rule still holds (it is inside the corner)."""
    s.box("Brass", (width * 1.6, width * 1.6, 0.12), (x, y, base_z + 0.06))
    crystal(s, "Glow", (x, y, base_z + height / 2), height, width, (0, 0), 0)
    out = (1 if x > 0 else -1, 1 if y > 0 else -1)
    crystal(s, "Glow", (x - out[0] * 0.08, y - out[1] * 0.08, base_z + height * 0.3), height * 0.5, width * 0.7,
            (out[0] * 0.7, out[1] * 0.7), 14)
    s.box("Brass", (width * 0.9, width * 0.9, 0.06), (x, y, base_z + height * 0.78))  # a gold ring up the spire
    cut_gem(s, "Diamond", width * 1.3, (x, y, base_z + height + width * 0.5), "down", tall=1.4)


def jewel_pillar(s: Skin, face: str, plane: float, u: float, z0: float, z1: float, part: str, width: float, count: int):
    """A pillar between panels: a gold strip down its middle set with small pink cut diamonds."""
    nx, ny = {"front": (0, -1), "back": (0, 1), "left": (-1, 0), "right": (1, 0)}[face]
    zm, h = (z0 + z1) / 2, z1 - z0
    s.box(part, (width, 0.1, h), (u, ny * (plane + 0.05), zm))
    s.box("Brass", (0.08, 0.03, h - 0.2), (u, ny * (plane + 0.11), zm))
    for k in range(count):
        zz = z0 + (k + 0.5) * h / count
        cut_gem(s, "Diamond", 0.17, (u, ny * (plane + 0.11), zz), face, tall=1.3)


def shelf_sakura():
    s = Skin("ShelfSakura")
    sakura_mats(s)
    L, D = 11.2, 4.2
    s.box("Marble", (L, D, 0.42), (0, 0, 0.21))
    s.box("Brass", (L - 0.2, D - 0.2, 0.08), (0, 0, 0.46))
    s.box("Plum", (L - 1.0, D - 0.4, 3.1), (0, 0, 0.5 + 3.1 / 2))
    s.box("Brass", (L - 0.2, D - 0.2, 0.09), (0, 0, 3.645))
    s.box("Marble", (L, D, 0.5), (0, 0, 3.69 + 0.5 / 2))  # 4.19; the flush spots make the top exactly 4.2
    for x in (-3.5, 0.0, 3.5):
        sakura_spot(s, x, 0.0, 2.8)
    fy = (D - 0.4) / 2
    # front: three faceted rose-quartz panels, each with the pedestal's gem cluster in the middle (Sean loved it)
    for i, x in enumerate((-3.55, 0.0, 3.55)):
        sakura_panel(s, "front", fy, x - 1.4, x + 1.4, 0.8, 3.25, 7, 6, seed=i + 31)
        gem_cluster(s, "front", fy, x, 2.02, 0.66, 2.5, side=0.4, side_gap=0.78, setting_gap=1.05)
    for x in (-1.775, 1.775):  # blush marble pillars set with a gold strip and small diamonds
        jewel_pillar(s, "front", fy, x, 0.55, 3.55, "Marble", 0.42, 4)
    stud_row(s, "front", (D - 0.2) / 2, -5.3, 5.3, 3.645, step=0.5, size=0.1)  # diamond studs on the top band
    stud_row(s, "front", (D - 0.2) / 2, -5.3, 5.3, 0.46, step=0.5, size=0.1)  # and on the plinth band
    for face in ("left", "right"):  # ends: marble panel in a gold frame with a single tall gem + settings
        x = (L - 1.0) / 2
        sx = -1 if face == "left" else 1
        s.box("Brass", (0.05, 3.0, 2.55), (sx * (x + 0.025), 0, 2.03))
        s.box("Marble", (0.08, 2.8, 2.35), (sx * (x + 0.04), 0, 2.03))
        gem_cluster(s, face, x + 0.04, 0.0, 2.02, 0.56, 2.4, setting=0.16, setting_gap=0.95)
    s.box("Plum", (L - 1.2, 0.06, 2.6), (0, fy + 0.03, 2.05))  # back (against the wall)
    for sx in (-1, 1):  # rose-quartz crystal wings on the four vertical corners (glow)
        for sy in (-1, 1):
            cx, cy = sx * (L / 2 - 0.42), sy * (D / 2 - 0.36)
            d = (sx * 0.7071, sy * 0.7071)
            crystal(s, "Glow", (cx, cy, 2.3), 3.0, 0.6, d, 4)
            crystal(s, "Glow", (cx, cy - sy * 0.42, 1.75), 1.9, 0.42, (sx * 0.3, -sy * 0.95), 12)
            crystal(s, "Glow", (cx - sx * 0.45, cy, 1.85), 1.7, 0.4, (-sx * 0.95, sy * 0.3), 12)
    for sx in (-1, 1):  # crystal spires ("antennae") on the four top corners, clear of the item spots
        for sy in (-1, 1):
            spire(s, sx * (L / 2 - 0.3), sy * (D / 2 - 0.3), TOP, 1.3, 0.26)
    gem(s, 1.0, (0, 0, 2.0))  # hidden inside the body
    sakura_crown(s, "Shelf")  # premium crown (2026-12-05)
    return s.build()


def pedestal_sakura():
    s = Skin("PedestalSakura")
    sakura_mats(s)
    W = 2.8
    s.box("Marble", (W, W, 0.42), (0, 0, 0.21))
    s.box("Brass", (2.6, 2.6, 0.1), (0, 0, 0.47))
    s.box("Plum", (2.3, 2.3, 2.9), (0, 0, 0.52 + 2.9 / 2))
    s.box("Brass", (2.55, 2.55, 0.1), (0, 0, 3.47))
    s.box("Marble", (W, W, 0.67), (0, 0, 3.52 + 0.67 / 2))  # 4.19
    sakura_spot(s, 0.0, 0.0, 2.8)
    for k, face in enumerate(("front", "back", "left", "right")):
        sakura_panel(s, face, 1.15, -0.62, 0.62, 0.75, 3.3, 3, 6, seed=k + 41)
        # the sheet's tall faceted rose-quartz gem in the middle of each side, gold filigree diamonds above and below
        nx, ny = {"front": (0, -1), "back": (0, 1), "left": (-1, 0), "right": (1, 0)}[face]
        n = 1.15 + 0.05
        center = (0, ny * n, 2.02) if face in ("front", "back") else (nx * n, 0, 2.02)
        cut_gem(s, "Diamond", 0.62, center, face, tall=2.7)
        filigree_gem(s, face, 1.15, 0.0, 3.12, flip=1, size=0.18)
        filigree_gem(s, face, 1.15, 0.0, 0.92, flip=-1, size=0.18)
    for sx in (-1, 1):  # rose-quartz crystal wings hugging the four vertical edges (glow)
        for sy in (-1, 1):
            cx, cy = sx * 1.16, sy * 1.16
            d = (sx * 0.7071, sy * 0.7071)
            crystal(s, "Glow", (cx, cy, 2.2), 2.4, 0.46, d, 4)
            crystal(s, "Glow", (cx, cy - sy * 0.3, 1.5), 1.3, 0.3, (sx * 0.3, -sy * 0.95), 12)
            crystal(s, "Glow", (cx - sx * 0.3, cy, 1.6), 1.2, 0.28, (-sx * 0.95, sy * 0.3), 12)
    for sx in (-1, 1):  # crystal spires ("antennae") on the four top corners, clear of the item in the middle
        for sy in (-1, 1):
            spire(s, sx * 1.22, sy * 1.22, TOP, 0.9, 0.2)
    gem(s, 0.6, (0, 0, 2.0))
    sakura_crown(s, "Pedestal")  # premium crown (2026-12-05)
    return s.build()


def cashier_sakura():
    s = Skin("CashierSakura")
    sakura_mats(s)
    s.mat("RoseGold", "B76E79", metallic=0.85, roughness=0.3)
    s.mat("Cream", "F4E6D6", roughness=0.5)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Glass", "F6C6DA", roughness=0.05)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    s.mat("Dark", "3A2236", roughness=0.6)
    y_f, yb = counter_shell(s, "Marble", "Plum", "Plum", "Brass", plinth_part="Dark", shelf_part="RoseGold")
    # front: faceted pink + blush panels with cross-stars, each with the pedestal's gem cluster in the middle
    for i, x in enumerate((-2.48, 0.0, 2.48)):
        sakura_panel(s, "front", -y_f, x - 1.08, x + 1.08, 0.6, 2.5, 6, 5, seed=i + 51, light=True, crosses=True)
        gem_cluster(s, "front", -y_f, x, 1.55, 0.5, 2.4, side=0.32, side_gap=0.58, setting=0.14, setting_gap=0.78)
    for x in (-1.24, 1.24):  # plum pillars set with a gold strip and small diamonds
        jewel_pillar(s, "front", -y_f, x, 0.4, 2.7, "Plum", 0.3, 3)
    stud_row(s, "front", CD / 2 - 0.03, -3.8, 3.8, 0.33, step=0.45, size=0.1)  # diamond studs on the plinth line
    for face in ("left", "right"):
        sakura_panel(s, face, CW / 2 - 0.1, -0.8, 0.8, 0.6, 2.5, 4, 5, seed=61 if face == "left" else 63, light=True)
        gem_cluster(s, face, CW / 2 - 0.1, 0.0, 1.55, 0.42, 2.3, setting=0.13, setting_gap=0.76)
    # glowing thin rim borders round the top (inside the 0.15 rim)
    for sy in (-1, 1):
        s.box("Glow", (CW + 0.24, 0.03, 0.06), (0, sy * (CD / 2 + 0.115), CH - 0.12))
    for sx in (-1, 1):
        s.box("Glow", (0.03, CD + 0.24, 0.06), (sx * (CW / 2 + 0.115), 0, CH - 0.12))
    for sx in (-1, 1):  # rose-quartz crystal wing shards on the outer corners
        for sy in (-1, 1):
            cx, cy = sx * (CW / 2 - 0.2), sy * (CD / 2 - 0.2)
            d = (sx * 0.7071, sy * 0.7071)
            crystal(s, "Glow", (cx, cy, 1.55), 2.3, 0.4, d, 3)
            crystal(s, "Glow", (cx, cy - sy * 0.3, 1.1), 1.3, 0.28, (sx * 0.3, -sy * 0.95), 10)
            crystal(s, "Glow", (cx - sx * 0.3, cy, 1.2), 1.2, 0.26, (-sx * 0.95, sy * 0.3), 10)
    # owner bays: pink-gold gift bags, a paper stack, crystal-clasped boxes, drawer with green bills
    for x, part in ((-3.0, "Pink"), (-2.35, "RoseGold")):
        s.box(part, (0.5, 0.4, 0.75), (x, yb, 1.6 + 0.375))
    for k in range(5):
        s.box("Receipt", (0.6, 0.5, 0.07), (-0.1 + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    for x in (-3.15, -2.15, -0.25):
        s.box("Plum", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
        s.box("RoseGold", (0.82, 0.72, 0.06), (x, yb, 0.62))
        cut_gem(s, "Diamond", 0.2, (x, yb + 0.36, 0.62), "back")
    s.box("RoseGold", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Brass", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    # rose-gold + cream register with gold star keys and a glowing pink screen, crystal fins; pink crystal tray
    register_set(s, {"base": "RoseGold", "trim": "Brass", "body": "Cream", "deck": "RoseGold", "keys": "Brass",
                     "pole": "RoseGold", "frame": "RoseGold", "screen": "Glow", "drawer": "RoseGold", "tray": "Pink",
                     "inset": "Soft", "bellbase": "Cream", "bell": "RoseGold", "bill": "Bill", "collar": "RoseGold"})
    for sx in (-1, 1):
        crystal(s, "Glow", (-2.3 + sx * 0.98, 0.0, CH + 0.5), 0.8, 0.22, (sx, 0), 15)
    cut_gem(s, "Diamond", 0.3, (-2.3, -0.55, CH + 0.55), "front")  # a diamond set in the register face
    for dx, part in ((-0.2, "Diamond"), (0.05, "Ice"), (0.3, "Diamond")):  # diamonds in the change tray
        cut_gem(s, part, 0.18, (0.3 + dx, 0.1 + dx * 0.3, CH + 0.16), "up")
    cut_gem(s, "Diamond", 0.16, (1.7, 0.1, CH + 0.45), "up")  # on the bell
    for k, (dx, dy, dz) in enumerate(((0, 0, 0.12), (0.1, 0.08, 0.2), (-0.1, -0.05, 0.22), (0.02, -0.1, 0.32))):
        cut_gem(s, "Diamond" if k % 2 == 0 else "Ice", 0.16, (3.15 + dx, -0.4 + dy, CH + dz), "up")  # tip jar
    for sx in (-1, 1):  # crystal spires ("antennae") on the four top corners
        for sy in (-1, 1):
            spire(s, sx * (CW / 2 - 0.2), sy * (CD / 2 - 0.2), CH, 1.1, 0.22)
    gem(s, 0.8, (0, -0.5, 1.5))
    sakura_crown(s, "Cashier")  # premium crown (2026-12-05)
    return s.build()


# ===== PREMIUM CROWNS (Relic / Mythic, Sean 2026-12-05: "make it feel better than legendary") =====
# Each Relic / Mythic piece gets a silhouette that rises above its top at the ENDS (the item spots stay clear: shelf spots
# reach x = +-4.9, so a shelf's crown lives in 4.95..5.6; a pedestal's at its four corners; a cashier's beside the register).
# The template carries FitHeight = 4.2 (shelf / pedestal) so the game fits the block, not the crown, to the piece.
#   Runic  : standing stones with a gold band and carved glowing runes, a floating rune crystal and a hovering capstone
#   Cosmic : gold orreries (a planet in a tilted ring with a moon) and crystal spires
#   Sakura : cherry-blossom branches rising from the ends, blossom clusters round the spires

def pseg(s: Skin, part: str, a, b, width: float):
    """A square rod from point a to point b (a branch segment)."""
    import mathutils

    va, vb = mathutils.Vector(a), mathutils.Vector(b)
    d = vb - va
    o = c.box(f"{s.id}_{part}", (width, width, d.length + width * 0.6), tuple((va + vb) / 2))
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    s.add(part, o)
    return o


def pball(s: Skin, part: str, r: float, center, seg_n: int = 8, rings: int = 5, scale=(1, 1, 1)):
    return s.add(part, c.sphere(f"{s.id}_{part}", r, center, scale=scale, segments=seg_n, rings=rings))


def standing_stone(s: Skin, x: float, y: float, z0: float, w: float, d: float, h: float, runes_on=("front", "back", "out"),
                   cap: bool = True):
    """Runic: a carved standing stone (slate, gold band, glowing rune on its faces), a floating rune crystal, a hovering capstone."""
    s.box("Brass", (w + 0.1, d + 0.1, 0.08), (x, y, z0 + 0.04))
    s.box("Body", (w, d, h), (x, y, z0 + 0.08 + h / 2))
    s.box("Body", (w * 0.78, d * 0.78, 0.26), (x, y, z0 + 0.08 + h + 0.13))  # tapered head
    s.box("Brass", (w + 0.04, d + 0.04, 0.06), (x, y, z0 + 0.08 + h * 0.3))  # gold band
    top = z0 + 0.08 + h + 0.26
    zr = z0 + 0.08 + h * 0.65
    out = 1 if x > 0 else -1
    for face in runes_on:  # a glyph: a stroke, two arms and a foot
        if face in ("front", "back"):
            fy = (-1 if face == "front" else 1) * (d / 2 + 0.02)
            s.box("Glow", (0.07, 0.04, h * 0.42), (x, y + fy, zr))
            s.box("Glow", (w * 0.5, 0.04, 0.06), (x + w * 0.08, y + fy, zr + h * 0.13))
            s.box("Glow", (w * 0.36, 0.04, 0.06), (x - w * 0.06, y + fy, zr - h * 0.02))
            s.box("Glow", (w * 0.3, 0.04, 0.06), (x, y + fy, zr - h * 0.21), rot_y=math.radians(30))
        else:
            fx = out * (w / 2 + 0.02)
            for k, dy in enumerate((-d * 0.25, d * 0.25)):
                s.box("Glow", (0.04, 0.07, h * 0.42), (x + fx, y + dy, zr))
                s.box("Glow", (0.04, d * 0.22, 0.06), (x + fx, y + dy + (0.04 if k else -0.04), zr + h * 0.13))
                s.box("Glow", (0.04, d * 0.18, 0.06), (x + fx, y + dy, zr - h * 0.12))
    crystal(s, "Glow", (x, y, top + 0.3), 0.44, w * 0.46, (0, 0), 0)  # floats: a gap under and over it
    if not cap:
        return top + 0.52  # a gate's lintel hovers here instead
    s.box("Dark", (w * 1.05, d * 0.95, 0.15), (x, y, top + 0.66))  # the hovering capstone
    s.box("Brass", (w * 0.6, d * 0.5, 0.03), (x, y, top + 0.75))
    return top + 0.75


def arc(x0: float, x1: float, y: float, z0: float, rise: float, n: int):
    """Points along a round arch over the back edge, from (x0, z0) up `rise` and down to (x1, z0)."""
    return [(x0 + (x1 - x0) * i / n, y, z0 + rise * math.sin(math.pi * i / n)) for i in range(n + 1)]


def runic_gate(s: Skin, x_half: float, y: float, z0: float, stone_w: float, stone_d: float, h: float):
    """Runic: a shrine gate over the back edge: two standing stones and a lintel hovering above them on rune crystals."""
    tops = [standing_stone(s, sx * x_half, y, z0, stone_w, stone_d, h, runes_on=("front", "out"), cap=False) for sx in (-1, 1)]
    zl = max(tops) + 0.04
    span = 2 * x_half + stone_w
    s.box("Dark", (span, stone_d * 0.7, 0.3), (0, y, zl + 0.15))  # the lintel
    s.box("Body", (span - 0.3, stone_d * 0.5, 0.12), (0, y, zl + 0.36))
    s.box("Brass", (span + 0.06, stone_d * 0.72, 0.05), (0, y, zl + 0.03))
    rune_band(s, "Glow", -x_half + 0.2, x_half - 0.2, y - stone_d * 0.35 - 0.01, zl + 0.15, height=0.2)
    for sx in (-1, 1):  # crystal finials on the lintel's ends
        crystal(s, "Glow", (sx * (x_half + 0.05), y, zl + 0.62), 0.42, stone_w * 0.4, (sx, 0), 10)


def runic_crown(s: Skin, kind: str):
    if kind == "Shelf":
        runic_gate(s, 5.27, 1.35, TOP, 0.56, 1.2, 1.45)
        # gold edging round the front panels (the dark slab read flat from across the shop)
        fy = -(4.2 - 0.4) / 2 - 0.04
        for x in (-3.55, 0.0, 3.55):
            for z in (0.8, 3.1):
                s.box("Brass", (2.94, 0.04, 0.06), (x, fy - 0.03, z))
            for dx in (-1.47, 1.47):
                s.box("Brass", (0.06, 0.04, 2.36), (x + dx, fy - 0.03, 1.95))
    elif kind == "Pedestal":
        runic_gate(s, 1.12, 1.12, TOP, 0.34, 0.5, 0.8)
        for sx in (-1, 1):  # short rune posts on the front corners
            x, y = sx * 1.2, -1.2
            s.box("Brass", (0.36, 0.36, 0.06), (x, y, TOP + 0.03))
            s.box("Body", (0.28, 0.28, 0.5), (x, y, TOP + 0.31))
            s.box("Glow", (0.04, 0.04, 0.3), (x, y - 0.15, TOP + 0.3))
            crystal(s, "Glow", (x, y, TOP + 0.8), 0.34, 0.16, (0, 0), 0)
        # a gold rune-ring frame round each face's channel
        for k in range(4):
            ang = k * math.pi / 2
            ca, sa = math.cos(ang), math.sin(ang)

            def at(u, v, z):
                return (u * ca + v * sa, u * sa - v * ca, z)

            for z in (0.62, 3.38):
                s.box("Brass", (1.2, 0.04, 0.06), at(0, 1.24, z), rot_z=ang)
    else:  # cashier: a stone at each end on the owner half, clear of the register and the tip jar
        for sx in (-1, 1):
            standing_stone(s, sx * (CW / 2 - 0.3), 0.55, CH, 0.44, 0.8, 1.25, runes_on=("front", "out"))


def orrery(s: Skin, x: float, y: float, z0: float, h: float, r: float):
    """Cosmic: a gold orrery: a disc foot, a thin post, a colour-shifting planet in a tilted gold ring with a starlight moon."""
    cyl(s, "Brass", r * 0.85, 0.08, (x, y, z0 + 0.04), verts=14)
    cyl(s, "Brass", 0.05, h, (x, y, z0 + h / 2), verts=8)
    zc = z0 + h + r * 0.75
    pball(s, "NebulaCore", r * 0.68, (x, y, zc), seg_n=14, rings=8)
    s.add("Brass", c.torus(f"{s.id}_Brass", r, 0.03, (x, y, zc), (math.radians(68), math.radians(18), 0), 28, 6))
    s.add("Star", c.torus(f"{s.id}_Star", r * 1.32, 0.015, (x, y, zc), (math.radians(60), math.radians(-24), 0), 28, 4))
    pball(s, "Star", 0.07, (x + r * 0.2, y - r * 1.25, zc + 0.12), seg_n=8, rings=5)
    pball(s, "Glow", 0.05, (x - r * 0.25, y + r * 1.28, zc - 0.1), seg_n=8, rings=5)
    return zc


def cosmic_spire(s: Skin, x: float, y: float, z0: float, length: float, width: float):
    out = (1 if x > 0 else -1, 1 if y > 0 else -1)
    s.box("Brass", (width * 1.7, width * 1.7, 0.08), (x, y, z0 + 0.04))
    crystal(s, "Glow", (x, y, z0 + length / 2), length, width, (out[0] * 0.7, out[1] * 0.7), 5)
    crystal(s, "Glow", (x - out[0] * 0.06, y - out[1] * 0.06, z0 + length * 0.28), length * 0.45, width * 0.7,
            (out[0] * 0.7, out[1] * 0.7), 18)
    pball(s, "Star", width * 0.32, (x + out[0] * length * 0.04, y + out[1] * length * 0.04, z0 + length + 0.08))


def orbit_arc(s: Skin, x_half: float, y: float, z0: float, rise: float, n: int, planet: float):
    """Cosmic: a gold orbit arc over the back edge, set with starlight beads, a planet at its crown."""
    pts = arc(-x_half, x_half, y, z0, rise, n)
    for a, b in zip(pts, pts[1:]):
        pseg(s, "Brass", a, b, 0.07)
    for i, p in enumerate(pts[1:-1]):
        pball(s, "Star" if i % 2 == 0 else "Glow", 0.07 if i % 2 == 0 else 0.055, (p[0], p[1] - 0.05, p[2]))
    top = pts[n // 2]
    pball(s, "NebulaCore", planet, (top[0], top[1], top[2] + planet * 0.9), seg_n=14, rings=8)
    s.add("Brass", c.torus(f"{s.id}_Brass", planet * 1.55, 0.03, (top[0], top[1], top[2] + planet * 0.9),
                           (math.radians(70), math.radians(15), 0), 28, 6))


def cosmic_crown(s: Skin, kind: str):
    if kind == "Shelf":
        orbit_arc(s, 5.25, 1.8, TOP + 0.05, 2.0, 16, 0.3)
        for sx in (-1, 1):
            orrery(s, sx * 5.25, 0.0, TOP, 1.15, 0.36)
            cosmic_spire(s, sx * 5.3, -1.78, TOP, 1.25, 0.26)
    elif kind == "Pedestal":
        orbit_arc(s, 1.2, 1.25, TOP + 0.05, 1.55, 8, 0.2)
        for sx in (-1, 1):
            cosmic_spire(s, sx * 1.22, -1.22, TOP, 0.95, 0.2)
            pball(s, "Brass", 0.1, (sx * 1.2, 1.25, TOP + 0.08))
    else:
        orrery(s, CW / 2 - 0.32, 0.62, CH, 1.0, 0.34)
        for sy in (-1, 1):
            cosmic_spire(s, -(CW / 2 - 0.22), sy * (CD / 2 - 0.25), CH, 1.05, 0.22)


def blossom(s: Skin, center, r: float, k: int = 0):
    """A five-petal sakura blossom (pink / blush petals round a glowing heart)."""
    x, y, z = center
    for i in range(5):
        a = i * 2 * math.pi / 5 + k * 0.6
        part = "Pink" if (i + k) % 3 else "Soft"
        pball(s, part, r * 0.58, (x + math.cos(a) * r * 0.62, y + math.sin(a) * r * 0.62, z + 0.02 * math.sin(a * 3)),
             seg_n=5, rings=3, scale=(1, 1, 0.55))
    pball(s, "Glow", r * 0.32, (x, y, z + r * 0.12), seg_n=5, rings=3)


def blossom_branch(s: Skin, x: float, y: float, z0: float, h: float, lean: float, k: int = 0):
    """A curving plum branch rising from (x, y, z0), with side twigs and blossom clusters; lean = sideways drift in y."""
    pts = [(x, y, z0), (x, y + lean * 0.25, z0 + h * 0.35), (x, y + lean * 0.7, z0 + h * 0.7), (x, y + lean, z0 + h)]
    for a, b in zip(pts, pts[1:]):
        pseg(s, "Plum", a, b, 0.11)
    twigs = [(pts[1], (x, y - lean * 0.45, z0 + h * 0.6)), (pts[2], (x, y + lean * 1.25, z0 + h * 0.85))]
    for a, b in twigs:
        pseg(s, "Plum", a, b, 0.07)
    for i, (cx, cy, cz) in enumerate([pts[3], twigs[0][1], twigs[1][1], pts[2]]):
        r = 0.24 if i == 0 else 0.19
        blossom(s, (cx, cy, cz + 0.08), r, k + i)
        blossom(s, (cx + 0.12 * (1 if i % 2 else -1), cy + 0.14, cz - 0.1), r * 0.75, k + i + 2)
    s.box("Brass", (0.24, 0.24, 0.06), (x, y, z0 + 0.03))


def blossom_arch(s: Skin, x_half: float, y: float, z0: float, rise: float, n: int, r: float, k: int = 0):
    """Sakura: a cherry branch arching over the back edge, thick at the feet, heavy with blossoms."""
    pts = arc(-x_half, x_half, y, z0, rise, n)
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        edge = min(i, n - 1 - i)
        pseg(s, "Plum", a, b, 0.15 if edge == 0 else (0.11 if edge < 3 else 0.08))
    for i, p in enumerate(pts[1:-1]):
        jitter = 0.18 * math.sin(i * 2.3 + k)
        blossom(s, (p[0], p[1] - 0.1, p[2] + 0.08 + jitter * 0.4), r, k + i)
        if i % 2 == 0:  # a spray of smaller ones hanging forward and up
            blossom(s, (p[0] + 0.15, p[1] - 0.32, p[2] - 0.12), r * 0.72, k + i + 3)
            blossom(s, (p[0] - 0.12, p[1] + 0.05, p[2] + 0.28), r * 0.65, k + i + 5)
    for sx in (-1, 1):
        s.box("Brass", (0.3, 0.3, 0.06), (sx * x_half, y, z0 + 0.03))


def sakura_crown(s: Skin, kind: str):
    if kind == "Shelf":
        blossom_arch(s, 5.2, 1.7, TOP, 2.0, 14, 0.34, k=1)
        for sx in (-1, 1):
            blossom_branch(s, sx * 5.22, -0.55, TOP, 1.2, 0.5, k=2 if sx > 0 else 4)
    elif kind == "Pedestal":
        for i, (sx, sy) in enumerate(((-1, -1), (1, -1))):  # blossoms round the front spires' feet
            blossom(s, (sx * 1.2, sy * 1.2, TOP + 0.12), 0.17, i)
        blossom_arch(s, 1.15, 1.18, TOP, 1.5, 7, 0.26, k=2)
    else:
        blossom_branch(s, CW / 2 - 0.3, 0.75, CH, 1.5, -0.55, k=1)
        blossom_branch(s, -(CW / 2 - 0.3), 0.75, CH, 1.25, -0.5, k=4)


# ===== KITSUNE SHRINE (Mythic set, Sean's sheets "Kitsune-*-skin.png" + renders "*-kitsuneskin.png", 2026-11-25) =====
# The look follows the renders, the details follow the sheets. Everything is faceted low-poly like the designs: shapes
# are convex hulls of hand-placed points (flat faces, no smoothing), so a fox head is ~100 triangles.

K_CREAM, K_TEAL, K_CORAL, K_GOLD, K_GLOW = "F5EBD6", "1F7A7A", "D2694A", "E3B23C", "FF9E6D"


def kitsune_mats(s: Skin):
    s.mat("Cream", K_CREAM, roughness=0.55)
    s.mat("Teal", K_TEAL, roughness=0.5)
    s.mat("Coral", K_CORAL, roughness=0.55)
    s.mat("CoralDark", "A84A32", roughness=0.6)
    s.mat("Gold", K_GOLD, metallic=0.85, roughness=0.3)
    s.mat("Ink", "4A1E14", roughness=0.7)
    s.mat("Glow", K_GLOW, emission=0.8)


def hull(s: Skin, part: str, pts):
    """A solid with flat faces wrapped round the points (convex hull), in world space."""
    import bmesh

    bm = bmesh.new()
    for p in pts:
        bm.verts.new(p)
    res = bmesh.ops.convex_hull(bm, input=bm.verts[:])
    loose = list({v for v in res.get("geom_interior", []) + res.get("geom_unused", []) if isinstance(v, bmesh.types.BMVert)})
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    me = bpy.data.meshes.new(f"{s.id}_{part}_hull")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(f"{s.id}_{part}", me)
    bpy.context.collection.objects.link(obj)
    s.add(part, obj)
    return obj


def _mirror(pts):
    """Points given for the right half (x >= 0): adds the left copies."""
    out = list(pts)
    for x, y, z in pts:
        if x > 1e-6:
            out.append((-x, y, z))
    return out


# the head, in head units (about 1 wide, snout toward -Y, ears up): centre line + right side, mirrored
FOX_HEAD = _mirror([
    (0, -0.70, -0.20), (0, -0.50, -0.01), (0, -0.30, 0.20), (0, -0.02, 0.30), (0, 0.30, 0.05),  # nose .. back
    (0, -0.52, -0.33), (0, -0.05, -0.38),  # chin, throat
    (0.12, -0.56, -0.17), (0.10, -0.46, -0.31),  # muzzle
    (0.25, -0.30, 0.05), (0.30, -0.10, 0.21),  # eye line, temple
    (0.47, -0.10, -0.17), (0.27, -0.22, -0.33),  # cheek tuft, jaw
    (0.31, 0.20, -0.10), (0.20, 0.10, 0.27),  # back of the head
])
FOX_EAR = [(0.06, -0.16, 0.22), (0.43, -0.04, 0.11), (0.28, 0.13, 0.20), (0.14, 0.04, 0.29), (0.33, -0.10, 0.80)]
# the guardian (shelf / pedestal): a longer, narrower snout, sharper chin, wider cheeks: a heart-shaped mask
FOX_HEAD_LONG = _mirror([
    (0, -0.88, -0.25), (0, -0.60, -0.06), (0, -0.33, 0.19), (0, -0.02, 0.30), (0, 0.30, 0.05),  # nose .. back
    (0, -0.66, -0.35), (0, -0.05, -0.36),  # chin, throat
    (0.09, -0.70, -0.21), (0.07, -0.58, -0.33),  # muzzle (narrow)
    (0.23, -0.34, 0.06), (0.30, -0.12, 0.22),  # brow line, temple
    (0.50, -0.12, -0.10), (0.19, -0.38, -0.30),  # cheek tuft, jaw (narrow: a V-shaped mask)
    (0.31, 0.20, -0.10), (0.20, 0.10, 0.27),  # back of the head
])
FOX_EAR_WIDE = [(0.05, -0.18, 0.22), (0.47, -0.06, 0.05), (0.30, 0.14, 0.16), (0.14, 0.04, 0.28), (0.37, -0.12, 0.84)]


def _decal_frame(bvh, x: float, z: float):
    """Where a mark goes on the head's face: the surface point straight in front of (x, z), and its normal."""
    import mathutils

    loc, normal, _, _ = bvh.ray_cast(mathutils.Vector((x, -5.0, z)), mathutils.Vector((0, 1, 0)))
    if loc is None:
        return None
    n = normal.normalized()
    r = mathutils.Vector((0, 0, 1)).cross(n)
    r = r.normalized() if r.length > 1e-6 else mathutils.Vector((1, 0, 0))
    return loc, n, r, n.cross(r).normalized()


def _plate(frame, w: float, h: float, depth: float, roll_deg: float = 0.0):
    """Corner points of a thin plate lying on the surface (half sunk in), rotated roll_deg in the surface."""
    import mathutils

    loc, n, r, u = frame
    q = mathutils.Quaternion(n, math.radians(roll_deg))
    r, u = q @ r, q @ u
    pts = []
    for t in (-depth * 0.6, depth):
        for a in (-0.5, 0.5):
            for b in (-0.5, 0.5):
                pts.append(loc + n * t + r * (w * a) + u * (h * b))
    return pts


def fox_head(s: Skin, M, style: str = "coral", diamond: bool = False):
    """A faceted kitsune head. M = world matrix (place, turn, scale; head units ~1 wide). style "coral" = the shelf /
    pedestal guardian (coral, slanted ink eye slits, darker inner ears); "cream" = the cashier's smiling fox (cream face,
    coral ears, closed happy eyes). diamond = the gold mark on the forehead (pedestal medallion)."""
    import bmesh
    import mathutils
    from mathutils.bvhtree import BVHTree

    inari = style == "inari"  # Kitsune Secret v2: white porcelain mask, red markings (2026-12-05)
    face_part = "Fox" if inari else ("Coral" if style == "coral" else "Cream")
    ear_part = "Fox" if inari else "Coral"
    inner_part = "Mark" if inari else ("CoralDark" if style == "coral" else "Cream")
    world = lambda pts: [M @ mathutils.Vector(p) for p in pts]  # noqa: E731

    head_pts = FOX_HEAD_LONG if style in ("coral", "inari") else FOX_HEAD
    ear_pts = FOX_EAR_WIDE if style in ("coral", "inari") else FOX_EAR
    if style in ("coral", "inari"):  # the guardian mask is taller than it is wide (the designs): stretch it, ears ride up with it
        head_pts = [(x, y, z * 1.22) for x, y, z in head_pts]
        ear_pts = [(x, y, z + 0.07) for x, y, z in ear_pts]
    hull(s, face_part, world(head_pts))
    for sx in (1, -1):
        ear = [(sx * x, y, z) for x, y, z in ear_pts]
        hull(s, ear_part, world(ear))
        # inner ear: a thin plate on the ear's front face, a little smaller and lower than the tip
        a, b, tip = (mathutils.Vector(ear[0]), mathutils.Vector(ear[1]), mathutils.Vector(ear[4]))
        n = (b - a).cross(tip - a).normalized()
        if n.y > 0:
            n = -n
        mid = (a + b + tip) / 3
        inner = [mid + (p - mid) * 0.74 + n * 0.012 for p in (a, b, tip - (tip - mid) * 0.08)]
        hull(s, inner_part, world(inner + [p + n * 0.03 for p in inner]))

    # marks on the face, found by casting onto the head itself (so they sit on its facets)
    bm = bmesh.new()
    for p in head_pts:
        bm.verts.new(p)
    bmesh.ops.convex_hull(bm, input=bm.verts[:])
    bvh = BVHTree.FromBMesh(bm)
    for sx in (1, -1):
        if inari:  # a black eye slit inside a red sweep, a red cheek stroke
            f = _decal_frame(bvh, sx * 0.17, 0.05)
            if f:
                hull(s, "Mark", world(_plate(f, 0.3, 0.09, 0.025, roll_deg=sx * 24)))
                hull(s, "Ink", world(_plate(f, 0.17, 0.035, 0.045, roll_deg=sx * 24)))
            f = _decal_frame(bvh, sx * 0.24, -0.12)
            if f:
                hull(s, "Mark", world(_plate(f, 0.16, 0.04, 0.025, roll_deg=sx * -30)))
        elif style == "coral":
            f = _decal_frame(bvh, sx * 0.17, 0.05)  # almond eye slit, outer end up
            if f:
                hull(s, "Ink", world(_plate(f, 0.21, 0.04, 0.03, roll_deg=sx * 22)))
                hull(s, "Ink", world(_plate(f, 0.1, 0.06, 0.03, roll_deg=sx * 22)))  # fuller in the middle
        else:
            for k in (1, -1):  # closed smiling eye: a little upside-down V
                f = _decal_frame(bvh, sx * 0.19 + k * 0.045, 0.07)
                if f:
                    hull(s, "Ink", world(_plate(f, 0.1, 0.035, 0.03, roll_deg=-k * 32)))
    if inari:  # the red flame mark on the forehead, a gold dot under it
        f = _decal_frame(bvh, 0.0, 0.2)
        if f:
            hull(s, "Mark", world(_plate(f, 0.07, 0.2, 0.03)))
        f = _decal_frame(bvh, 0.0, 0.07)
        if f:
            hull(s, "Gold", world(_plate(f, 0.06, 0.06, 0.04, roll_deg=45)))
    f = _decal_frame(bvh, 0.0, -0.3 if style in ("coral", "inari") else -0.205)  # nose tip
    if f:
        hull(s, "Ink", world(_plate(f, 0.09, 0.06, 0.04)))
    if diamond:
        f = _decal_frame(bvh, 0.0, 0.2)  # the medallion mark: a gold diamond with a small flame each side
        if f:
            hull(s, "Gold", world(_plate(f, 0.12, 0.12, 0.05, roll_deg=45)))
        for sx in (1, -1):
            f = _decal_frame(bvh, sx * 0.085, 0.18)
            if f:
                hull(s, "Gold", world(_plate(f, 0.04, 0.11, 0.04, roll_deg=sx * 28)))
    bm.free()


def _fpt(face: str, plane: float, u: float, z: float, out: float = 0.0):
    """A point on a side face: u = across the face as seen from outside (left -> right), out = distance in front of it."""
    if face == "front":
        return (u, -(plane + out), z)
    if face == "back":
        return (-u, plane + out, z)
    if face == "left":
        return (-(plane + out), -u, z)
    return (plane + out, u, z)


def fplate(s: Skin, part: str, face: str, plane: float, pts, thick: float, out0: float = 0.0):
    """A flat convex shape (2D points u, z) standing proud of a side face."""
    hull(s, part, [_fpt(face, plane, u, z, out0) for u, z in pts] + [_fpt(face, plane, u, z, out0 + thick) for u, z in pts])


def frect(s: Skin, part: str, face: str, plane: float, u0: float, u1: float, z0: float, z1: float, thick: float, out0: float = 0.0):
    fplate(s, part, face, plane, ((u0, z0), (u1, z0), (u1, z1), (u0, z1)), thick, out0)


def fbar(s: Skin, part: str, face: str, plane: float, a, b, width: float, thick: float, out0: float = 0.0):
    """A thin bar from 2D point a to b on a face (scroll arms are chains of these)."""
    (u0, z0), (u1, z1) = a, b
    du, dz = u1 - u0, z1 - z0
    ln = math.hypot(du, dz) or 1.0
    nu, nz = -dz / ln * width / 2, du / ln * width / 2
    fplate(s, part, face, plane, ((u0 + nu, z0 + nz), (u1 + nu, z1 + nz), (u1 - nu, z1 - nz), (u0 - nu, z0 - nz)), thick, out0)


def fdisc(s: Skin, part: str, face: str, plane: float, u: float, z: float, r: float, thick: float, out0: float = 0.0, n: int = 14):
    fplate(s, part, face, plane, [(u + r * math.cos(2 * math.pi * k / n), z + r * math.sin(2 * math.pi * k / n)) for k in range(n)], thick, out0)


def kitsune_scroll(s: Skin, face: str, plane: float, u: float, z: float, flip: int = 1, size: float = 1.0, out0: float = 0.03):
    """The sheet's gold filigree: a diamond in the middle and a curling arm each side (flip -1 = curls downward)."""
    k = size
    fplate(s, "Gold", face, plane, ((u, z - 0.09 * k), (u + 0.07 * k, z), (u, z + 0.09 * k), (u - 0.07 * k, z)), 0.04, out0)
    for sx in (1, -1):
        pts = []
        for i in range(8):  # out along the arm, then a tight curl back
            t = i / 7
            ang = math.pi * 1.6 * t
            rad = 0.13 * k * (1 - 0.55 * t)
            pts.append((u + sx * (0.08 * k + 0.16 * k * t + rad * math.sin(ang) * 0.6), z + flip * (rad * (1 - math.cos(ang)) * 0.55)))
        for a, b in zip(pts, pts[1:]):
            fbar(s, "Gold", face, plane, a, b, 0.035 * k, 0.035, out0)


def spirit_flame(s: Skin, face: str, plane: float, u: float, z0: float, h: float, w: float, out0: float = 0.02):
    """A glowing spirit flame: a tall middle tongue, a tongue leaning out each side, and a pale core (Glow -> Neon)."""
    fplate(s, "Glow", face, plane, ((u - w * 0.22, z0), (u + w * 0.22, z0), (u + w * 0.42, z0 + h * 0.3), (u + w * 0.2, z0 + h * 0.65),
                                    (u, z0 + h), (u - w * 0.2, z0 + h * 0.65), (u - w * 0.42, z0 + h * 0.3)), 0.03, out0)
    for sx in (1, -1):
        fplate(s, "Glow", face, plane, ((u + sx * w * 0.2, z0), (u + sx * w * 0.5, z0 + h * 0.08), (u + sx * w * 0.62, z0 + h * 0.4),
                                        (u + sx * w * 0.66, z0 + h * 0.68), (u + sx * w * 0.32, z0 + h * 0.3)), 0.03, out0)
    fplate(s, "GlowCore", face, plane, ((u - w * 0.1, z0 + h * 0.05), (u + w * 0.1, z0 + h * 0.05), (u + w * 0.18, z0 + h * 0.3),
                                        (u, z0 + h * 0.6), (u - w * 0.18, z0 + h * 0.3)), 0.03, out0 + 0.02)


def spirit_tail(s: Skin, sx: int, sy: int, corner: float, z0: float, z1: float, wrap_deg: float = 170.0, width: float = 0.62):
    """A coral spirit tail twisting round a vertical corner (sheet: "curled spirit-tail reliefs"), with a gold stripe.
    Pointed at both ends, widest in the middle; it starts on one face and ends on the other."""
    base = math.atan2(sy, sx)
    n = 18
    sections = []
    for i in range(n + 1):
        t = i / n
        phi = base + math.radians(-wrap_deg / 2 + wrap_deg * t) * (1 if sx * sy > 0 else -1)
        radial = (math.cos(phi), math.sin(phi))
        tang = (-radial[1], radial[0])
        w = width * (math.sin(math.pi * t) ** 0.75) + 0.02
        r0 = 0.07
        cx, cy = sx * corner + radial[0] * r0, sy * corner + radial[1] * r0
        z = z0 + (z1 - z0) * t
        lift = w * 0.22  # the tail's flat face tips up a little, like the twisted ribbon in the render
        sections.append([(cx + tang[0] * w / 2, cy + tang[1] * w / 2, z + lift), (cx - tang[0] * w / 2, cy - tang[1] * w / 2, z - lift),
                         (cx + radial[0] * 0.14, cy + radial[1] * 0.14, z), (cx - radial[0] * 0.04, cy - radial[1] * 0.04, z)])
        sections[-1].append(((cx + radial[0] * 0.1, cy + radial[1] * 0.1, z), tang, w, lift))
    for a, b in zip(sections, sections[1:]):
        hull(s, "Coral", a[:4] + b[:4])
        # the gold stripe: a thin band along the upper edge of the tail, just proud of it
        if a[4][2] > 0.1 and b[4][2] > 0.1:
            for lo, hi in ((0.2, 0.3), (-0.38, -0.3)):  # two gold stripes running along the ribbon
                stripe = []
                for sec in (a, b):
                    (px, py, pz), tang, w, lift = sec[4]
                    for off in (lo, hi):
                        stripe.append((px + tang[0] * w * off, py + tang[1] * w * off, pz + lift * off * 2 + 0.012))
                        stripe.append((px + tang[0] * w * off, py + tang[1] * w * off, pz + lift * off * 2 + 0.05))
                hull(s, "Gold", stripe)


def pedestal_kitsune():
    """Sheet "Kitsune-pedestal-skin.png" (details) + render "Pedestal-kitsuneskin.png" (look)."""
    import mathutils

    s = Skin("PedestalKitsune")
    kitsune_mats(s)
    s.mat("GlowCore", "FFF2CC", emission=0.8)
    _pedestal_kitsune_body(s)
    return s.build()


def _pedestal_kitsune_body(s: Skin):
    """Everything of the Kitsune pedestal (sheet + render); used by the Secret version too."""
    import mathutils

    W, P = 2.8, 1.15  # footprint; the column's faces are at +-P
    # base: a wide cream plinth with a small step, gold band
    s.box("Cream", (W, W, 0.3), (0, 0, 0.15))
    s.box("Cream", (2.66, 2.66, 0.1), (0, 0, 0.35))
    s.box("Gold", (2.5, 2.5, 0.06), (0, 0, 0.43))
    # column + top: gold band, cream molding, gold band, the cap (top at 4.19; the flush top pieces make it exactly 4.2)
    s.box("Cream", (2 * P, 2 * P, 3.16), (0, 0, 0.46 + 1.58))
    s.box("Gold", (2.46, 2.46, 0.06), (0, 0, 3.65))
    s.box("Cream", (2.56, 2.56, 0.1), (0, 0, 3.73))
    s.box("Gold", (2.7, 2.7, 0.06), (0, 0, 3.81))
    s.box("Cream", (2.76, 2.76, 0.35), (0, 0, 3.84 + 0.175))
    # top: thin teal ring and a gold frame round the one item spot, all flush at Z = 4.2
    for part, r_in, r_out in (("Teal", 1.13, 1.27), ("Gold", 1.02, 1.13)):
        for sgn in (1, -1):
            s.box(part, (2 * r_out, r_out - r_in, 0.02), (0, sgn * (r_in + r_out) / 2, TOP - 0.01))
            s.box(part, (r_out - r_in, 2 * r_in, 0.02), (sgn * (r_in + r_out) / 2, 0, TOP - 0.01))
    s.box("Cream", (2.04, 2.04, 0.02), (0, 0, TOP - 0.01))
    # the four sides: teal panel in a gold frame, gold scrolls top and bottom, spirit flames (glow)
    for face in ("front", "back", "left", "right"):
        frect(s, "Gold", face, P, -0.8, 0.8, 0.66, 3.5, 0.02)
        frect(s, "Teal", face, P, -0.74, 0.74, 0.72, 3.44, 0.03)
        kitsune_scroll(s, face, P, 0.0, 3.2, flip=-1, size=2.2, out0=0.05)
        kitsune_scroll(s, face, P, 0.0, 0.95, flip=1, size=2.2, out0=0.05)
    # sheet front view: molten spirit flames under the medallion, front only (they are the skin's glow)
    spirit_flame(s, "front", P, 0.0, 1.12, 0.78, 0.8, out0=0.05)
    # front: the guardian medallion (gold ring, teal inside, a flattened fox mask with the gold forehead mark)
    # the guardian medallion: a tall gold oval, teal inside
    fplate(s, "Gold", "front", P, [(0.44 * math.cos(2 * math.pi * k / 18), 2.5 + 0.55 * math.sin(2 * math.pi * k / 18)) for k in range(18)], 0.05, 0.03)
    fplate(s, "Teal", "front", P, [(0.36 * math.cos(2 * math.pi * k / 18), 2.5 + 0.47 * math.sin(2 * math.pi * k / 18)) for k in range(18)], 0.03, 0.06)
    kitsune_scroll(s, "front", P, 0.0, 2.08, flip=1, size=0.7, out0=0.09)  # the paw-crest swirl under the mask
    M = mathutils.Matrix.Translation(_fpt("front", P, 0.0, 2.52, 0.16)) @ mathutils.Matrix.Diagonal((0.62, 0.2, 0.62, 1.0))
    fox_head(s, M, "coral", diamond=True)
    # spirit tails twisting round the four vertical corners
    for sx in (-1, 1):
        for sy in (-1, 1):
            spirit_tail(s, sx, sy, P, 0.7, 3.35)
    # guardian heads on the four top corners, looking out diagonally (ears up, inside the 0.15 overhang)
    for sx in (-1, 1):
        for sy in (-1, 1):
            turn = math.atan2(sx, -sy)
            M = (mathutils.Matrix.Translation((sx * 1.1, sy * 1.1, TOP + 0.26)) @ mathutils.Matrix.Rotation(turn, 4, "Z")
                 @ mathutils.Matrix.Scale(0.62, 4))
            fox_head(s, M, "coral")


def kitsune_head_test():
    """Review piece: the coral guardian head (with the forehead diamond) and the cashier's cream head."""
    import mathutils

    s = Skin("KitsuneHead")
    kitsune_mats(s)
    for x, style in ((-1.0, "coral"), (1.0, "cream")):
        M = mathutils.Matrix.Translation((x, 0, 2.0)) @ mathutils.Matrix.Scale(1.4, 4)
        fox_head(s, M, style, diamond=(style == "coral"))
    return s.build()


# ===== KITSUNE SHRINE: SECRET tier, v2 (Sean 2026-12-05: "remodel everything ... don't follow the reference ... a nine-tails aura") =====
# A night shrine to the nine-tailed fox, not the sheets: white plaster walls in a vermilion post-and-beam frame, a black lacquer
# cap, gold fittings, blue kitsune-bi (fox fire) glowing in the panels. The hero on every piece is a white porcelain KYUBI (seated
# nine-tailed fox: red bib, gold bell, a fox-fire jewel at its paws, nine tails fanned out with blue flame tips) in front of a
# vermilion torii. The tiny "Aura" cube marks the tails' root (its size = 0.1 x the statue scale): SecretFx grows the glowing
# nine-tails aura from it. Glow / GlowCore -> Neon in Roblox, Aura -> invisible.

KY_IVORY, KY_VERM, KY_ROOF, KY_GOLD = "F6F0E6", "D8402A", "23202A", "E2B04A"
KY_FOX, KY_MARK, KY_GLOW, KY_CORE, KY_INK = "FBFBFD", "C8202A", "6FA8FF", "E4EEFF", "141018"


def kyubi_mats(s: Skin):
    s.mat("Ivory", KY_IVORY, roughness=0.5)
    s.mat("Vermilion", KY_VERM, roughness=0.35)
    s.mat("Roof", KY_ROOF, roughness=0.25)
    s.mat("Gold", KY_GOLD, metallic=0.85, roughness=0.3)
    s.mat("Fox", KY_FOX, roughness=0.2)
    s.mat("Mark", KY_MARK, roughness=0.4)
    s.mat("Glow", KY_GLOW, emission=1.5)
    s.mat("GlowCore", KY_CORE, emission=1.5)
    s.mat("Ink", KY_INK, roughness=0.5)
    s.mat("Aura", "FFFFFF")


def flat_ring(s: Skin, part: str, x: float, y: float, z: float, r: float, w: float, n: int = 20, h: float = 0.014):
    """A thin flat ring lying on a top surface (item spots)."""
    seg = 2 * math.pi * r / n * 1.06
    for i in range(n):
        a = 2 * math.pi * i / n
        s.box(part, (seg, w, h), (x + math.cos(a) * r, y + math.sin(a) * r, z + h / 2), rot_z=a + math.pi / 2)


def flame_pts(u: float, z: float, h: float, w: float, lean: float = 0.0):
    """A teardrop flame (2D, convex): round foot at z, pointed tip at z + h."""
    r = w / 2
    pts = [(u + r * math.cos(math.pi + math.pi * k / 8), z + r + r * math.sin(math.pi + math.pi * k / 8)) for k in range(9)]
    return pts + [(u + r * 0.78 + lean * 0.3, z + r + h * 0.28), (u + lean, z + h), (u - r * 0.78 + lean * 0.3, z + r + h * 0.28)]


def kitsune_bi(s: Skin, face: str, plane: float, u: float, z: float, h: float, w: float, lean: float = 0.0, out0: float = 0.01):
    """One fox fire (hitodama) on a face, h tall: a round blue head at the foot, a flame tail curling up out of it (S curve
    toward `lean`'s side), a white-hot core in the head. Built as a chain of quads (the tail is not convex)."""
    r = w / 2
    side = 1 if lean >= 0 else -1
    tail = h - r
    secs = []
    n = 7
    for j in range(n + 1):
        t = j / n
        cu = u + side * r * 0.55 * math.sin(t * math.pi * 1.4) + lean * t
        cz = z + r + tail * t
        half = r * 0.92 * (1 - t) ** 1.25 + 0.015
        a = math.atan2(side * r * 0.55 * math.pi * 1.4 * math.cos(t * math.pi * 1.4) / max(tail, 0.01), 1)  # tilt with the curve
        secs.append(((cu - half * math.cos(a), cz + half * math.sin(a)), (cu + half * math.cos(a), cz - half * math.sin(a))))
    for (a0, a1), (b0, b1) in zip(secs, secs[1:]):
        fplate(s, "Glow", face, plane, (a0, a1, b1, b0), 0.04, out0)
    fdisc(s, "Glow", face, plane, u, z + r, r, 0.04, out0, n=14)
    fdisc(s, "GlowCore", face, plane, u - side * r * 0.12, z + r * 0.85, r * 0.55, 0.02, out0 + 0.04, n=12)


def fire_triad(s: Skin, face: str, plane: float, u: float, z: float, k: float):
    """Three fox fires under a gold arch (the side panels)."""
    kitsune_bi(s, face, plane, u - 0.62 * k, z, 0.85 * k, 0.46 * k, lean=-0.12 * k)
    kitsune_bi(s, face, plane, u, z + 0.1 * k, 1.25 * k, 0.66 * k)
    kitsune_bi(s, face, plane, u + 0.62 * k, z, 0.85 * k, 0.46 * k, lean=0.12 * k)
    pts = [(u + 1.15 * k * math.cos(math.pi * i / 10), z + 0.25 * k + 1.35 * k * math.sin(math.pi * i / 10)) for i in range(11)]
    for a, b in zip(pts, pts[1:]):
        fbar(s, "Gold", face, plane, a, b, 0.07 * k, 0.03, 0.01)
    fdisc(s, "Gold", face, plane, u, z + 1.65 * k, 0.09 * k, 0.04, 0.01, n=8)
    for sx in (-1, 1):
        fdisc(s, "Gold", face, plane, u + sx * 1.15 * k, z + 0.25 * k, 0.07 * k, 0.04, 0.01, n=8)


def koshi(s: Skin, face: str, plane: float, u0: float, u1: float, z0: float, z1: float, step: float = 0.22):
    """Vermilion shrine lattice (koshi): a frame and vertical slats."""
    frect(s, "Vermilion", face, plane, u0, u1, z1 - 0.05, z1, 0.04)
    frect(s, "Vermilion", face, plane, u0, u1, z0, z0 + 0.05, 0.04)
    n = max(2, int((u1 - u0) / step))
    for i in range(n + 1):
        u = u0 + (u1 - u0) * i / n
        frect(s, "Vermilion", face, plane, u - 0.025, u + 0.025, z0, z1, 0.03)


def mon(s: Skin, face: str, plane: float, u: float, z: float, r: float, out0: float = 0.01):
    """The crest disc: gold ring, vermilion disc, a white Inari fox mask on it."""
    import mathutils

    fdisc(s, "Gold", face, plane, u, z, r * 1.1, 0.04, out0, n=22)
    fdisc(s, "Vermilion", face, plane, u, z, r, 0.03, out0 + 0.04, n=22)
    for i in range(8):  # gold studs round the ring
        a = 2 * math.pi * i / 8
        fdisc(s, "Gold", face, plane, u + math.cos(a) * r * 1.1, z + math.sin(a) * r * 1.1, r * 0.08, 0.05, out0, n=6)
    ang = {"front": 0.0, "right": math.pi / 2, "back": math.pi, "left": -math.pi / 2}[face]
    M = (mathutils.Matrix.Translation(_fpt(face, plane, u, z - r * 0.05, out0 + 0.12)) @ mathutils.Matrix.Rotation(ang, 4, "Z")
         @ mathutils.Matrix.Diagonal((r * 0.9, r * 0.15, r * 0.9, 1.0)))
    fox_head(s, M, "inari")


def torii(s: Skin, x: float, y: float, z0: float, half: float, h: float, r: float):
    """A vermilion torii gate in the XZ plane at depth y: posts on black sleeves, nuki, shimaki, an upswept black kasagi."""
    tz, ty = r * 1.5, r * 2.4
    z_top = z0 + h
    post_top = z_top - tz - r * 1.2
    for sx in (-1, 1):
        px = x + sx * half
        cyl(s, "Vermilion", r, post_top - z0, (px, y, (z0 + post_top) / 2), verts=10)
        cyl(s, "Roof", r * 1.35, 0.22, (px, y, z0 + 0.11), verts=10)
        cyl(s, "Gold", r * 1.4, 0.04, (px, y, z0 + 0.24), verts=10)
    s.box("Vermilion", (half * 2 + r * 3.4, r * 1.2, r * 1.5), (x, y, z0 + h * 0.7))  # nuki
    s.box("Vermilion", (half * 2 + r * 2.6, r * 1.8, r * 1.2), (x, y, post_top + r * 0.6))  # shimaki
    s.box("Roof", (r * 2.4, r * 1.1, (post_top - z0 - h * 0.7) - r * 0.9), (x, y - 0.01, (z0 + h * 0.7 + post_top) / 2))  # gakuzuka
    s.box("Gold", (r * 2.8, r * 0.8, r * 1.6), (x, y - r * 0.3, (z0 + h * 0.7 + post_top) / 2))  # the plaque
    span, n, lift = half * 2 + r * 7, 8, r * 1.6  # kasagi: an upswept beam in 8 straight pieces
    def kz(t):
        return z_top - tz / 2 + lift * (abs(t) ** 2.2)
    for i in range(n):
        t0, t1 = -1 + 2 * i / n, -1 + 2 * (i + 1) / n
        pts = []
        for t in (t0, t1):
            for dy in (-ty / 2, ty / 2):
                for dz in (-tz / 2, tz / 2):
                    pts.append((x + t * span / 2, y + dy, kz(t) + dz))
        hull(s, "Roof", pts)
    for sx in (-1, 1):
        s.box("Gold", (r * 1.2, ty + 0.02, tz + 0.04), (x + sx * span / 2 * 0.97, y, kz(0.97) + 0.0))  # gold end caps


def toro(s: Skin, x: float, y: float, z0: float, k: float):
    """A small stone lantern with a fox-fire light."""
    cyl(s, "Roof", 0.28 * k, 0.12 * k, (x, y, z0 + 0.06 * k), verts=8)
    cyl(s, "Roof", 0.09 * k, 0.48 * k, (x, y, z0 + 0.36 * k), verts=8)
    s.box("Roof", (0.46 * k, 0.46 * k, 0.07 * k), (x, y, z0 + 0.635 * k))
    s.box("Glow", (0.28 * k, 0.28 * k, 0.3 * k), (x, y, z0 + 0.82 * k))
    for sx in (-1, 1):
        for sy in (-1, 1):
            s.box("Vermilion", (0.07 * k, 0.07 * k, 0.32 * k), (x + sx * 0.17 * k, y + sy * 0.17 * k, z0 + 0.82 * k))
    s.box("Roof", (0.44 * k, 0.44 * k, 0.05 * k), (x, y, z0 + 1.0 * k))
    hull(s, "Roof", [(x + sx * 0.36 * k, y + sy * 0.36 * k, z0 + 1.02 * k) for sx in (-1, 1) for sy in (-1, 1)]
         + [(x, y, z0 + 1.32 * k)])
    pball(s, "Gold", 0.07 * k, (x, y, z0 + 1.38 * k), seg_n=8, rings=4)


def kyubi_tail(s: Skin, root, ang: float, length: float, width: float, y: float, curl: float, n: int = 7):
    """One fat porcelain tail in the XZ plane (0 = up, + toward +X), bending by `curl`; the last two sections burn blue."""
    rx, rz = root
    secs = []
    for i in range(n + 1):
        t = i / n
        a = ang + curl * t * t
        d = length * t
        cx = rx + math.sin(ang) * d * 0.55 + math.sin(a) * d * 0.45
        cz = rz + math.cos(ang) * d * 0.55 + math.cos(a) * d * 0.45
        w = width * (0.35 + 1.1 * math.sin(math.pi * min(1.0, t * 1.15)) ** 0.8) * (1 - 0.85 * t ** 3)
        nx, nz = math.cos(a), -math.sin(a)
        th = 0.05 + w * 0.3
        secs.append([(cx + nx * w / 2, y, cz + nz * w / 2), (cx - nx * w / 2, y, cz - nz * w / 2), (cx, y - th, cz), (cx, y + th * 0.6, cz)])
    for i, (a, b) in enumerate(zip(secs, secs[1:])):
        hull(s, "Glow" if i >= n - 2 else "Fox", a + b)


def kyubi_statue(s: Skin, x: float, y: float, z0: float, k: float):
    """The hero: a seated white nine-tailed fox facing -Y on a lacquer dais, ~2.6 k tall to the tail tips."""
    import mathutils

    def P(dx, dy, dz):
        return (x + dx * k, y + dy * k, z0 + dz * k)

    s.box("Roof", (1.5 * k, 1.1 * k, 0.16 * k), P(0, -0.02, 0.08))  # dais
    s.box("Gold", (1.56 * k, 1.16 * k, 0.04 * k), P(0, -0.02, 0.17))
    s.box("Vermilion", (1.3 * k, 0.92 * k, 0.1 * k), P(0, -0.02, 0.24))  # cushion
    b = 0.29
    body = []
    for i in range(10):
        th = 2 * math.pi * i / 10
        body.append(P(0.42 * math.cos(th), 0.16 + 0.32 * math.sin(th), b))  # haunches
        body.append(P(0.38 * math.cos(th), 0.2 + 0.26 * math.sin(th), b + 0.5))
    body += [P(0, -0.3, b + 0.45), P(0.2, -0.26, b + 0.6), P(-0.2, -0.26, b + 0.6), P(0.18, -0.2, b + 1.05), P(-0.18, -0.2, b + 1.05),
             P(0, -0.26, b + 1.0), P(0.14, -0.05, b + 1.35), P(-0.14, -0.05, b + 1.35), P(0, 0.12, b + 1.3), P(0, 0.3, b + 0.9)]
    hull(s, "Fox", body)
    for sx in (-1, 1):  # front legs and paws
        hull(s, "Fox", [P(sx * 0.1, -0.25, b + 0.8), P(sx * 0.22, -0.21, b + 0.8), P(sx * 0.12, -0.12, b + 0.8),
                        P(sx * 0.1, -0.36, b), P(sx * 0.22, -0.36, b), P(sx * 0.1, -0.2, b), P(sx * 0.22, -0.2, b)])
        s.box("Fox", (0.14 * k, 0.2 * k, 0.08 * k), P(sx * 0.16, -0.42, b + 0.04))
    # the red bib and the gold bell
    hull(s, "Mark", [P(0.21, -0.25, b + 1.04), P(-0.21, -0.25, b + 1.04), P(0, -0.33, b + 0.62),
                     P(0.21, -0.2, b + 1.04), P(-0.21, -0.2, b + 1.04), P(0, -0.27, b + 0.62)])
    s.box("Gold", (0.46 * k, 0.32 * k, 0.05 * k), P(0, -0.12, b + 1.08))
    pball(s, "Gold", 0.075 * k, P(0, -0.35, b + 0.98), seg_n=8, rings=5)
    # the fox-fire jewel between the paws
    cyl(s, "Gold", 0.13 * k, 0.05 * k, P(0, -0.56, b + 0.025), verts=10)
    pball(s, "Glow", 0.13 * k, P(0, -0.56, b + 0.17), seg_n=10, rings=6)
    hull(s, "Glow", [P(0, -0.56, b + 0.48)] + [P(0.07 * math.cos(a), -0.56 + 0.07 * math.sin(a), b + 0.24)
                                              for a in (0, 2.1, 4.2)])  # the jewel's flame point
    # the head
    M = mathutils.Matrix.Translation(P(0, -0.12, b + 1.55)) @ mathutils.Matrix.Scale(0.62 * k, 4)
    fox_head(s, M, "inari")
    # nine tails fanned behind it like a halo; layered in depth so they never fight
    for i in range(9):
        t = (i - 4) / 4
        ang = math.radians(80 * t)
        kyubi_tail(s, (x + math.sin(ang) * 0.15 * k, z0 + (b + 0.35) * k), ang, (1.95 - 0.35 * abs(t)) * k, 0.34 * k,
                   y + (0.42 + 0.05 * (i % 2) + 0.03 * abs(t)) * k, curl=0.5 * t)
    s.box("Aura", (0.1 * k, 0.1 * k, 0.1 * k), P(0, 0.5, b + 0.4))  # the aura's root (SecretFx)


def shelf_kitsune():
    s = Skin("ShelfKitsune")
    kyubi_mats(s)
    L, D = 11.2, 4.2
    P = D / 2 - 0.15  # wall faces (front / back)
    E = L / 2 - 0.15  # wall faces (ends)
    s.box("Roof", (L, D, 0.34), (0, 0, 0.17))  # plinth
    s.box("Gold", (L + 0.04, D + 0.04, 0.05), (0, 0, 0.36))
    s.box("Ivory", (L - 0.3, D - 0.3, 3.22), (0, 0, 0.38 + 1.61))  # plaster walls
    for x in (-L / 2 + 0.17, -1.85, 1.85, L / 2 - 0.17):  # vermilion posts (front; corners also at the back)
        s.box("Vermilion", (0.34, 0.34, 3.22), (x, -(D / 2 - 0.17), 1.99))
        s.box("Gold", (0.38, 0.05, 0.26), (x, -(D / 2 + 0.005), 3.28))  # gold fittings
        s.box("Gold", (0.38, 0.05, 0.16), (x, -(D / 2 + 0.005), 0.62))
    for sx in (-1, 1):
        s.box("Vermilion", (0.34, 0.34, 3.22), (sx * (L / 2 - 0.17), D / 2 - 0.17, 1.99))
    s.box("Vermilion", (L - 0.2, 0.12, 0.26), (0, -(P + 0.06), 3.28))  # nuki
    s.box("Vermilion", (L - 0.2, 0.1, 0.16), (0, -(P + 0.05), 0.62))  # lower rail
    for sx in (-1, 1):
        s.box("Vermilion", (0.12, D - 0.2, 0.26), (sx * (E + 0.06), 0, 3.28))
        s.box("Vermilion", (0.1, D - 0.2, 0.16), (sx * (E + 0.05), 0, 0.62))
    s.box("Roof", (L + 0.2, D + 0.2, 0.3), (0, 0, 3.75))  # black lacquer cap
    s.box("Gold", (L + 0.24, D + 0.24, 0.05), (0, 0, 3.92))
    s.box("Roof", (L, D, 0.25), (0, 0, 4.075))  # deck, flush at 4.2
    for x in (-3.5, 0.0, 3.5):  # item spots: gold ring, fox-fire ring
        flat_ring(s, "Gold", x, 0, TOP, 1.2, 0.08)
        flat_ring(s, "Glow", x, 0, TOP, 1.07, 0.04)
    # front: the crest in the middle bay, fox fires in the side bays, lattice under each
    mon(s, "front", P, 0.0, 2.15, 0.88)
    for x in (-3.64, 3.64):
        fire_triad(s, "front", P, x, 1.35, 1.0)
    for x in (-3.64, 0.0, 3.64):
        koshi(s, "front", P, x - 1.45, x + 1.45, 0.78, 1.12)
    # ends: a torii relief round a fox fire
    for face in ("left", "right"):
        for u in (-1.0, 1.0):
            frect(s, "Vermilion", face, E, u - 0.1, u + 0.1, 0.8, 2.95, 0.05)
        frect(s, "Vermilion", face, E, -1.3, 1.3, 2.5, 2.64, 0.05)
        fplate(s, "Roof", face, E, ((-1.6, 3.12), (-1.45, 2.88), (1.45, 2.88), (1.6, 3.12), (0, 3.02)), 0.06)
        frect(s, "Gold", face, E, -0.12, 0.12, 2.64, 2.88, 0.07)
        kitsune_bi(s, face, E, 0.0, 1.05, 1.25, 0.66)
    # the hero over the back edge: torii, kyubi, two lanterns
    torii(s, 0.0, 2.04, TOP, 2.15, 3.3, 0.12)
    kyubi_statue(s, 0.0, 1.45, TOP, 1.15)
    for sx in (-1, 1):
        toro(s, sx * 4.95, 1.55, TOP, 0.9)
    return s.build()


def pedestal_kitsune_secret():
    s = Skin("PedestalKitsune")
    kyubi_mats(s)
    W, C = 2.8, 2.3
    P = C / 2
    s.box("Roof", (W + 0.1, W + 0.1, 0.3), (0, 0, 0.15))
    s.box("Gold", (W + 0.14, W + 0.14, 0.05), (0, 0, 0.32))
    s.box("Roof", (W - 0.1, W - 0.1, 0.18), (0, 0, 0.43))
    s.box("Ivory", (C, C, 3.08), (0, 0, 0.52 + 1.54))
    for sx in (-1, 1):
        for sy in (-1, 1):
            s.box("Vermilion", (0.32, 0.32, 3.08), (sx * P, sy * P, 2.06))
    for z, hgt in ((0.75, 0.16), (3.28, 0.24)):
        for sy in (-1, 1):
            s.box("Vermilion", (C, 0.1, hgt), (0, sy * (P + 0.05), z))
            s.box("Vermilion", (0.1, C, hgt), (sy * (P + 0.05), 0, z))
    s.box("Roof", (W + 0.1, W + 0.1, 0.3), (0, 0, 3.75))
    s.box("Gold", (W + 0.14, W + 0.14, 0.05), (0, 0, 3.92))
    s.box("Roof", (W - 0.1, W - 0.1, 0.25), (0, 0, 4.075))
    flat_ring(s, "Gold", 0, 0, TOP, 0.86, 0.07)
    flat_ring(s, "Glow", 0, 0, TOP, 0.76, 0.035)
    on_face(s, 0.0, lambda: (mon(s, "front", P, 0.0, 2.15, 0.7), koshi(s, "front", P, -0.9, 0.9, 0.95, 1.2)))
    for ang in (math.pi / 2, -math.pi / 2):
        on_face(s, ang, lambda: (fire_triad(s, "front", P, 0.0, 1.35, 0.72), koshi(s, "front", P, -0.9, 0.9, 0.95, 1.2)))
    on_face(s, math.pi, lambda: kitsune_bi(s, "front", P, 0.0, 1.2, 1.4, 0.75))
    torii(s, 0.0, 1.3, TOP, 1.2, 2.5, 0.085)
    kyubi_statue(s, 0.0, 0.98, TOP, 0.6)
    return s.build()


def cashier_kitsune():
    s = Skin("CashierKitsune")
    kyubi_mats(s)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Glass", "D9E6FF", roughness=0.05)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    y_f, yb = counter_shell(s, "Roof", "Ivory", "Vermilion", "Gold", plinth_part="Roof", shelf_part="Vermilion", back_part="Ivory")
    Pf = -y_f
    for x in (-3.92, -1.35, 1.35, 3.92):  # vermilion posts with gold fittings
        frect(s, "Vermilion", "front", Pf, x - 0.14, x + 0.14, 0.32, 2.8, 0.08)
        frect(s, "Gold", "front", Pf, x - 0.16, x + 0.16, 2.42, 2.62, 0.02, 0.08)
    frect(s, "Vermilion", "front", Pf, -3.9, 3.9, 2.45, 2.62, 0.05)  # nuki
    frect(s, "Vermilion", "front", Pf, -3.9, 3.9, 0.5, 0.62, 0.05)  # lower rail
    mon(s, "front", Pf, 0.0, 1.6, 0.68)
    for x in (-2.63, 2.63):
        fire_triad(s, "front", Pf, x, 0.95, 0.82)
    for x, hw in ((-2.63, 1.1), (0.0, 1.1), (2.63, 1.1)):  # shrine lattice bars under each bay (Sean 2026-12-05: "shrine bars")
        koshi(s, "front", Pf, x - hw, x + hw, 0.66, 0.84, step=0.18)
    for face in ("left", "right"):
        Ec = CW / 2 - 0.1
        for u in (-0.7, 0.7):
            frect(s, "Vermilion", face, Ec, u - 0.08, u + 0.08, 0.6, 2.35, 0.05)
        frect(s, "Vermilion", face, Ec, -0.95, 0.95, 1.95, 2.07, 0.05)
        fplate(s, "Roof", face, Ec, ((-1.15, 2.5), (-1.05, 2.3), (1.05, 2.3), (1.15, 2.5), (0, 2.42)), 0.06)
        kitsune_bi(s, face, Ec, 0.0, 0.8, 1.0, 0.55)
    # owner bays: lacquer boxes, paper, the drawer's bills
    for x in (-3.15, -2.15, -0.25):
        s.box("Ivory", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
        s.box("Vermilion", (0.82, 0.72, 0.06), (x, yb, 0.62))
    for k in range(5):
        s.box("Receipt", (0.6, 0.5, 0.07), (-0.1 + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    s.box("Roof", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Gold", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Roof", "trim": "Gold", "body": "Ivory", "deck": "Vermilion", "keys": "Ivory", "pole": "Gold",
                     "frame": "Vermilion", "screen": "Glow", "drawer": "Vermilion", "tray": "Roof", "inset": "Vermilion",
                     "bellbase": "Roof", "bell": "Gold", "bill": "Glow", "collar": "Gold"})
    # the hero on the counter, a lantern at each customer corner
    kyubi_statue(s, 1.0, 0.72, CH, 0.7)
    # one big shrine gate over the whole counter (Sean 2026-12-06: "the torii on the whole table, not the fox only"); its
    # posts stand on the counter top clear of the register and the jar, the kasagi stays inside the counter's width
    torii(s, 0.0, 0.55, CH, 3.5, 3.4, 0.14)
    for sx in (-1, 1):
        toro(s, sx * 3.72, -0.85, CH, 0.5)
    return s.build()


# ===== BEACH HOUSE (Robux theme pack, 2026-12-03): weathered driftwood, brass, rope, a glowing sunset sea =====
# Contrast on purpose: deep driftwood against pale planks, teal paint, coral, navy and bright brass; the Glow parts (sunset waves,
# lanterns, porthole, lighthouse lamp) become Neon in Roblox. Front-facing helpers draw at -Y; on_face() turns them to any side.

DRIFT, DRIFT_DARK, ROPE, SEAFOAM, SHELL, SUNLIT = "C2A57C", "5E4A38", "C4975A", "2F9C94", "F6E7D8", "FFB86B"
CORAL, SAIL, NAVY, BRASS_B = "F06A55", "F6EEDD", "1E3D55", "E3B04B"


def beach_mats(s: Skin):
    s.mat("Body", DRIFT, roughness=0.95)
    s.mat("Dark", DRIFT_DARK, roughness=0.95)
    s.mat("Rope", ROPE, roughness=1.0)
    s.mat("Seafoam", SEAFOAM, roughness=0.55)
    s.mat("Shell", SHELL, roughness=0.35)
    s.mat("Cream", SAIL, roughness=0.7)
    s.mat("Coral", CORAL, roughness=0.55)
    s.mat("Navy", NAVY, roughness=0.7)
    s.mat("Brass", BRASS_B, metallic=0.9, roughness=0.3)
    s.mat("Glass", "CFEFF0", roughness=0.05)
    s.mat("Glow", SUNLIT, emission=3.0)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Receipt", "F4F0E8", roughness=0.6)


def torus(s: Skin, part: str, radius: float, tube: float, center, segs: int = 16):
    """A ring that faces the front (axis along Y). 16 x 6 segments (was 24 x 8): 14 pedestals + 16 shelves per shop, triangles matter."""
    bpy.ops.mesh.primitive_torus_add(major_radius=radius, minor_radius=tube, major_segments=segs, minor_segments=6,
                                     location=center, rotation=(math.pi / 2, 0, 0))
    o = bpy.context.active_object
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    o.name = f"{s.id}_{part}"
    return s.add(part, o)


def disc(s: Skin, part: str, radius: float, depth: float, center, segs: int = 16):
    """A flat round plate facing the front."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=radius, depth=depth, location=center, rotation=(math.pi / 2, 0, 0))
    o = bpy.context.active_object
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    o.name = f"{s.id}_{part}"
    return s.add(part, o)


def on_face(s: Skin, ang: float, draw):
    """Run a front-facing `draw()` and turn what it made by `ang` round the Z axis (so it lands on another side of the piece)."""
    before = {p: len(v) for p, v in s.groups.items()}
    draw()
    if not ang:
        return
    ca, sa = math.cos(ang), math.sin(ang)
    for p, objs in s.groups.items():
        for o in objs[before.get(p, 0):]:
            x, y = o.location.x, o.location.y
            o.location = (x * ca - y * sa, x * sa + y * ca, o.location.z)
            o.rotation_euler = (0, 0, ang)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.select_all(action="DESELECT")
            o.select_set(True)
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)


def plank_face(s: Skin, face: str, plane: float, u0: float, u1: float, z0: float, z1: float, rows: int, paint_row: int = 2, brass: bool = True):
    """Horizontal driftwood planks on a face (front/back: plane = y, planks run along X; left/right: plane = x, along Y).
    Alternating shades, a slightly different length per row so it looks hand-laid, one teal-painted row, thin brass seams between rows."""
    h = (z1 - z0) / rows
    sign = -1 if face in ("front", "left") else 1
    for i in range(rows):
        z = z0 + h * (i + 0.5)
        part = "Seafoam" if i == paint_row else ("Body" if i % 2 == 0 else "Dark")
        trim = 0.0 if i == paint_row else 0.12 * ((i * 5) % 3) / 2
        span = (u1 - u0) - trim
        centre = (u0 + u1) / 2 + (trim / 2 if i % 2 else -trim / 2)
        if face in ("front", "back"):
            s.box(part, (span, 0.08, h - 0.04), (centre, plane + sign * 0.04, z))
            if brass and i > 0:
                s.box("Brass", (u1 - u0, 0.11, 0.03), (centre if False else (u0 + u1) / 2, plane + sign * 0.045, z0 + h * i))
        else:
            s.box(part, (0.08, span, h - 0.04), (plane + sign * 0.04, centre, z))
            if brass and i > 0:
                s.box("Brass", (0.11, u1 - u0, 0.03), (plane + sign * 0.045, (u0 + u1) / 2, z0 + h * i))


def lifebuoy(s: Skin, x: float, z: float, y: float, radius: float = 0.62):
    """A white ring with four coral bands and a rope loop, hung on the front."""
    torus(s, "Cream", radius, radius * 0.28, (x, y, z))
    for k in range(4):
        a = math.radians(45 + 90 * k)
        s.box("Coral", (radius * 0.62, radius * 0.62, radius * 0.62), (x + math.cos(a) * radius, y, z + math.sin(a) * radius), rot_y=-a)
    torus(s, "Rope", radius * 1.42, 0.035, (x, y + 0.02, z), segs=18)


def starfish(s: Skin, x: float, z: float, y: float, size: float = 0.5, part: str = "Coral"):
    for k in range(5):
        a = math.radians(72 * k)
        s.box(part, (size * 0.3, 0.07, size), (x + math.sin(a) * size / 2, y, z + math.cos(a) * size / 2), rot_y=a)
    s.box(part, (size * 0.42, 0.09, size * 0.42), (x, y, z), rot_y=math.radians(45))
    s.box("Shell", (size * 0.12, 0.1, size * 0.12), (x, y - 0.01, z))


def compass(s: Skin, x: float, z: float, y: float, r: float = 0.7):
    """A brass compass medallion: ring, cream face, coral north-south and navy east-west needles, a brass hub."""
    torus(s, "Brass", r, 0.09, (x, y, z))
    torus(s, "Brass", r * 0.74, 0.03, (x, y, z))
    disc(s, "Cream", r * 0.95, 0.06, (x, y + 0.03, z))
    s.box("Coral", (r * 0.2, 0.06, r * 1.5), (x, y - 0.03, z))
    s.box("Navy", (r * 1.5, 0.06, r * 0.2), (x, y - 0.03, z))
    for sgn in (-1, 1):
        s.box("Coral", (r * 0.27, 0.07, r * 0.27), (x, y - 0.04, z + sgn * r * 0.78), rot_y=math.radians(45))
        s.box("Navy", (r * 0.27, 0.07, r * 0.27), (x + sgn * r * 0.78, y - 0.04, z), rot_y=math.radians(45))
    s.box("Brass", (r * 0.28, 0.1, r * 0.28), (x, y - 0.06, z), rot_y=math.radians(45))


def porthole(s: Skin, px: float, pz: float, y: float, r: float = 0.6):
    """A brass porthole onto a glowing sunset with a palm tree silhouette."""
    torus(s, "Brass", r, 0.1, (px, y, pz))
    for k in range(8):
        a = math.radians(45 * k)
        s.box("Brass", (0.1, 0.1, 0.1), (px + math.cos(a) * r, y - 0.07, pz + math.sin(a) * r), rot_y=math.radians(45))
    disc(s, "Glow", r * 0.92, 0.05, (px, y + 0.05, pz))
    s.box("Navy", (r * 0.2, 0.05, r * 0.8), (px - r * 0.2, y, pz - r * 0.32), rot_y=math.radians(8))
    for deg in (170, 135, 90, 45, 10):
        a = math.radians(deg)
        droop = 0.0 if 60 < deg < 120 else 0.25 * (1 if deg < 90 else -1)
        s.box("Navy", (r * 0.66, 0.05, r * 0.13), (px - r * 0.11 + math.cos(a) * r * 0.31, y, pz + r * 0.12 + math.sin(a) * r * 0.31), rot_y=-(a - droop))
    s.box("Navy", (r * 1.7, 0.05, r * 0.16), (px, y, pz - r * 0.82))


def wave_frieze(s: Skin, x0: float, x1: float, z: float, y: float):
    """A glowing row of little wave crests (the sea at sunset), along X on the front."""
    n = max(4, int((x1 - x0) / 0.24))
    step = (x1 - x0) / n
    for i in range(n):
        u = x0 + step * (i + 0.5)
        h = 0.1 + 0.1 * (0.5 + 0.5 * math.sin(i * 1.3))
        s.box("Glow", (step * 0.7, 0.04, h), (u, y, z + h / 2 - 0.08))
        s.box("Glow", (step * 0.38, 0.04, h * 0.6), (u + step * 0.3, y, z + h * 1.1 - 0.08))


def valance(s: Skin, x0: float, x1: float, y: float, z: float, n: int):
    """Striped scalloped awning edge: alternating teal / cream flaps ending in diamond points."""
    w = (x1 - x0) / n
    for i in range(n):
        part = "Seafoam" if i % 2 == 0 else "Cream"
        x = x0 + w * (i + 0.5)
        s.box(part, (w - 0.02, 0.05, 0.26), (x, y, z))
        s.box(part, (w * 0.69, 0.05, w * 0.69), (x, y, z - 0.13), rot_y=math.radians(45))


def finial(s: Skin, x: float, y: float, z0: float):
    """A brass-footed, rope-wrapped post topped with a glowing glass float in a brass cap: the corner 'spires' of this theme."""
    s.box("Brass", (0.44, 0.44, 0.1), (x, y, z0 + 0.05))
    s.box("Dark", (0.2, 0.2, 0.75), (x, y, z0 + 0.475))
    for i in range(3):
        s.box("Rope", (0.27, 0.27, 0.05), (x, y, z0 + 0.25 + i * 0.2))
    s.box("Brass", (0.32, 0.32, 0.06), (x, y, z0 + 0.88))
    s.add("Glow", c.sphere(f"{s.id}_Glow", 0.24, (x, y, z0 + 1.16), scale=(1, 1, 1.15), segments=10, rings=6))
    s.box("Brass", (0.18, 0.18, 0.07), (x, y, z0 + 1.5))


def lighthouse(s: Skin, x: float, y: float, z0: float):
    """A tiny striped lighthouse with a glowing lamp: the counter's signature prop."""
    cyl(s, "Dark", 0.3, 0.1, (x, y, z0 + 0.05), verts=10)
    for i, part in enumerate(("Cream", "Coral", "Cream", "Coral")):
        r = 0.25 - i * 0.025
        cyl(s, part, r, 0.28, (x, y, z0 + 0.1 + 0.14 + i * 0.28), verts=10)
    cyl(s, "Brass", 0.31, 0.05, (x, y, z0 + 1.26), verts=10)
    cyl(s, "Glow", 0.14, 0.2, (x, y, z0 + 1.38), verts=10)
    s.add("Brass", c.sphere(f"{s.id}_Brass", 0.17, (x, y, z0 + 1.5), scale=(1, 1, 0.65), segments=10, rings=5))


def shelf_beach():
    s = Skin("ShelfBeach")
    beach_mats(s)
    L, D = 11.2, 4.2
    fy, by = -(D - 0.4) / 2, (D - 0.4) / 2
    lx = -(L - 0.4) / 2
    # plinth with a brass line, core (hidden behind the planks), top slab: the top is flat at exactly 4.2
    s.box("Dark", (L - 0.2, D - 0.2, 0.4), (0, 0, 0.2))
    s.box("Brass", (L - 0.1, D - 0.1, 0.05), (0, 0, 0.42))
    s.box("Dark", (L - 0.4, D - 0.4, 3.2), (0, 0, 0.4 + 1.6))
    s.box("Body", (L, D, 0.5), (0, 0, 3.7 + 0.25))
    s.box("Brass", (L + 0.02, D + 0.02, 0.05), (0, 0, 3.7))  # brass band under the slab
    for y in (-1.05, 1.05):  # flush plank seams on the top
        s.box("Dark", (L - 0.3, 0.05, 0.01), (0, y, TOP - 0.005))
    for sy in (-1, 1):  # flush brass border round the top (items stand inside it)
        s.box("Brass", (L - 0.2, 0.07, 0.01), (0, sy * (D / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Brass", (0.07, D - 0.2, 0.01), (sx * (L / 2 - 0.1), 0, TOP - 0.005))
    # four faces of horizontal planks (5 rows between the plinth and the slab)
    plank_face(s, "front", fy, -(L - 0.4) / 2, (L - 0.4) / 2, 0.45, 3.4, 5)
    plank_face(s, "back", by, -(L - 0.4) / 2, (L - 0.4) / 2, 0.45, 3.4, 5)
    plank_face(s, "left", lx, -(D - 0.4) / 2, (D - 0.4) / 2, 0.45, 3.4, 5)
    plank_face(s, "right", -lx, -(D - 0.4) / 2, (D - 0.4) / 2, 0.45, 3.4, 5)
    # four corner posts, each wrapped in rope bands, with brass caps (nothing past the footprint)
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = sx * (L / 2 - 0.3), sy * (D / 2 - 0.3)
            s.box("Body", (0.6, 0.6, 3.3), (px, py, 0.4 + 1.65))
            for i in range(7):
                s.box("Rope", (0.68, 0.68, 0.11), (px, py, 0.75 + i * 0.4))
            finial(s, px, py, TOP)
    # the striped scalloped awning edge under the slab (front and back)
    valance(s, -(L - 1.4) / 2, (L - 1.4) / 2, fy - 0.12, 3.55, 14)
    # front: a brass compass in the middle, two lifebuoys, sunset waves glowing along the teal row
    compass(s, 0.0, 1.93, fy - 0.13, 0.72)
    lifebuoy(s, -3.9, 1.93, fy - 0.13, 0.5)
    lifebuoy(s, 3.9, 1.93, fy - 0.13, 0.5)
    wave_frieze(s, -3.0, -1.1, 1.78, fy - 0.1)
    wave_frieze(s, 1.1, 3.0, 1.78, fy - 0.1)
    # the two ends: a brass porthole onto the sunset each; the back: a starfish pair
    on_face(s, math.pi / 2, lambda: porthole(s, 0.0, 1.93, -(L / 2 - 0.12) - 0.04, 0.7))
    on_face(s, -math.pi / 2, lambda: porthole(s, 0.0, 1.93, -(L / 2 - 0.12) - 0.04, 0.7))
    on_face(s, math.pi, lambda: (starfish(s, -2.2, 1.93, fy - 0.13, 0.8), starfish(s, 2.2, 1.93, fy - 0.13, 0.8)))
    return s.build()


def pedestal_beach():
    s = Skin("PedestalBeach")
    beach_mats(s)
    W = 2.8
    s.box("Dark", (W, W, 0.35), (0, 0, 0.175))
    s.box("Brass", (W - 0.1, W - 0.1, 0.05), (0, 0, 0.37))
    s.box("Dark", (2.3, 2.3, 2.9), (0, 0, 0.4 + 1.45))
    s.box("Body", (2.6, 2.6, 0.25), (0, 0, 3.35 + 0.125))
    s.box("Brass", (2.64, 2.64, 0.05), (0, 0, 3.35))
    s.box("Body", (W, W, 0.6), (0, 0, 3.6 + 0.3))
    for sy in (-1, 1):  # flush brass border on the top
        s.box("Brass", (W - 0.2, 0.07, 0.01), (0, sy * (W / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Brass", (0.07, W - 0.2, 0.01), (sx * (W / 2 - 0.1), 0, TOP - 0.005))
    for k in range(4):  # every side: planks, a scalloped awning edge, then its own picture
        ang = k * math.pi / 2

        def side(k=k):
            plank_face(s, "front", -1.15, -1.15, 1.15, 0.45, 3.3, 4, paint_row=1)
            valance(s, -1.15, 1.15, -1.3, 3.2, 6)
            if k == 0:
                lifebuoy(s, 0.0, 2.35, -1.28, 0.42)
                wave_frieze(s, -0.95, 0.95, 1.4, -1.25)
            elif k == 2:
                compass(s, 0.0, 2.1, -1.28, 0.5)
            else:
                porthole(s, 0.0, 2.1, -1.28, 0.46)

        on_face(s, ang, side)
    for sx in (-1, 1):  # rope-wrapped corner posts (inside the footprint) and the glowing finials on top
        for sy in (-1, 1):
            s.box("Body", (0.3, 0.3, 2.95), (sx * 1.25, sy * 1.25, 0.4 + 1.475))
            for i in range(6):
                s.box("Rope", (0.36, 0.36, 0.07), (sx * 1.25, sy * 1.25, 0.65 + i * 0.45))
            finial(s, sx * 1.15, sy * 1.15, TOP)
    return s.build()


def cashier_beach():
    """The seaside hut counter: weathered driftwood planks with brass seams, a striped awning over the register on rope-wrapped
    posts, a lifebuoy, a surfboard, a sunset porthole with a palm silhouette, glowing sunset waves, sea-glass lanterns, bunting and a
    little lighthouse with a glowing lamp."""
    s = Skin("CashierBeach")
    beach_mats(s)
    y_f, yb = counter_shell(s, "Body", "Dark", "Dark", "Brass", plinth_part="Dark", upright_part="Body", shelf_part="Body", back_part="Dark")
    fy = y_f
    plank_face(s, "front", fy, -(CW - 0.4) / 2, (CW - 0.4) / 2, 0.38, 2.7, 6, paint_row=3)
    for sx in (-1, 1):
        plank_face(s, "left" if sx < 0 else "right", sx * (CW / 2 - 0.1), -0.9, 0.9, 0.38, 2.7, 6, paint_row=3)
    s.box("Glow", (CW - 0.5, 0.04, 0.06), (0, fy - 0.1, 2.78))  # sea-glow strip under the top
    s.box("Brass", (CW + 0.22, 0.05, 0.05), (0, -(CD / 2 + 0.1), CH - 0.06))  # brass edge on the slab front
    for k in range(17):  # shell studs along the plinth
        s.box("Shell", (0.14, 0.08, 0.14), (-3.6 + k * 0.45, -CD / 2 - 0.03, 0.33), rot_y=math.radians(45))
    # LEFT panel: a surfboard (cream with a coral stripe and a teal fin)
    bx, bz0, bz1 = -2.95, 0.6, 2.5
    n = 11
    for i in range(n):
        t = (i + 0.5) / n * 2 - 1
        w = 0.62 * math.sqrt(max(0.05, 1 - t * t))
        z = bz0 + (bz1 - bz0) * (i + 0.5) / n
        s.box("Cream", (w, 0.08, (bz1 - bz0) / n + 0.01), (bx, fy - 0.13, z))
        s.box("Coral", (0.1, 0.09, (bz1 - bz0) / n + 0.01), (bx, fy - 0.14, z))
    s.box("Seafoam", (0.08, 0.14, 0.28), (bx, fy - 0.2, bz0 + 0.18))
    # CENTRE: lifebuoy with sunset waves either side; RIGHT: the sunset porthole
    lifebuoy(s, 0.0, 1.5, fy - 0.12, 0.62)
    wave_frieze(s, -2.3, -1.05, 1.58, fy - 0.1)
    wave_frieze(s, 1.05, 2.0, 1.58, fy - 0.1)
    porthole(s, 2.95, 1.55, fy - 0.12, 0.62)
    # owner bays: driftwood crates, baskets, paper stack, drawer with bills
    for x in (-3.0, -2.35):
        s.box("Seafoam" if x < -2.5 else "Coral", (0.5, 0.4, 0.75), (x, yb, 1.6 + 0.375))
    for x in (-0.45, 0.35):
        for k in range(5):
            s.box("Receipt", (0.6, 0.5, 0.07), (x + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    for x in (-3.15, -2.15, -0.25, 2.05, 3.05):
        s.box("Body", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
        s.box("Rope", (0.82, 0.12, 0.58), (x, yb, 0.4 + 0.29))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Brass", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Dark", "trim": "Brass", "body": "Seafoam", "deck": "Cream", "keys": "Shell", "pole": "Brass",
                     "frame": "Dark", "screen": "Glow", "drawer": "Body", "tray": "Seafoam", "inset": "Shell",
                     "bellbase": "Dark", "bell": "Brass", "bill": "Bill", "collar": "Brass"})
    starfish(s, -2.3, CH + 0.55, -0.575, 0.34)
    lighthouse(s, -0.55, 0.75, CH)
    # AWNING: four rope-wrapped posts with brass caps hold a striped sloped canopy over the counter-top, scalloped at the front
    top = CH
    for sx in (-1, 1):
        for sy in (-1, 1):
            px_, py_ = sx * (CW / 2 - 0.2), sy * (CD / 2 - 0.2)
            hz = 1.05 if sy < 0 else 1.45
            s.box("Body", (0.2, 0.2, hz), (px_, py_, top + hz / 2))
            for i in range(int(hz / 0.35)):
                s.box("Rope", (0.26, 0.26, 0.07), (px_, py_, top + 0.2 + i * 0.35))
            s.box("Brass", (0.3, 0.3, 0.06), (px_, py_, top + 0.03))
    slope = math.atan2(0.4, CD - 0.3)
    stripes = 14
    sw = (CW - 0.1) / stripes
    for i in range(stripes):
        x = -(CW - 0.1) / 2 + sw * (i + 0.5)
        s.box("Seafoam" if i % 2 == 0 else "Cream", (sw - 0.01, CD - 0.1, 0.07), (x, 0.0, top + 1.3), rot_x=slope)
    s.box("Brass", (CW - 0.1, 0.07, 0.07), (0, -(CD / 2 - 0.12), top + 1.12))  # brass rail on the awning edge
    valance(s, -(CW - 0.2) / 2, (CW - 0.2) / 2, -(CD / 2 - 0.12), top + 0.97, stripes)
    for i in range(24):  # bunting
        u = (i + 0.5) / 24 * 2 - 1
        x = u * (CW / 2 - 0.5)
        z = top + 0.8 - 0.14 * (1 - u * u)
        s.box("Rope", (0.34, 0.03, 0.03), (x, -(CD / 2 - 0.3), z + 0.1))
        s.box(("Coral", "Cream", "Seafoam", "Brass")[i % 4], (0.2, 0.03, 0.2), (x, -(CD / 2 - 0.3), z - 0.02), rot_y=math.radians(45))
    for x in (-0.9, 1.0, 2.9):  # sea-glass lanterns
        s.box("Rope", (0.03, 0.03, 0.25), (x, -0.2, top + 1.1))
        s.add("Glow", c.sphere(f"{s.id}_Glow", 0.17, (x, -0.2, top + 0.88), scale=(1, 1, 1.15), segments=10, rings=6))
        s.box("Brass", (0.14, 0.14, 0.05), (x, -0.2, top + 1.02))
    return s.build()


# ===== BANIG WEAVE (Robux theme pack #2, 2026-12-03): hand-woven mats in a diamond motif, bamboo, nipa thatch, glowing capiz lanterns =====
# Filipino-subtle: materials and patterns only (woven banig, rattan, bamboo, nipa fringe, capiz shell), no flags. Same contract as Beach House.

BAMBOO, THATCH2, UBE, PANDAN, ORANGE, CAPIZ = "C9A55F", "A98443", "6A4C93", "3F8F6B", "E8883A", "F4EBDD"


def banig_mats(s: Skin):
    s.mat("Body", "D9B97A", roughness=0.95)      # rattan
    s.mat("Dark", "5C4126", roughness=0.9)       # dark bamboo frames
    s.mat("Straw", BAMBOO, roughness=0.9)        # bamboo poles
    s.mat("Thatch", THATCH2, roughness=1.0)      # nipa
    s.mat("Ube", UBE, roughness=0.8)
    s.mat("Pandan", PANDAN, roughness=0.8)
    s.mat("Orange", ORANGE, roughness=0.8)
    s.mat("Capiz", CAPIZ, roughness=0.3)
    s.mat("Rope", "B58A55", roughness=1.0)
    s.mat("Brass", "D9A94A", metallic=0.9, roughness=0.3)
    s.mat("Glow", "FFC970", emission=3.0)
    s.mat("Glass", "E8F0E8", roughness=0.05)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Receipt", "F4F0E8", roughness=0.6)


def diamond_part(i: int, j: int, nu: int, nz: int) -> str:
    """The banig motif: concentric diamonds (orange centre, capiz, pandan, ube) from the cell's distance to the middle."""
    d = abs(i - (nu - 1) / 2) / (nu / 2) + abs(j - (nz - 1) / 2) / (nz / 2)
    if d < 0.38:
        return "Orange"
    if d < 0.78:
        return "Capiz"
    if d < 1.18:
        return "Pandan"
    return "Ube"


def weave_face(s: Skin, plane: float, u0: float, u1: float, z0: float, z1: float, nu: int, nz: int):
    """A woven mat on the FRONT (-Y) side at y = plane: nu x nz little strips in plain weave (alternating strips sit proud), diamond motif."""
    cw, ch = (u1 - u0) / nu, (z1 - z0) / nz
    s.box("Dark", (u1 - u0, 0.05, z1 - z0), (( u0 + u1) / 2, plane - 0.02, (z0 + z1) / 2))  # backing, so gaps read dark
    for i in range(nu):
        for j in range(nz):
            off = 0.05 if (i + j) % 2 == 0 else 0.0
            s.box(diamond_part(i, j, nu, nz), (cw * 0.93, 0.07, ch * 0.93), (u0 + cw * (i + 0.5), plane - 0.05 - off, z0 + ch * (j + 0.5)))


def fringe(s: Skin, x0: float, x1: float, y: float, z_top: float, step: float = 0.2):
    """A nipa-thatch fringe: a row of hanging sticks of different lengths (a ragged eave)."""
    n = max(3, int((x1 - x0) / step))
    for i in range(n):
        x = x0 + (x1 - x0) * (i + 0.5) / n
        ln = 0.45 + 0.3 * ((i * 7) % 5) / 4
        s.box("Thatch" if i % 2 else "Straw", (step * 0.8, 0.07, ln), (x, y, z_top - ln / 2))


def bamboo_post(s: Skin, x: float, y: float, z0: float, z1: float, r: float = 0.22):
    cyl(s, "Straw", r, z1 - z0, (x, y, (z0 + z1) / 2), verts=8)
    k = int((z1 - z0) / 0.7)
    for i in range(1, k + 1):
        cyl(s, "Dark", r * 1.12, 0.06, (x, y, z0 + i * (z1 - z0) / (k + 1)), verts=8)  # the nodes


def capiz_lantern(s: Skin, x: float, y: float, zc: float, r: float = 0.24):
    """A glowing lantern in a capiz-shell cage: a glowing core, four pale ribs, brass caps and a hook."""
    s.add("Glow", c.sphere(f"{s.id}_Glow", r * 0.85, (x, y, zc), scale=(1, 1, 1.1), segments=10, rings=6))
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        s.box("Capiz", (0.05 if dx else 0.05, 0.05, r * 2.5), (x + dx * r * 0.95, y + dy * r * 0.95, zc))
    s.box("Brass", (r * 2.2, r * 2.2, 0.06), (x, y, zc + r * 1.3))
    s.box("Brass", (r * 2.0, r * 2.0, 0.06), (x, y, zc - r * 1.3))


def finial_banig(s: Skin, x: float, y: float, z0: float):
    s.box("Brass", (0.44, 0.44, 0.1), (x, y, z0 + 0.05))
    bamboo_post(s, x, y, z0 + 0.1, z0 + 0.85, r=0.1)
    capiz_lantern(s, x, y, z0 + 1.2)
    s.box("Brass", (0.16, 0.16, 0.07), (x, y, z0 + 1.62))


def fruit_basket(s: Skin, x: float, y: float, z0: float):
    """The counter's signature prop: a woven basket of dalandan and pandan fruit."""
    cyl(s, "Body", 0.32, 0.34, (x, y, z0 + 0.17), verts=12)
    cyl(s, "Dark", 0.36, 0.06, (x, y, z0 + 0.36), verts=12)
    for k, (dx, dy, part) in enumerate(((0.0, 0.0, "Orange"), (0.16, 0.08, "Orange"), (-0.15, 0.1, "Pandan"), (0.04, -0.17, "Orange"), (-0.12, -0.12, "Pandan"))):
        s.add(part, c.sphere(f"{s.id}_{part}", 0.14, (x + dx, y + dy, z0 + 0.48 + 0.04 * (k % 2)), segments=8, rings=5))


def shelf_banig():
    s = Skin("ShelfBanig")
    banig_mats(s)
    L, D = 11.2, 4.2
    fy, by = -(D - 0.4) / 2, (D - 0.4) / 2
    s.box("Dark", (L - 0.2, D - 0.2, 0.4), (0, 0, 0.2))
    s.box("Brass", (L - 0.1, D - 0.1, 0.05), (0, 0, 0.42))
    s.box("Dark", (L - 0.4, D - 0.4, 3.2), (0, 0, 2.0))
    s.box("Body", (L, D, 0.5), (0, 0, 3.95))
    s.box("Brass", (L + 0.02, D + 0.02, 0.05), (0, 0, 3.7))
    for y in (-1.05, 1.05):
        s.box("Dark", (L - 0.3, 0.05, 0.01), (0, y, TOP - 0.005))
    for sy in (-1, 1):
        s.box("Brass", (L - 0.2, 0.07, 0.01), (0, sy * (D / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Brass", (0.07, D - 0.2, 0.01), (sx * (L / 2 - 0.1), 0, TOP - 0.005))

    def front(nu=7, nz=5):  # coarser weave on the back/sides: 16 shelves + 14 pedestals per shop, so triangles matter (target ~4k per shelf)
        for cx in (-3.75, 0.0, 3.75):
            weave_face(s, fy, cx - 1.55, cx + 1.55, 0.58, 3.3, nu, nz)
        for x in (-1.9, 1.9):
            bamboo_post(s, x, fy - 0.05, 0.4, 3.7, r=0.17)
        for z in (0.5, 3.4):  # bamboo rails with rope lashings where they meet the posts
            s.box("Straw", (L - 0.8, 0.14, 0.14), (0, fy - 0.1, z))
            for x in (-1.9, 1.9):
                s.box("Rope", (0.34, 0.2, 0.1), (x, fy - 0.1, z))
        fringe(s, -(L - 1.2) / 2, (L - 1.2) / 2, fy - 0.12, 3.68)

    front()
    on_face(s, math.pi, lambda: front(3, 3))
    on_face(s, math.pi / 2, lambda: weave_face(s, -(L / 2 - 0.2), -1.4, 1.4, 0.58, 3.3, 5, 4))
    on_face(s, -math.pi / 2, lambda: weave_face(s, -(L / 2 - 0.2), -1.4, 1.4, 0.58, 3.3, 5, 4))
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = sx * (L / 2 - 0.3), sy * (D / 2 - 0.3)
            bamboo_post(s, px, py, 0.4, 3.7, r=0.3)
            for i in range(5):
                s.box("Rope", (0.7, 0.7, 0.09), (px, py, 0.8 + i * 0.6))
            finial_banig(s, px, py, TOP)
    return s.build()


def pedestal_banig():
    s = Skin("PedestalBanig")
    banig_mats(s)
    W = 2.8
    s.box("Dark", (W, W, 0.35), (0, 0, 0.175))
    s.box("Brass", (W - 0.1, W - 0.1, 0.05), (0, 0, 0.37))
    s.box("Dark", (2.3, 2.3, 2.9), (0, 0, 1.85))
    s.box("Body", (2.6, 2.6, 0.25), (0, 0, 3.475))
    s.box("Brass", (2.64, 2.64, 0.05), (0, 0, 3.35))
    s.box("Body", (W, W, 0.6), (0, 0, 3.9))
    for sy in (-1, 1):
        s.box("Brass", (W - 0.2, 0.07, 0.01), (0, sy * (W / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Brass", (0.07, W - 0.2, 0.01), (sx * (W / 2 - 0.1), 0, TOP - 0.005))
    for k in range(4):
        def side():
            weave_face(s, -1.15, -0.95, 0.95, 0.65, 3.05, 5, 5)
            fringe(s, -1.1, 1.1, -1.32, 3.33, step=0.22)
        on_face(s, k * math.pi / 2, side)
    for sx in (-1, 1):
        for sy in (-1, 1):
            bamboo_post(s, sx * 1.25, sy * 1.25, 0.4, 3.35, r=0.17)
            finial_banig(s, sx * 1.15, sy * 1.15, TOP)
    return s.build()


def cashier_banig():
    """The nipa-hut counter: woven diamond-mat panels in bamboo frames, a thatched canopy on bamboo posts with a ragged fringe, glowing
    capiz lanterns, a basket of fruit, and a glowing lantern strip under the top."""
    s = Skin("CashierBanig")
    banig_mats(s)
    y_f, yb = counter_shell(s, "Body", "Dark", "Dark", "Brass", plinth_part="Dark", upright_part="Straw", shelf_part="Body", back_part="Dark")
    for cx in (-2.48, 0.0, 2.48):
        weave_face(s, y_f, cx - 1.05, cx + 1.05, 0.5, 2.62, 7, 5)
    for x in (-1.24, 1.24, -3.72, 3.72):
        bamboo_post(s, x, y_f - 0.06, 0.3, 2.8, r=0.15)
    for z in (0.42, 2.7):
        s.box("Straw", (CW - 0.5, 0.13, 0.13), (0, y_f - 0.1, z))
    on_face(s, math.pi / 2, lambda: weave_face(s, -(CW / 2 - 0.1), -0.85, 0.85, 0.5, 2.62, 4, 4))
    on_face(s, -math.pi / 2, lambda: weave_face(s, -(CW / 2 - 0.1), -0.85, 0.85, 0.5, 2.62, 4, 4))
    s.box("Glow", (CW - 0.5, 0.04, 0.06), (0, y_f - 0.12, 2.8))
    s.box("Brass", (CW + 0.22, 0.05, 0.05), (0, -(CD / 2 + 0.1), CH - 0.06))
    for x in (-3.0, -2.35):
        s.box("Pandan" if x < -2.5 else "Ube", (0.5, 0.4, 0.75), (x, yb, 1.6 + 0.375))
    for x in (-0.45, 0.35):
        for k in range(5):
            s.box("Receipt", (0.6, 0.5, 0.07), (x + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    for x in (-3.15, -2.15, -0.25, 2.05, 3.05):
        s.box("Body", (0.8, 0.7, 0.55), (x, yb, 0.675))
        s.box("Rope", (0.82, 0.12, 0.58), (x, yb, 0.69))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Brass", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Dark", "trim": "Brass", "body": "Pandan", "deck": "Capiz", "keys": "Orange", "pole": "Brass",
                     "frame": "Dark", "screen": "Glow", "drawer": "Body", "tray": "Ube", "inset": "Capiz",
                     "bellbase": "Dark", "bell": "Brass", "bill": "Bill", "collar": "Brass"})
    fruit_basket(s, -0.55, 0.75, CH)
    top = CH
    for sx in (-1, 1):
        for sy in (-1, 1):
            hz = 1.05 if sy < 0 else 1.45
            bamboo_post(s, sx * (CW / 2 - 0.2), sy * (CD / 2 - 0.2), top, top + hz, r=0.1)
            s.box("Brass", (0.3, 0.3, 0.06), (sx * (CW / 2 - 0.2), sy * (CD / 2 - 0.2), top + 0.03))
    slope = math.atan2(0.4, CD - 0.3)
    strips = 16
    sw = (CW - 0.1) / strips
    for i in range(strips):
        x = -(CW - 0.1) / 2 + sw * (i + 0.5)
        s.box("Straw" if i % 2 == 0 else "Thatch", (sw - 0.01, CD - 0.1, 0.1), (x, 0.0, top + 1.3), rot_x=slope)
    s.box("Dark", (CW - 0.1, 0.1, 0.1), (0, 0.0, top + 1.5))  # ridge pole
    fringe(s, -(CW - 0.2) / 2, (CW - 0.2) / 2, -(CD / 2 - 0.12), top + 1.12, step=0.22)
    for x in (-0.9, 1.0, 2.9):
        s.box("Rope", (0.03, 0.03, 0.25), (x, -0.2, top + 1.1))
        capiz_lantern(s, x, -0.2, top + 0.78, r=0.2)
    return s.build()


# ===== SPOOKY PARLOR (Robux theme pack #3, 2026-12-03): plum-black wood, candle-orange glow, jack-o'-lanterns, bats, cobwebs. Same contract as Beach/Banig. =====

def spooky_mats(s: Skin):
    s.mat("Body", "4A2F5E", roughness=0.85)       # plum wood
    s.mat("Dark", "1E1428", roughness=0.9)        # ink
    s.mat("Bone", "E9E1CE", roughness=0.7)
    s.mat("Pumpkin", "EE7A22", roughness=0.6)
    s.mat("Stem", "4E6B2E", roughness=0.8)
    s.mat("Wax", "F2E8D0", roughness=0.7)
    s.mat("Flame", "FFB347", emission=4.0)
    s.mat("Glow", "FF9A3C", emission=3.0)         # jack-o'-lantern faces
    s.mat("Web", "D8D4E0", roughness=0.5)
    s.mat("Iron", "2A2A33", metallic=0.8, roughness=0.4)
    s.mat("Slime", "7CD65A", emission=1.5)
    s.mat("Brass", "B98A3E", metallic=0.9, roughness=0.35)
    s.mat("Glass", "D8C8F0", roughness=0.05)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Receipt", "F4F0E8", roughness=0.6)


def pumpkin(s: Skin, x: float, y: float, z0: float, r: float = 0.42, face_dir: float = -1.0):
    """A jack-o'-lantern: squashed orange ball, green stem, glowing triangle eyes and a jagged mouth on the -Y (front) side."""
    zc = z0 + r * 0.85
    s.add("Pumpkin", c.sphere(f"{s.id}_Pump", r, (x, y, zc), scale=(1.0, 1.0, 0.85), segments=10, rings=6))
    s.box("Stem", (r * 0.28, r * 0.28, r * 0.35), (x, y, zc + r * 0.85))
    fy = y + face_dir * r * 0.9
    for dx in (-0.34, 0.34):
        s.box("Glow", (r * 0.3, 0.05, r * 0.3), (x + dx * r, fy, zc + r * 0.2))
    s.box("Glow", (r * 1.0, 0.05, r * 0.18), (x, fy, zc - r * 0.28))
    for k in (-0.4, 0.0, 0.4):
        s.box("Pumpkin", (r * 0.12, 0.06, r * 0.18), (x + k * r, fy - 0.0, zc - r * 0.28))  # teeth


def candle(s: Skin, x: float, y: float, z0: float, h: float = 0.5):
    cyl(s, "Wax", 0.09, h, (x, y, z0 + h / 2), verts=8)
    s.add("Flame", c.sphere(f"{s.id}_Flame", 0.07, (x, y, z0 + h + 0.08), scale=(1, 1, 1.5), segments=6, rings=4))
    cyl(s, "Wax", 0.12, 0.12, (x, y, z0 + h + 0.0), verts=8)  # a drip skirt


def bat(s: Skin, x: float, y: float, z: float, span: float = 0.7):
    s.box("Dark", (span * 0.22, 0.08, span * 0.22), (x, y, z))
    for sx in (-1, 1):
        s.box("Dark", (span * 0.36, 0.05, span * 0.2), (x + sx * span * 0.3, y, z + span * 0.02))
        s.box("Dark", (span * 0.2, 0.05, span * 0.12), (x + sx * span * 0.55, y, z - span * 0.04))


def cobweb(s: Skin, x: float, y: float, z: float, r: float = 0.6):
    """A corner web: fan of thin strands + two arcs of cross-threads (flat boxes, cheap)."""
    for k in range(5):
        a = k * math.pi / 8
        s.box("Web", (r, 0.02, 0.02), (x + math.cos(a) * r / 2, y, z - math.sin(a) * r / 2), rot_y=-a)
    for rr in (r * 0.45, r * 0.8):
        for k in range(4):
            a0 = (k + 0.5) * math.pi / 8
            s.box("Web", (rr * 0.38, 0.02, 0.02), (x + math.cos(a0) * rr, y, z - math.sin(a0) * rr), rot_y=-(a0 + math.pi / 2))


def arch_panel(s: Skin, plane: float, u0: float, u1: float, z0: float, z1: float):
    """A gothic arch window: dark panel, plum frame, a glowing slit and a bone cross-bar, pointed top built from two slanted boxes."""
    w, h = u1 - u0, z1 - z0
    um = (u0 + u1) / 2
    s.box("Dark", (w, 0.06, h), (um, plane, (z0 + z1) / 2))
    s.box("Glow", (w * 0.55, 0.05, h * 0.62), (um, plane - 0.04, z0 + h * 0.42))
    s.box("Dark", (w * 0.06, 0.07, h * 0.62), (um, plane - 0.06, z0 + h * 0.42))
    s.box("Dark", (w * 0.55, 0.07, h * 0.06), (um, plane - 0.06, z0 + h * 0.5))
    for sx in (-1, 1):
        s.box("Bone", (0.09, 0.09, h), (um + sx * (w / 2 - 0.045), plane - 0.05, (z0 + z1) / 2))
    s.box("Bone", (w, 0.09, 0.09), (um, plane - 0.05, z0 + 0.045))
    s.box("Bone", (w, 0.09, 0.09), (um, plane - 0.05, z1 - 0.045))
    for sx in (-1, 1):
        s.box("Bone", (w * 0.58, 0.09, 0.09), (um + sx * w * 0.2, plane - 0.05, z1 + 0.08), rot_y=sx * 0.5)


def shelf_spooky():
    s = Skin("ShelfSpooky")
    spooky_mats(s)
    L, D = 11.2, 4.2
    fy = -(D - 0.4) / 2
    s.box("Dark", (L - 0.2, D - 0.2, 0.4), (0, 0, 0.2))
    s.box("Brass", (L - 0.1, D - 0.1, 0.05), (0, 0, 0.42))
    s.box("Dark", (L - 0.4, D - 0.4, 3.2), (0, 0, 2.0))
    s.box("Body", (L, D, 0.5), (0, 0, 3.95))
    s.box("Dark", (L + 0.02, D + 0.02, 0.06), (0, 0, 3.7))
    for y in (-1.05, 1.05):
        s.box("Dark", (L - 0.3, 0.05, 0.01), (0, y, TOP - 0.005))
    for sy in (-1, 1):
        s.box("Brass", (L - 0.2, 0.07, 0.01), (0, sy * (D / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Brass", (0.07, D - 0.2, 0.01), (sx * (L / 2 - 0.1), 0, TOP - 0.005))

    def front():
        for cx in (-3.75, 0.0, 3.75):
            arch_panel(s, fy, cx - 1.4, cx + 1.4, 0.6, 3.1)
        for x in (-1.9, 1.9):
            s.box("Body", (0.3, 0.2, 3.2), (x, fy - 0.08, 2.0))
            s.box("Bone", (0.36, 0.24, 0.12), (x, fy - 0.08, 3.5))
        s.box("Bone", (L - 0.6, 0.12, 0.1), (0, fy - 0.1, 0.5))
        for k in range(9):  # dripping candle-wax fringe under the top
            x = -(L - 1.2) / 2 + (L - 1.2) * (k + 0.5) / 9
            s.box("Wax", (0.14, 0.07, 0.25 + 0.2 * ((k * 5) % 3) / 2), (x, fy - 0.06, 3.65 - 0.18))

    front()
    on_face(s, math.pi, front)
    on_face(s, math.pi / 2, lambda: arch_panel(s, -(L / 2 - 0.2), -1.2, 1.2, 0.6, 3.1))
    on_face(s, -math.pi / 2, lambda: arch_panel(s, -(L / 2 - 0.2), -1.2, 1.2, 0.6, 3.1))
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = sx * (L / 2 - 0.3), sy * (D / 2 - 0.3)
            s.box("Body", (0.55, 0.55, 3.3), (px, py, 2.05))
            s.box("Bone", (0.7, 0.7, 0.12), (px, py, 3.7))
    pumpkin(s, -(L / 2 - 0.45), -(D / 2 - 0.45), TOP, r=0.4)
    pumpkin(s, (L / 2 - 0.45), -(D / 2 - 0.45), TOP, r=0.4)
    for x in (-(L / 2 - 0.45), (L / 2 - 0.45)):
        candle(s, x, D / 2 - 0.45, TOP, 0.55)
    candle(s, -1.0, 0.2, TOP, 0.4)
    candle(s, 1.2, -0.2, TOP, 0.65)
    cobweb(s, -(L / 2 - 0.35), D / 2 - 0.4, TOP + 0.9, 0.7)
    return s.build()


def pedestal_spooky():
    s = Skin("PedestalSpooky")
    spooky_mats(s)
    W = 2.8
    s.box("Dark", (W, W, 0.35), (0, 0, 0.175))
    s.box("Brass", (W - 0.1, W - 0.1, 0.05), (0, 0, 0.37))
    s.box("Body", (2.3, 2.3, 2.9), (0, 0, 1.85))
    s.box("Body", (2.6, 2.6, 0.25), (0, 0, 3.475))
    s.box("Bone", (2.64, 2.64, 0.05), (0, 0, 3.35))
    s.box("Body", (W, W, 0.6), (0, 0, 3.9))
    for sy in (-1, 1):
        s.box("Brass", (W - 0.2, 0.07, 0.01), (0, sy * (W / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Brass", (0.07, W - 0.2, 0.01), (sx * (W / 2 - 0.1), 0, TOP - 0.005))
    for k in range(4):
        on_face(s, k * math.pi / 2, lambda: arch_panel(s, -1.15, -0.85, 0.85, 0.65, 3.0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            s.box("Bone", (0.3, 0.3, 3.0), (sx * 1.25, sy * 1.25, 1.9))
    pumpkin(s, -0.95, -0.95, TOP, r=0.33)
    candle(s, 0.95, 0.95, TOP, 0.5)
    candle(s, -0.95, 0.95, TOP, 0.35)
    return s.build()


def cashier_spooky():
    """The haunted counter: plum body with gothic arch panels, a bone-trimmed top, a bubbling cauldron, candles, a jack-o'-lantern and bats hanging from a cobwebbed canopy."""
    s = Skin("CashierSpooky")
    spooky_mats(s)
    y_f, yb = counter_shell(s, "Body", "Dark", "Dark", "Bone", plinth_part="Dark", upright_part="Bone", shelf_part="Body", back_part="Dark")
    for cx in (-2.48, 0.0, 2.48):
        arch_panel(s, y_f, cx - 1.0, cx + 1.0, 0.5, 2.6)
    for x in (-1.24, 1.24, -3.72, 3.72):
        s.box("Bone", (0.14, 0.14, 2.3), (x, y_f - 0.06, 1.6))
    on_face(s, math.pi / 2, lambda: arch_panel(s, -(CW / 2 - 0.1), -0.8, 0.8, 0.5, 2.6))
    on_face(s, -math.pi / 2, lambda: arch_panel(s, -(CW / 2 - 0.1), -0.8, 0.8, 0.5, 2.6))
    s.box("Glow", (CW - 0.5, 0.04, 0.06), (0, y_f - 0.12, 2.8))
    s.box("Bone", (CW + 0.22, 0.05, 0.05), (0, -(CD / 2 + 0.1), CH - 0.06))
    for x in (-3.0, -2.35):
        s.box("Dark" if x < -2.5 else "Body", (0.5, 0.4, 0.75), (x, yb, 1.6 + 0.375))
    for x in (-0.45, 0.35):
        for k in range(5):
            s.box("Receipt", (0.6, 0.5, 0.07), (x + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    for x in (-3.15, -2.15, -0.25, 2.05, 3.05):
        s.box("Body", (0.8, 0.7, 0.55), (x, yb, 0.675))
        s.box("Bone", (0.82, 0.12, 0.58), (x, yb, 0.69))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Brass", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Dark", "trim": "Bone", "body": "Body", "deck": "Dark", "keys": "Pumpkin", "pole": "Bone",
                     "frame": "Dark", "screen": "Glow", "drawer": "Body", "tray": "Dark", "inset": "Body",
                     "bellbase": "Dark", "bell": "Brass", "bill": "Bill", "collar": "Bone"})
    # the cauldron: iron pot, green glowing brew, two little bubbles
    cyl(s, "Iron", 0.42, 0.42, (-0.7, 0.75, CH + 0.21), verts=12)
    cyl(s, "Slime", 0.36, 0.05, (-0.7, 0.75, CH + 0.42), verts=12)
    for dx, r in ((-0.1, 0.07), (0.12, 0.05)):
        s.add("Slime", c.sphere(f"{s.id}_Bub", r, (-0.7 + dx, 0.75, CH + 0.5), segments=6, rings=4))
    pumpkin(s, 0.7, 0.9, CH, r=0.34)
    candle(s, -2.4, 0.9, CH, 0.45)
    candle(s, -1.9, 1.0, CH, 0.3)
    top = CH
    for sx in (-1, 1):
        for sy in (-1, 1):
            hz = 1.05 if sy < 0 else 1.45
            s.box("Bone", (0.16, 0.16, hz), (sx * (CW / 2 - 0.2), sy * (CD / 2 - 0.2), top + hz / 2))
    slope = math.atan2(0.4, CD - 0.3)
    s.box("Dark", (CW - 0.1, CD - 0.1, 0.12), (0, 0.0, top + 1.3), rot_x=slope)
    for sx in (-1, 1):  # two crossing ridge beams in bone
        s.box("Bone", (0.12, CD - 0.1, 0.14), (sx * (CW / 2 - 0.35), 0.0, top + 1.3), rot_x=slope)
    s.box("Bone", (CW - 0.1, 0.12, 0.12), (0, -(CD / 2 - 0.12), top + 1.12))
    for k, x in enumerate((-3.2, -1.6, 0.0, 1.7, 3.3)):
        ln = 0.35 + 0.25 * ((k * 3) % 3) / 2
        s.box("Wax", (0.14, 0.07, ln), (x, -(CD / 2 - 0.12), top + 1.12 - ln / 2 - 0.06))  # wax drips along the canopy edge
    for x, z in ((-2.6, top + 0.62), (0.9, top + 0.5), (3.0, top + 0.66)):
        s.box("Iron", (0.025, 0.025, 0.3), (x, -0.2, top + 1.12))
        bat(s, x, -0.2, z, span=0.62)
    cobweb(s, -(CW / 2 - 0.25), -(CD / 2 - 0.2), top + 1.25, 0.8)
    return s.build()


# ===== WINTER LODGE (Robux theme pack #4, 2026-12-03): stacked pine logs, snow caps, icicles, knit Nordic panels, pine trees, ember-warm glow. =====

def winter_mats(s: Skin):
    s.mat("Log", "8A5A34", roughness=0.9)         # pine logs
    s.mat("LogDark", "6B4226", roughness=0.9)
    s.mat("Chink", "E8DCC4", roughness=0.95)      # cream chinking between logs
    s.mat("Snow", "F4F8FF", roughness=0.9)
    s.mat("Ice", "BFE3F5", roughness=0.1)
    s.mat("Navy", "2B3F5C", roughness=0.9)        # knit navy
    s.mat("Red", "C23B3B", roughness=0.9)
    s.mat("Cream", "F1E8D6", roughness=0.9)
    s.mat("Pine", "2F6B47", roughness=0.9)
    s.mat("Iron", "2A2A33", metallic=0.8, roughness=0.4)
    s.mat("Glow", "FFB066", emission=3.0)
    s.mat("Brass", "C99A4A", metallic=0.9, roughness=0.35)
    s.mat("Glass", "E4F2F8", roughness=0.05)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Receipt", "F4F0E8", roughness=0.6)


def log_wall(s: Skin, plane: float, u0: float, u1: float, z0: float, z1: float, rows: int):
    """A log-cabin wall on the FRONT (-Y) side: horizontal logs in two alternating tones, cream chinking lines between them."""
    h = (z1 - z0) / rows
    um, w = (u0 + u1) / 2, u1 - u0
    s.box("Chink", (w, 0.05, z1 - z0), (um, plane - 0.01, (z0 + z1) / 2))
    for r in range(rows):
        off = 0.0 if r % 2 == 0 else 0.06
        s.box("Log" if r % 2 == 0 else "LogDark", (w - 0.04 - off, 0.16, h * 0.86), (um, plane - 0.08 - off * 0.5, z0 + h * (r + 0.5)))


def knit_panel(s: Skin, plane: float, u0: float, u1: float, z0: float, z1: float):
    """A Nordic knit panel: navy field, cream border stripes, a red band and a cream snowflake (a plus and an x) in the middle."""
    w, h = u1 - u0, z1 - z0
    um, zm = (u0 + u1) / 2, (z0 + z1) / 2
    s.box("Navy", (w, 0.07, h), (um, plane, zm))
    for z in (z0 + h * 0.08, z1 - h * 0.08):
        s.box("Cream", (w, 0.08, h * 0.05), (um, plane - 0.02, z))
        s.box("Red", (w, 0.08, h * 0.05), (um, plane - 0.02, z + (0.06 * h if z < zm else -0.06 * h)))
    s.box("Cream", (w * 0.55, 0.09, h * 0.07), (um, plane - 0.03, zm))
    s.box("Cream", (w * 0.07, 0.09, h * 0.5), (um, plane - 0.03, zm))
    for sg in (-1, 1):
        s.box("Cream", (w * 0.45, 0.09, h * 0.06), (um, plane - 0.03, zm), rot_y=sg * math.pi / 4)
    for dx, dz in ((-0.3, 0.3), (0.3, 0.3), (-0.3, -0.3), (0.3, -0.3)):
        s.box("Red", (w * 0.1, 0.09, w * 0.1), (um + dx * w, plane - 0.03, zm + dz * h * 0.8))


def icicles(s: Skin, x0: float, x1: float, y: float, z_top: float, step: float = 0.28):
    n = max(3, int((x1 - x0) / step))
    for i in range(n):
        x = x0 + (x1 - x0) * (i + 0.5) / n
        ln = 0.3 + 0.5 * ((i * 5) % 4) / 3
        s.box("Ice", (step * 0.45, 0.08, ln), (x, y, z_top - ln / 2))
        s.box("Ice", (step * 0.22, 0.07, ln * 1.25), (x, y - 0.01, z_top - ln * 0.62))


def snow_cap(s: Skin, cx: float, cy: float, w: float, d: float, z: float):
    """A lumpy snow blanket: a slab with two stacked smaller slabs and rounded drifts at the edges."""
    s.box("Snow", (w, d, 0.16), (cx, cy, z + 0.08))
    s.box("Snow", (w * 0.8, d * 0.75, 0.14), (cx + w * 0.04, cy, z + 0.22))
    for k, sx in enumerate((-1, 1)):
        s.add("Snow", c.sphere(f"{s.id}_Drift", 0.22, (cx + sx * (w / 2 - 0.1), cy - d * 0.2 * (1 - 2 * (k % 2)), z + 0.12), scale=(1.2, 1.0, 0.7), segments=8, rings=5))


def pine_tree(s: Skin, x: float, y: float, z0: float, h: float = 1.1):
    s.box("LogDark", (0.12, 0.12, 0.2), (x, y, z0 + 0.1))
    for i, (r, zc) in enumerate(((0.38, 0.38), (0.3, 0.68), (0.2, 0.95))):
        cone = c.cone(f"{s.id}_Pine{i}", r, (x, y, z0 + zc * h), 0.5 * h) if hasattr(c, "cone") else None
        if cone is not None:
            s.add("Pine", cone)
        else:
            s.box("Pine", (r * 1.6, r * 1.6, 0.34 * h), (x, y, z0 + zc * h))
    s.box("Snow", (0.14, 0.14, 0.08), (x, y, z0 + h + 0.02))


def lantern(s: Skin, x: float, y: float, z0: float):
    s.box("Iron", (0.34, 0.34, 0.05), (x, y, z0 + 0.025))
    s.box("Glow", (0.22, 0.22, 0.3), (x, y, z0 + 0.2))
    for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        s.box("Iron", (0.04, 0.04, 0.34), (x + dx * 0.12, y + dy * 0.12, z0 + 0.2))
    s.box("Iron", (0.34, 0.34, 0.05), (x, y, z0 + 0.4))
    s.box("Snow", (0.3, 0.3, 0.06), (x, y, z0 + 0.45))


def shelf_winter():
    s = Skin("ShelfWinter")
    winter_mats(s)
    L, D = 11.2, 4.2
    fy = -(D - 0.4) / 2
    s.box("LogDark", (L - 0.2, D - 0.2, 0.4), (0, 0, 0.2))
    s.box("Iron", (L - 0.1, D - 0.1, 0.05), (0, 0, 0.42))
    s.box("LogDark", (L - 0.4, D - 0.4, 3.2), (0, 0, 2.0))
    s.box("Log", (L, D, 0.5), (0, 0, 3.95))
    s.box("Iron", (L + 0.02, D + 0.02, 0.05), (0, 0, 3.7))
    for y in (-1.05, 1.05):
        s.box("LogDark", (L - 0.3, 0.05, 0.01), (0, y, TOP - 0.005))
    for sy in (-1, 1):
        s.box("Iron", (L - 0.2, 0.07, 0.01), (0, sy * (D / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Iron", (0.07, D - 0.2, 0.01), (sx * (L / 2 - 0.1), 0, TOP - 0.005))

    def front(rows=8):
        for cx in (-3.75, 0.0, 3.75):
            knit_panel(s, fy, cx - 1.45, cx + 1.45, 0.62, 3.2)
        for x in (-1.9, 1.9):
            log_wall(s, fy - 0.05, x - 0.22, x + 0.22, 0.4, 3.6, rows)
        s.box("Iron", (L - 0.6, 0.1, 0.1), (0, fy - 0.12, 0.5))
        icicles(s, -(L - 1.0) / 2, (L - 1.0) / 2, fy - 0.1, 3.68)

    front()
    on_face(s, math.pi, lambda: front(4))
    on_face(s, math.pi / 2, lambda: knit_panel(s, -(L / 2 - 0.2), -1.3, 1.3, 0.62, 3.2))
    on_face(s, -math.pi / 2, lambda: knit_panel(s, -(L / 2 - 0.2), -1.3, 1.3, 0.62, 3.2))
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = sx * (L / 2 - 0.3), sy * (D / 2 - 0.3)
            s.box("Log", (0.6, 0.6, 3.3), (px, py, 2.05))
            for k in range(5):
                s.box("LogDark", (0.64, 0.64, 0.05), (px, py, 0.9 + k * 0.6))
    snow_cap(s, 0, 0, L - 0.3, D - 0.3, TOP)
    pine_tree(s, -(L / 2 - 0.9), -(D / 2 - 0.9), TOP + 0.3, 1.2)
    pine_tree(s, (L / 2 - 0.9), (D / 2 - 0.9), TOP + 0.3, 1.0)
    lantern(s, (L / 2 - 0.7), -(D / 2 - 0.7), TOP + 0.25)
    lantern(s, -(L / 2 - 0.7), (D / 2 - 0.7), TOP + 0.25)
    return s.build()


def pedestal_winter():
    s = Skin("PedestalWinter")
    winter_mats(s)
    W = 2.8
    s.box("LogDark", (W, W, 0.35), (0, 0, 0.175))
    s.box("Iron", (W - 0.1, W - 0.1, 0.05), (0, 0, 0.37))
    s.box("LogDark", (2.3, 2.3, 2.9), (0, 0, 1.85))
    s.box("Log", (2.6, 2.6, 0.25), (0, 0, 3.475))
    s.box("Iron", (2.64, 2.64, 0.05), (0, 0, 3.35))
    s.box("Log", (W, W, 0.6), (0, 0, 3.9))
    for sy in (-1, 1):
        s.box("Iron", (W - 0.2, 0.07, 0.01), (0, sy * (W / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Iron", (0.07, W - 0.2, 0.01), (sx * (W / 2 - 0.1), 0, TOP - 0.005))
    for k in range(4):
        on_face(s, k * math.pi / 2, lambda: knit_panel(s, -1.15, -0.9, 0.9, 0.65, 3.05))
    for sx in (-1, 1):
        for sy in (-1, 1):
            s.box("Log", (0.34, 0.34, 3.0), (sx * 1.25, sy * 1.25, 1.9))
    snow_cap(s, 0, 0, W - 0.2, W - 0.2, TOP)
    pine_tree(s, -0.8, -0.8, TOP + 0.3, 0.9)
    lantern(s, 0.8, 0.8, TOP + 0.25)
    return s.build()


def cashier_winter():
    """The lodge counter: stacked-log body with knit panels, a snow-topped pitched roof on log posts with icicles, warm lanterns, a pine tree and a mug of cocoa."""
    s = Skin("CashierWinter")
    winter_mats(s)
    y_f, yb = counter_shell(s, "Log", "LogDark", "LogDark", "Iron", plinth_part="LogDark", upright_part="Log", shelf_part="Log", back_part="LogDark")
    for cx in (-2.48, 0.0, 2.48):
        knit_panel(s, y_f, cx - 1.05, cx + 1.05, 0.5, 2.62)
    for x in (-1.24, 1.24, -3.72, 3.72):
        log_wall(s, y_f - 0.06, x - 0.14, x + 0.14, 0.3, 2.8, 6)
    on_face(s, math.pi / 2, lambda: knit_panel(s, -(CW / 2 - 0.1), -0.85, 0.85, 0.5, 2.62))
    on_face(s, -math.pi / 2, lambda: knit_panel(s, -(CW / 2 - 0.1), -0.85, 0.85, 0.5, 2.62))
    s.box("Glow", (CW - 0.5, 0.04, 0.06), (0, y_f - 0.12, 2.8))
    s.box("Iron", (CW + 0.22, 0.05, 0.05), (0, -(CD / 2 + 0.1), CH - 0.06))
    for x in (-3.0, -2.35):
        s.box("Navy" if x < -2.5 else "Red", (0.5, 0.4, 0.75), (x, yb, 1.6 + 0.375))
    for x in (-0.45, 0.35):
        for k in range(5):
            s.box("Receipt", (0.6, 0.5, 0.07), (x + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    for x in (-3.15, -2.15, -0.25, 2.05, 3.05):
        s.box("Log", (0.8, 0.7, 0.55), (x, yb, 0.675))
        s.box("Chink", (0.82, 0.12, 0.58), (x, yb, 0.69))
    s.box("LogDark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Brass", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "LogDark", "trim": "Iron", "body": "Navy", "deck": "Cream", "keys": "Red", "pole": "Iron",
                     "frame": "LogDark", "screen": "Glow", "drawer": "Log", "tray": "Navy", "inset": "Cream",
                     "bellbase": "LogDark", "bell": "Brass", "bill": "Bill", "collar": "Iron"})
    # a mug of cocoa and a small pine tree on the counter
    cyl(s, "Cream", 0.2, 0.3, (-0.7, 0.8, CH + 0.15), verts=10)
    cyl(s, "LogDark", 0.17, 0.04, (-0.7, 0.8, CH + 0.3), verts=10)
    s.box("Cream", (0.1, 0.06, 0.16), (-0.5, 0.8, CH + 0.16))
    pine_tree(s, 0.8, 0.9, CH, 1.0)
    top = CH
    for sx in (-1, 1):
        for sy in (-1, 1):
            hz = 1.05 if sy < 0 else 1.45
            s.box("Log", (0.24, 0.24, hz), (sx * (CW / 2 - 0.2), sy * (CD / 2 - 0.2), top + hz / 2))
    slope = math.atan2(0.4, CD - 0.3)
    s.box("LogDark", (CW - 0.1, CD - 0.1, 0.14), (0, 0.0, top + 1.3), rot_x=slope)
    s.box("Snow", (CW - 0.2, CD - 0.25, 0.14), (0, 0.0, top + 1.42), rot_x=slope)
    s.box("Snow", (CW - 0.6, CD * 0.6, 0.12), (0, 0.05, top + 1.52), rot_x=slope)
    s.box("Log", (CW - 0.1, 0.14, 0.14), (0, -(CD / 2 - 0.12), top + 1.12))
    icicles(s, -(CW - 0.4) / 2, (CW - 0.4) / 2, -(CD / 2 - 0.12), top + 1.05, step=0.3)
    for x in (-2.7, 0.9, 3.0):
        s.box("Iron", (0.025, 0.025, 0.28), (x, -0.2, top + 1.12))
        lantern(s, x, -0.2, top + 0.5)
    return s.build()


# ===== RETRO ARCADE / COZY CABIN / PASKO packs (2026-12-03): upgrades of the three older paid themes to the same full-pack standard as Beach, Banig, Spooky and Winter. =====

# ---------- shared tiny helpers ----------

def pixels(s: Skin, plane: float, cx: float, cz: float, rows, cell: float, part: str, depth: float = 0.07):
    """Pixel art on the FRONT (-Y) side: every '#' becomes one little box."""
    cols = len(rows[0])
    for r, row in enumerate(rows):
        for q, ch in enumerate(row):
            if ch == "#":
                s.box(part, (cell * 0.92, depth, cell * 0.92), (cx + (q - (cols - 1) / 2) * cell, plane - depth / 2, cz + ((len(rows) - 1) / 2 - r) * cell))


def stand_up_post(s: Skin, part: str, x: float, y: float, z0: float, z1: float, w: float = 0.3):
    s.box(part, (w, w, z1 - z0), (x, y, (z0 + z1) / 2))


def pine(s: Skin, x: float, y: float, z0: float, h: float = 1.1, snow: bool = False):
    s.box("LogDark" if "LogDark" in s.mats else "Dark", (0.12, 0.12, 0.2), (x, y, z0 + 0.1))
    for r, zc in ((0.38, 0.38), (0.3, 0.68), (0.2, 0.95)):
        s.box("Pine", (r * 1.6, r * 1.6, 0.34 * h), (x, y, z0 + zc * h))


# ---------- RETRO ARCADE ----------

INVADER = ["..#.....#..", "...#...#...", "..#######..", ".##.###.##.", "###########", "#.#######.#", "#.#.....#.#", "...##.##..."]
HEART = [".##...##.", "#########", "#########", "#########", ".#######.", "..#####..", "...###...", "....#...."]
GHOST = ["..#####..", ".#######.", "##.###.##", "#########", "#########", "#########", "#########", "#.##.##.#"]
STAR = ["...#...", "...#...", "#######", ".#####.", "..###..", ".##.##.", ".#...#."]


def arcade_mats(s: Skin):
    s.mat("Body", "2A2250", roughness=0.6)
    s.mat("Dark", "120E26", roughness=0.7)
    s.mat("Black", "0A0A12", roughness=0.3)
    s.mat("Pink", "FF4FA3", emission=3.0)
    s.mat("Cyan", "3DE6FF", emission=3.0)
    s.mat("Yellow", "FFE14D", emission=3.0)
    s.mat("Green", "5CFF8A", emission=2.5)
    s.mat("Red", "FF4D4D", emission=2.5)
    s.mat("Chrome", "B8BCD0", metallic=0.9, roughness=0.25)
    s.mat("Glass", "C8E6FF", roughness=0.05)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Receipt", "F4F0E8", roughness=0.6)


def arcade_screen(s: Skin, plane: float, u0: float, u1: float, z0: float, z1: float, art=None, color: str = "Pink", bezel: str = "Cyan"):
    w, h = u1 - u0, z1 - z0
    um, zm = (u0 + u1) / 2, (z0 + z1) / 2
    s.box("Dark", (w, 0.06, h), (um, plane, zm))
    s.box("Black", (w * 0.88, 0.07, h * 0.88), (um, plane - 0.03, zm))
    for sx in (-1, 1):
        s.box(bezel, (0.06, 0.07, h), (um + sx * (w / 2 - 0.03), plane - 0.05, zm))
    for sz in (-1, 1):
        s.box(bezel, (w, 0.07, 0.06), (um, plane - 0.05, zm + sz * (h / 2 - 0.03)))
    if art:
        cell = min(w * 0.7 / len(art[0]), h * 0.62 / len(art))
        pixels(s, plane - 0.05, um, zm, art, cell, color)
    else:
        s.box(color, (w * 0.5, 0.06, 0.08), (um, plane - 0.07, zm))


def joystick(s: Skin, x: float, y: float, z0: float):
    s.box("Dark", (0.8, 0.5, 0.1), (x, y, z0 + 0.05))
    cyl(s, "Chrome", 0.05, 0.4, (x - 0.2, y, z0 + 0.3), verts=8)
    s.add("Red", c.sphere("%s_Knob" % s.id, 0.11, (x - 0.2, y, z0 + 0.55), segments=8, rings=5))
    for k, part in enumerate(("Pink", "Yellow", "Cyan")):
        cyl(s, part, 0.07, 0.08, (x + 0.05 + k * 0.17, y, z0 + 0.14), verts=8)


def shelf_arcade():
    s = Skin("ShelfArcade")
    arcade_mats(s)
    L, D = 11.2, 4.2
    fy = -(D - 0.4) / 2
    s.box("Dark", (L - 0.2, D - 0.2, 0.4), (0, 0, 0.2))
    s.box("Cyan", (L - 0.1, D - 0.1, 0.05), (0, 0, 0.42))
    s.box("Dark", (L - 0.4, D - 0.4, 3.2), (0, 0, 2.0))
    s.box("Body", (L, D, 0.5), (0, 0, 3.95))
    s.box("Pink", (L + 0.02, D + 0.02, 0.05), (0, 0, 3.7))
    for y in (-1.05, 1.05):
        s.box("Dark", (L - 0.3, 0.05, 0.01), (0, y, TOP - 0.005))
    for sy in (-1, 1):
        s.box("Cyan", (L - 0.2, 0.07, 0.01), (0, sy * (D / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Cyan", (0.07, D - 0.2, 0.01), (sx * (L / 2 - 0.1), 0, TOP - 0.005))

    def front(art=True):
        arts = ((INVADER, "Pink"), (HEART, "Yellow"), (GHOST, "Cyan"))
        for k, cx in enumerate((-3.75, 0.0, 3.75)):
            arcade_screen(s, fy, cx - 1.4, cx + 1.4, 0.6, 3.1, arts[k][0] if art else None, arts[k][1])
        for x in (-1.9, 1.9):
            s.box("Body", (0.3, 0.2, 3.2), (x, fy - 0.08, 2.0))
            s.box("Pink", (0.06, 0.06, 3.0), (x, fy - 0.2, 2.0))
        s.box("Cyan", (L - 0.6, 0.1, 0.08), (0, fy - 0.12, 0.5))

    front()
    on_face(s, math.pi, lambda: front(False))
    on_face(s, math.pi / 2, lambda: arcade_screen(s, -(L / 2 - 0.2), -1.2, 1.2, 0.6, 3.1, STAR, "Green"))
    on_face(s, -math.pi / 2, lambda: arcade_screen(s, -(L / 2 - 0.2), -1.2, 1.2, 0.6, 3.1, STAR, "Green"))
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = sx * (L / 2 - 0.3), sy * (D / 2 - 0.3)
            stand_up_post(s, "Body", px, py, 0.4, 3.7, 0.55)
            s.box("Cyan", (0.08, 0.08, 3.2), (px - sx * 0.2, py - sy * 0.2, 2.05))
            s.box("Pink", (0.5, 0.5, 0.18), (px, py, TOP + 0.09))
            s.box("Yellow", (0.24, 0.24, 0.24), (px, py, TOP + 0.3))
    joystick(s, -2.3, -D / 2 + 0.8, TOP)
    joystick(s, 2.3, -D / 2 + 0.8, TOP)
    return s.build()


def pedestal_arcade():
    s = Skin("PedestalArcade")
    arcade_mats(s)
    W = 2.8
    s.box("Dark", (W, W, 0.35), (0, 0, 0.175))
    s.box("Cyan", (W - 0.1, W - 0.1, 0.05), (0, 0, 0.37))
    s.box("Dark", (2.3, 2.3, 2.9), (0, 0, 1.85))
    s.box("Body", (2.6, 2.6, 0.25), (0, 0, 3.475))
    s.box("Pink", (2.64, 2.64, 0.05), (0, 0, 3.35))
    s.box("Body", (W, W, 0.6), (0, 0, 3.9))
    for sy in (-1, 1):
        s.box("Cyan", (W - 0.2, 0.07, 0.01), (0, sy * (W / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Cyan", (0.07, W - 0.2, 0.01), (sx * (W / 2 - 0.1), 0, TOP - 0.005))
    sprites = ((INVADER, "Pink"), (HEART, "Yellow"), (GHOST, "Cyan"), (STAR, "Green"))
    for k in range(4):
        on_face(s, k * math.pi / 2, lambda k=k: arcade_screen(s, -1.15, -0.9, 0.9, 0.65, 3.05, sprites[k][0], sprites[k][1]))
    for sx in (-1, 1):
        for sy in (-1, 1):
            stand_up_post(s, "Body", sx * 1.25, sy * 1.25, 0.4, 3.35, 0.3)
            s.box("Pink", (0.07, 0.07, 2.9), (sx * 1.1, sy * 1.1, 1.9))
            s.box("Yellow", (0.2, 0.2, 0.2), (sx * 1.15, sy * 1.15, TOP + 0.1))
    return s.build()


def cashier_arcade():
    """The arcade counter: pixel-art screens on the front, a glowing marquee over the register with a coin and a star, a joystick, a neon strip and a coin bowl."""
    s = Skin("CashierArcade")
    arcade_mats(s)
    y_f, yb = counter_shell(s, "Body", "Dark", "Dark", "Cyan", plinth_part="Dark", upright_part="Dark", shelf_part="Body", back_part="Dark")
    arts = ((INVADER, "Pink"), (HEART, "Yellow"), (GHOST, "Cyan"))
    for k, cx in enumerate((-2.48, 0.0, 2.48)):
        arcade_screen(s, y_f, cx - 1.0, cx + 1.0, 0.5, 2.6, arts[k][0], arts[k][1])
    for x in (-1.24, 1.24, -3.72, 3.72):
        s.box("Body", (0.14, 0.14, 2.3), (x, y_f - 0.06, 1.6))
        s.box("Pink", (0.04, 0.04, 2.1), (x, y_f - 0.14, 1.6))
    on_face(s, math.pi / 2, lambda: arcade_screen(s, -(CW / 2 - 0.1), -0.8, 0.8, 0.5, 2.6, STAR, "Green"))
    on_face(s, -math.pi / 2, lambda: arcade_screen(s, -(CW / 2 - 0.1), -0.8, 0.8, 0.5, 2.6, STAR, "Green"))
    s.box("Cyan", (CW - 0.5, 0.04, 0.06), (0, y_f - 0.12, 2.8))
    s.box("Pink", (CW + 0.22, 0.05, 0.05), (0, -(CD / 2 + 0.1), CH - 0.06))
    for x in (-3.0, -2.35):
        s.box("Pink" if x < -2.5 else "Cyan", (0.5, 0.4, 0.75), (x, yb, 1.6 + 0.375))
    for x in (-0.45, 0.35):
        for k in range(5):
            s.box("Receipt", (0.6, 0.5, 0.07), (x + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    for x in (-3.15, -2.15, -0.25, 2.05, 3.05):
        s.box("Body", (0.8, 0.7, 0.55), (x, yb, 0.675))
        s.box("Cyan", (0.82, 0.12, 0.58), (x, yb, 0.69))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Yellow", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Dark", "trim": "Cyan", "body": "Body", "deck": "Black", "keys": "Pink", "pole": "Chrome",
                     "frame": "Dark", "screen": "Green", "drawer": "Body", "tray": "Dark", "inset": "Black",
                     "bellbase": "Dark", "bell": "Yellow", "bill": "Bill", "collar": "Cyan"})
    joystick(s, -0.9, 0.85, CH)
    cyl(s, "Dark", 0.3, 0.2, (1.1, 0.85, CH + 0.1), verts=10)  # coin bowl with glowing coins
    for k in range(4):
        cyl(s, "Yellow", 0.1, 0.04, (1.1 + (k % 2) * 0.1 - 0.05, 0.85 + (k // 2) * 0.1 - 0.05, CH + 0.22 + 0.04 * k), verts=8)
    top = CH
    for sx in (-1, 1):
        s.box("Body", (0.2, 0.2, 1.9), (sx * (CW / 2 - 0.2), CD / 2 - 0.2, top + 0.95))
        s.box("Cyan", (0.05, 0.05, 1.8), (sx * (CW / 2 - 0.2), CD / 2 - 0.34, top + 0.95))
    s.box("Dark", (CW - 0.3, 0.3, 1.0), (0, CD / 2 - 0.2, top + 1.8))   # the marquee sign
    s.box("Pink", (CW - 0.3, 0.06, 0.08), (0, CD / 2 - 0.4, top + 2.25))
    s.box("Pink", (CW - 0.3, 0.06, 0.08), (0, CD / 2 - 0.4, top + 1.35))
    cyl_y = CD / 2 - 0.4
    pixels(s, cyl_y, -2.0, top + 1.8, STAR, 0.1, "Yellow")
    pixels(s, cyl_y, 2.0, top + 1.8, STAR, 0.1, "Yellow")
    pixels(s, cyl_y, 0.0, top + 1.8, INVADER, 0.07, "Cyan")
    return s.build()


# ---------- COZY CABIN ----------

def cabin_mats(s: Skin):
    s.mat("Log", "9A6B3F", roughness=0.9)
    s.mat("LogDark", "74502C", roughness=0.9)
    s.mat("Chink", "DCC9A5", roughness=0.95)
    s.mat("Stone", "8E8E94", roughness=0.9)
    s.mat("StoneDark", "6C6C74", roughness=0.9)
    s.mat("Red", "B83A2E", roughness=0.9)
    s.mat("Black", "1E1E22", roughness=0.9)
    s.mat("Pine", "2F6B47", roughness=0.9)
    s.mat("Shingle", "6B3E26", roughness=0.95)
    s.mat("Cream", "F1E8D6", roughness=0.9)
    s.mat("Iron", "2A2A33", metallic=0.8, roughness=0.4)
    s.mat("Glow", "FFB066", emission=3.0)
    s.mat("Brass", "C99A4A", metallic=0.9, roughness=0.35)
    s.mat("Glass", "E4F2F8", roughness=0.05)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Receipt", "F4F0E8", roughness=0.6)


def plaid(s: Skin, plane: float, u0: float, u1: float, z0: float, z1: float, nu: int = 6, nz: int = 5):
    """Buffalo plaid: a red field with black squares in a checkerboard."""
    w, h = u1 - u0, z1 - z0
    um, zm = (u0 + u1) / 2, (z0 + z1) / 2
    s.box("Red", (w, 0.07, h), (um, plane, zm))
    cw, ch = w / nu, h / nz
    for i in range(nu):
        for j in range(nz):
            if (i + j) % 2 == 0:
                s.box("Black", (cw * 0.98, 0.05, ch * 0.98), (u0 + cw * (i + 0.5), plane - 0.04, z0 + ch * (j + 0.5)))
    s.box("Cream", (w, 0.06, 0.06), (um, plane - 0.05, z0 + 0.03))
    s.box("Cream", (w, 0.06, 0.06), (um, plane - 0.05, z1 - 0.03))


def log_post(s: Skin, x: float, y: float, z0: float, z1: float, w: float = 0.4):
    rows = max(3, int((z1 - z0) / 0.5))
    h = (z1 - z0) / rows
    for r in range(rows):
        s.box("Log" if r % 2 == 0 else "LogDark", (w + (0.04 if r % 2 else 0), w + (0.04 if r % 2 else 0), h * 0.9), (x, y, z0 + h * (r + 0.5)))


def stone_base(s: Skin, w: float, d: float, h: float = 0.4):
    s.box("StoneDark", (w, d, h * 0.6), (0, 0, h * 0.3))
    n = int(w / 0.8)
    for i in range(n):
        x = -w / 2 + w * (i + 0.5) / n
        s.box("Stone" if i % 2 else "StoneDark", (w / n * 0.94, d * 0.96, h * 0.45), (x, 0, h * 0.62 + 0.0))


def cabin_lantern(s: Skin, x: float, y: float, z0: float):
    s.box("Iron", (0.3, 0.3, 0.05), (x, y, z0 + 0.025))
    s.box("Glow", (0.2, 0.2, 0.28), (x, y, z0 + 0.19))
    for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        s.box("Iron", (0.04, 0.04, 0.32), (x + dx * 0.11, y + dy * 0.11, z0 + 0.19))
    s.box("Iron", (0.3, 0.3, 0.05), (x, y, z0 + 0.37))


def shelf_cabin():
    s = Skin("ShelfCabin")
    cabin_mats(s)
    L, D = 11.2, 4.2
    fy = -(D - 0.4) / 2
    stone_base(s, L - 0.2, D - 0.2, 0.4)
    s.box("Iron", (L - 0.1, D - 0.1, 0.05), (0, 0, 0.42))
    s.box("LogDark", (L - 0.4, D - 0.4, 3.2), (0, 0, 2.0))
    s.box("Log", (L, D, 0.5), (0, 0, 3.95))
    s.box("Iron", (L + 0.02, D + 0.02, 0.05), (0, 0, 3.7))
    for y in (-1.05, 1.05):
        s.box("LogDark", (L - 0.3, 0.05, 0.01), (0, y, TOP - 0.005))
    for sy in (-1, 1):
        s.box("Iron", (L - 0.2, 0.07, 0.01), (0, sy * (D / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Iron", (0.07, D - 0.2, 0.01), (sx * (L / 2 - 0.1), 0, TOP - 0.005))

    def front(nu=10, nz=8):
        for cx in (-3.75, 0.0, 3.75):
            plaid(s, fy, cx - 1.45, cx + 1.45, 0.62, 3.2, nu, nz)
        for x in (-1.9, 1.9):
            log_post(s, x, fy - 0.05, 0.4, 3.6, 0.36)
        s.box("Iron", (L - 0.6, 0.1, 0.1), (0, fy - 0.12, 0.5))
        for k in range(12):  # a shingle fringe under the top
            x = -(L - 1.0) / 2 + (L - 1.0) * (k + 0.5) / 12
            s.box("Shingle", (0.46, 0.08, 0.28 + 0.12 * (k % 2)), (x, fy - 0.1, 3.58 - 0.14))

    front()
    on_face(s, math.pi, lambda: front(4, 3))
    on_face(s, math.pi / 2, lambda: plaid(s, -(L / 2 - 0.2), -1.3, 1.3, 0.62, 3.2, 6, 6))
    on_face(s, -math.pi / 2, lambda: plaid(s, -(L / 2 - 0.2), -1.3, 1.3, 0.62, 3.2, 6, 6))
    for sx in (-1, 1):
        for sy in (-1, 1):
            log_post(s, sx * (L / 2 - 0.3), sy * (D / 2 - 0.3), 0.4, 3.7, 0.56)
    pine(s, -(L / 2 - 0.9), -(D / 2 - 0.9), TOP + 0.05, 1.2)
    pine(s, (L / 2 - 0.9), (D / 2 - 0.9), TOP + 0.05, 1.0)
    cabin_lantern(s, (L / 2 - 0.7), -(D / 2 - 0.7), TOP)
    cabin_lantern(s, -(L / 2 - 0.7), (D / 2 - 0.7), TOP)
    cyl(s, "Cream", 0.16, 0.24, (0.4, -0.3, TOP + 0.12), verts=10)  # a mug
    return s.build()


def pedestal_cabin():
    s = Skin("PedestalCabin")
    cabin_mats(s)
    W = 2.8
    stone_base(s, W, W, 0.4)
    s.box("Iron", (W - 0.1, W - 0.1, 0.05), (0, 0, 0.42))
    s.box("LogDark", (2.3, 2.3, 2.9), (0, 0, 1.85))
    s.box("Log", (2.6, 2.6, 0.25), (0, 0, 3.475))
    s.box("Iron", (2.64, 2.64, 0.05), (0, 0, 3.35))
    s.box("Log", (W, W, 0.6), (0, 0, 3.9))
    for sy in (-1, 1):
        s.box("Iron", (W - 0.2, 0.07, 0.01), (0, sy * (W / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Iron", (0.07, W - 0.2, 0.01), (sx * (W / 2 - 0.1), 0, TOP - 0.005))
    for k in range(4):
        on_face(s, k * math.pi / 2, lambda: plaid(s, -1.15, -0.9, 0.9, 0.65, 3.05, 6, 7))
    for sx in (-1, 1):
        for sy in (-1, 1):
            log_post(s, sx * 1.25, sy * 1.25, 0.4, 3.35, 0.34)
    pine(s, -0.8, -0.8, TOP + 0.05, 0.9)
    cabin_lantern(s, 0.8, 0.8, TOP)
    return s.build()


def cashier_cabin():
    """The cabin counter: stone footing, log posts, buffalo-plaid panels, a shingled pitched roof on log posts, a stone hearth with a glowing fire, lanterns and a mug."""
    s = Skin("CashierCabin")
    cabin_mats(s)
    y_f, yb = counter_shell(s, "Log", "LogDark", "LogDark", "Iron", plinth_part="StoneDark", upright_part="Log", shelf_part="Log", back_part="LogDark")
    for cx in (-2.48, 0.0, 2.48):
        plaid(s, y_f, cx - 1.05, cx + 1.05, 0.5, 2.62, 8, 7)
    for x in (-1.24, 1.24, -3.72, 3.72):
        log_post(s, x, y_f - 0.06, 0.3, 2.8, 0.28)
    on_face(s, math.pi / 2, lambda: plaid(s, -(CW / 2 - 0.1), -0.85, 0.85, 0.5, 2.62, 5, 6))
    on_face(s, -math.pi / 2, lambda: plaid(s, -(CW / 2 - 0.1), -0.85, 0.85, 0.5, 2.62, 5, 6))
    s.box("Glow", (CW - 0.5, 0.04, 0.06), (0, y_f - 0.12, 2.8))
    s.box("Iron", (CW + 0.22, 0.05, 0.05), (0, -(CD / 2 + 0.1), CH - 0.06))
    for x in (-3.0, -2.35):
        s.box("Red" if x < -2.5 else "Pine", (0.5, 0.4, 0.75), (x, yb, 1.6 + 0.375))
    for x in (-0.45, 0.35):
        for k in range(5):
            s.box("Receipt", (0.6, 0.5, 0.07), (x + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    for x in (-3.15, -2.15, -0.25, 2.05, 3.05):
        s.box("Log", (0.8, 0.7, 0.55), (x, yb, 0.675))
        s.box("Chink", (0.82, 0.12, 0.58), (x, yb, 0.69))
    s.box("LogDark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Brass", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "LogDark", "trim": "Iron", "body": "Red", "deck": "Cream", "keys": "Black", "pole": "Iron",
                     "frame": "LogDark", "screen": "Glow", "drawer": "Log", "tray": "Red", "inset": "Cream",
                     "bellbase": "LogDark", "bell": "Brass", "bill": "Bill", "collar": "Iron"})
    # the hearth: a stone block with a glowing fire slot, and a mug
    s.box("Stone", (0.9, 0.7, 0.7), (-0.7, 0.8, CH + 0.35))
    s.box("Black", (0.5, 0.06, 0.34), (-0.7, 0.8 - 0.36, CH + 0.3))
    s.box("Glow", (0.4, 0.07, 0.24), (-0.7, 0.8 - 0.37, CH + 0.26))
    cyl(s, "Cream", 0.16, 0.26, (0.7, 0.9, CH + 0.13), verts=10)
    top = CH
    for sx in (-1, 1):
        for sy in (-1, 1):
            hz = 1.05 if sy < 0 else 1.45
            log_post(s, sx * (CW / 2 - 0.2), sy * (CD / 2 - 0.2), top, top + hz, 0.26)
    slope = math.atan2(0.4, CD - 0.3)
    s.box("Shingle", (CW - 0.1, CD - 0.1, 0.14), (0, 0.0, top + 1.3), rot_x=slope)
    for k in range(6):  # shingle rows
        s.box("LogDark", (CW - 0.1, 0.05, 0.05), (0, -(CD / 2 - 0.35) + k * (CD - 0.8) / 5, top + 1.38 + 0.07 * (k / 5.0) * 2), rot_x=slope)
    s.box("Log", (CW - 0.1, 0.14, 0.14), (0, -(CD / 2 - 0.12), top + 1.12))
    for x in (-2.7, 0.9, 3.0):
        s.box("Iron", (0.025, 0.025, 0.28), (x, -0.2, top + 1.12))
        cabin_lantern(s, x, -0.2, top + 0.5)
    pine(s, 1.3, 0.9, top, 0.9)
    return s.build()


# ---------- PASKO ----------

def pasko_mats(s: Skin):
    s.mat("Cream", "F1E8D6", roughness=0.85)
    s.mat("Red", "9B2B2B", roughness=0.8)
    s.mat("Gold", "D9A441", metallic=0.9, roughness=0.3)
    s.mat("Green", "2F6B47", roughness=0.85)
    s.mat("Capiz", "FFF4DD", roughness=0.25)
    s.mat("Glow", "FFC25A", emission=3.5)
    s.mat("Dark", "4B3427", roughness=0.9)
    s.mat("Pot", "B0452F", roughness=0.9)
    s.mat("Glass", "F2E6D0", roughness=0.05)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Receipt", "F4F0E8", roughness=0.6)


def lattice(s: Skin, plane: float, u0: float, u1: float, z0: float, z1: float, nu: int = 4, nz: int = 4):
    """A capiz window: dark frame, a glowing back, rows of pearly capiz tiles in a brick pattern, gold border."""
    w, h = u1 - u0, z1 - z0
    um, zm = (u0 + u1) / 2, (z0 + z1) / 2
    s.box("Dark", (w, 0.06, h), (um, plane, zm))
    s.box("Glow", (w * 0.88, 0.05, h * 0.88), (um, plane - 0.03, zm))
    cw, ch = w * 0.88 / nu, h * 0.88 / nz
    for j in range(nz):
        count = nu - 1 if j % 2 else nu  # odd rows sit between the tiles of the rows above and below, still inside the frame
        for i in range(count):
            x = um - w * 0.44 + cw * (i + (1.0 if j % 2 else 0.5))
            s.box("Capiz", (cw * 0.88, 0.05, ch * 0.82), (x, plane - 0.06, zm - h * 0.44 + ch * (j + 0.5)))
    for sx in (-1, 1):
        s.box("Gold", (0.07, 0.08, h), (um + sx * (w / 2 - 0.035), plane - 0.05, zm))
    for sz in (-1, 1):
        s.box("Gold", (w, 0.08, 0.07), (um, plane - 0.05, zm + sz * (h / 2 - 0.035)))


def parol(s: Skin, x: float, y: float, zc: float, r: float = 0.45):
    """A parol: a star lantern from two squares turned 45 degrees (red + gold), a glowing centre, and two tails."""
    s.box("Red", (r * 2.0, 0.12, r * 2.0), (x, y, zc))
    s.box("Gold", (r * 1.55, 0.14, r * 1.55), (x, y - 0.01, zc), rot_y=math.pi / 4)
    s.box("Glow", (r * 0.9, 0.2, r * 0.9), (x, y - 0.04, zc), rot_y=math.pi / 4)
    s.box("Red", (r * 0.12, 0.08, r * 1.0), (x - r * 0.3, y, zc - r * 1.5))
    s.box("Gold", (r * 0.12, 0.08, r * 1.2), (x + r * 0.3, y, zc - r * 1.6))


def poinsettia(s: Skin, x: float, y: float, z0: float):
    s.box("Pot", (0.5, 0.5, 0.4), (x, y, z0 + 0.2))
    s.box("Green", (0.46, 0.46, 0.06), (x, y, z0 + 0.42))
    for k in range(8):
        a = k * math.pi / 4
        s.box("Red", (0.34, 0.2, 0.05), (x + math.cos(a) * 0.3, y + math.sin(a) * 0.3, z0 + 0.5), rot_z=a)
    for k in range(4):
        a = k * math.pi / 2 + 0.4
        s.box("Green", (0.28, 0.14, 0.04), (x + math.cos(a) * 0.2, y + math.sin(a) * 0.2, z0 + 0.46), rot_z=a)
    s.box("Gold", (0.16, 0.16, 0.08), (x, y, z0 + 0.55))


def shelf_pasko():
    s = Skin("ShelfPasko")
    pasko_mats(s)
    L, D = 11.2, 4.2
    fy = -(D - 0.4) / 2
    s.box("Dark", (L - 0.2, D - 0.2, 0.4), (0, 0, 0.2))
    s.box("Gold", (L - 0.1, D - 0.1, 0.05), (0, 0, 0.42))
    s.box("Cream", (L - 0.4, D - 0.4, 3.2), (0, 0, 2.0))
    s.box("Red", (L, D, 0.5), (0, 0, 3.95))
    s.box("Gold", (L + 0.02, D + 0.02, 0.05), (0, 0, 3.7))
    for y in (-1.05, 1.05):
        s.box("Dark", (L - 0.3, 0.05, 0.01), (0, y, TOP - 0.005))
    for sy in (-1, 1):
        s.box("Gold", (L - 0.2, 0.07, 0.01), (0, sy * (D / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Gold", (0.07, D - 0.2, 0.01), (sx * (L / 2 - 0.1), 0, TOP - 0.005))

    def front(nu=4, nz=4):
        for cx in (-3.75, 0.0, 3.75):
            lattice(s, fy, cx - 1.4, cx + 1.4, 0.6, 3.1, nu, nz)
        for x in (-1.9, 1.9):
            s.box("Red", (0.3, 0.2, 3.2), (x, fy - 0.08, 2.0))
            for k in range(4):
                s.box("Gold", (0.34, 0.24, 0.07), (x, fy - 0.08, 0.9 + k * 0.7))
        s.box("Gold", (L - 0.6, 0.1, 0.08), (0, fy - 0.12, 0.5))
        for k in range(13):  # red and gold tassels under the top
            x = -(L - 1.0) / 2 + (L - 1.0) * (k + 0.5) / 13
            s.box("Red" if k % 2 == 0 else "Gold", (0.14, 0.07, 0.3 + 0.14 * (k % 3) / 2), (x, fy - 0.08, 3.66 - 0.2))

    front()
    on_face(s, math.pi, lambda: front(3, 3))
    on_face(s, math.pi / 2, lambda: lattice(s, -(L / 2 - 0.2), -1.2, 1.2, 0.6, 3.1, 3, 4))
    on_face(s, -math.pi / 2, lambda: lattice(s, -(L / 2 - 0.2), -1.2, 1.2, 0.6, 3.1, 3, 4))
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = sx * (L / 2 - 0.3), sy * (D / 2 - 0.3)
            s.box("Red", (0.55, 0.55, 3.3), (px, py, 2.05))
            for k in range(4):
                s.box("Gold", (0.62, 0.62, 0.07), (px, py, 0.9 + k * 0.7))
    parol(s, -(L / 2 - 0.55), -(D / 2 - 0.55), TOP + 0.55, 0.42)
    parol(s, (L / 2 - 0.55), -(D / 2 - 0.55), TOP + 0.55, 0.42)
    for x in (-(L / 2 - 0.55), (L / 2 - 0.55)):
        s.box("Gold", (0.07, 0.07, 0.45), (x, -(D / 2 - 0.55), TOP + 0.22))
    poinsettia(s, 0.0, 0.2, TOP)
    return s.build()


def pedestal_pasko():
    s = Skin("PedestalPasko")
    pasko_mats(s)
    W = 2.8
    s.box("Dark", (W, W, 0.35), (0, 0, 0.175))
    s.box("Gold", (W - 0.1, W - 0.1, 0.05), (0, 0, 0.37))
    s.box("Cream", (2.3, 2.3, 2.9), (0, 0, 1.85))
    s.box("Red", (2.6, 2.6, 0.25), (0, 0, 3.475))
    s.box("Gold", (2.64, 2.64, 0.05), (0, 0, 3.35))
    s.box("Red", (W, W, 0.6), (0, 0, 3.9))
    for sy in (-1, 1):
        s.box("Gold", (W - 0.2, 0.07, 0.01), (0, sy * (W / 2 - 0.1), TOP - 0.005))
    for sx in (-1, 1):
        s.box("Gold", (0.07, W - 0.2, 0.01), (sx * (W / 2 - 0.1), 0, TOP - 0.005))
    for k in range(4):
        on_face(s, k * math.pi / 2, lambda: lattice(s, -1.15, -0.9, 0.9, 0.65, 3.05, 3, 4))
    for sx in (-1, 1):
        for sy in (-1, 1):
            s.box("Red", (0.3, 0.3, 3.0), (sx * 1.25, sy * 1.25, 1.9))
            for k in range(3):
                s.box("Gold", (0.34, 0.34, 0.07), (sx * 1.25, sy * 1.25, 0.9 + k * 0.8))
    parol(s, -0.8, -0.8, TOP + 0.5, 0.36)
    poinsettia(s, 0.7, 0.7, TOP)
    return s.build()


def cashier_pasko():
    """The Pasko counter: capiz-lattice windows, red posts with gold bands, a red canopy with a gold edge and a pine garland, three hanging parols, a poinsettia and a gold bell."""
    s = Skin("CashierPasko")
    pasko_mats(s)
    y_f, yb = counter_shell(s, "Red", "Cream", "Dark", "Gold", plinth_part="Dark", upright_part="Red", shelf_part="Cream", back_part="Dark")
    for cx in (-2.48, 0.0, 2.48):
        lattice(s, y_f, cx - 1.0, cx + 1.0, 0.5, 2.6, 4, 4)
    for x in (-1.24, 1.24, -3.72, 3.72):
        s.box("Red", (0.14, 0.14, 2.3), (x, y_f - 0.06, 1.6))
        for k in range(3):
            s.box("Gold", (0.18, 0.18, 0.06), (x, y_f - 0.06, 0.8 + k * 0.7))
    on_face(s, math.pi / 2, lambda: lattice(s, -(CW / 2 - 0.1), -0.8, 0.8, 0.5, 2.6, 3, 4))
    on_face(s, -math.pi / 2, lambda: lattice(s, -(CW / 2 - 0.1), -0.8, 0.8, 0.5, 2.6, 3, 4))
    s.box("Glow", (CW - 0.5, 0.04, 0.06), (0, y_f - 0.12, 2.8))
    s.box("Gold", (CW + 0.22, 0.05, 0.05), (0, -(CD / 2 + 0.1), CH - 0.06))
    for x in (-3.0, -2.35):
        s.box("Green" if x < -2.5 else "Gold", (0.5, 0.4, 0.75), (x, yb, 1.6 + 0.375))
    for x in (-0.45, 0.35):
        for k in range(5):
            s.box("Receipt", (0.6, 0.5, 0.07), (x + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    for x in (-3.15, -2.15, -0.25, 2.05, 3.05):
        s.box("Cream", (0.8, 0.7, 0.55), (x, yb, 0.675))
        s.box("Gold", (0.82, 0.12, 0.58), (x, yb, 0.69))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Gold", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Dark", "trim": "Gold", "body": "Red", "deck": "Cream", "keys": "Gold", "pole": "Gold",
                     "frame": "Dark", "screen": "Glow", "drawer": "Cream", "tray": "Red", "inset": "Cream",
                     "bellbase": "Dark", "bell": "Gold", "bill": "Bill", "collar": "Gold"})
    poinsettia(s, -0.6, 0.85, CH)
    top = CH
    for sx in (-1, 1):
        for sy in (-1, 1):
            hz = 1.05 if sy < 0 else 1.45
            s.box("Red", (0.2, 0.2, hz), (sx * (CW / 2 - 0.2), sy * (CD / 2 - 0.2), top + hz / 2))
            s.box("Gold", (0.26, 0.26, 0.07), (sx * (CW / 2 - 0.2), sy * (CD / 2 - 0.2), top + 0.4))
    slope = math.atan2(0.4, CD - 0.3)
    s.box("Red", (CW - 0.1, CD - 0.1, 0.14), (0, 0.0, top + 1.3), rot_x=slope)
    s.box("Gold", (CW - 0.1, 0.12, 0.12), (0, -(CD / 2 - 0.12), top + 1.12))
    for k in range(14):  # pine garland with red berries along the canopy edge
        x = -(CW - 0.4) / 2 + (CW - 0.4) * (k + 0.5) / 14
        s.box("Green", (0.34, 0.1, 0.22 + 0.08 * (k % 2)), (x, -(CD / 2 - 0.1), top + 1.0))
        if k % 3 == 0:
            s.add("Red", c.sphere("%s_Berry" % s.id, 0.07, (x, -(CD / 2 - 0.2), top + 0.9), segments=6, rings=4))
    for x, z in ((-2.9, top + 0.62), (0.0, top + 0.5), (2.9, top + 0.62)):
        s.box("Gold", (0.03, 0.03, 0.5), (x, -(CD / 2 - 0.12), top + 1.12 - 0.05))
        parol(s, x, -(CD / 2 - 0.2), z, 0.34)
    s.box("Gold", (0.12, 0.12, 0.5), (0, 0.1, top + 1.5))
    parol(s, 0.0, 0.1, top + 2.15, 0.5)
    return s.build()


# ===== GILDED (Legendary, 2026-12-04) =====
# A grand museum-gallery look: walnut cabinetry, gold-leaf mouldings and fluted pilasters, burgundy velvet panels,
# white marble tops with flush gold-framed item spots and a warm glow under the lip. Parts: Wood / WoodDark / Gold /
# Marble / Velvet (textured) + Glow (Neon) + the cashier's register props.

G_WOOD, G_DARK, G_GOLD, G_MARBLE, G_VELVET, G_GLOW = "7A4A2A", "4A2C18", "E8B84A", "F6F0E4", "7A1F3D", "FFD9A0"


def gilded_mats(s: Skin):
    s.mat("Wood", G_WOOD, roughness=0.45)
    s.mat("WoodDark", G_DARK, roughness=0.5)
    s.mat("Gold", G_GOLD, metallic=0.95, roughness=0.28)
    s.mat("Marble", G_MARBLE, roughness=0.2)
    s.mat("Velvet", G_VELVET, roughness=0.95)
    s.mat("Glow", G_GLOW, emission=3.0)


def fluted_pilaster(s: Skin, face: str, plane: float, u: float, z0: float, z1: float, w: float = 0.42):
    """A gold pilaster with three dark flutes, a capital and a base block, standing proud of a face."""
    h = z1 - z0
    zc = (z0 + z1) / 2
    if face in ("front", "back"):
        sy = -1 if face == "front" else 1
        s.box("Gold", (w, 0.1, h), (u, sy * (plane + 0.05), zc))
        for k in (-1, 0, 1):
            s.box("WoodDark", (0.05, 0.03, h - 0.5), (u + k * w * 0.26, sy * (plane + 0.11), zc))
        s.box("Gold", (w + 0.16, 0.16, 0.14), (u, sy * (plane + 0.08), z1 - 0.07))
        s.box("Gold", (w + 0.12, 0.14, 0.16), (u, sy * (plane + 0.07), z0 + 0.08))
    else:
        sx = -1 if face == "left" else 1
        s.box("Gold", (0.1, w, h), (sx * (plane + 0.05), u, zc))
        for k in (-1, 0, 1):
            s.box("WoodDark", (0.03, 0.05, h - 0.5), (sx * (plane + 0.11), u + k * w * 0.26, zc))
        s.box("Gold", (0.16, w + 0.16, 0.14), (sx * (plane + 0.08), u, z1 - 0.07))
        s.box("Gold", (0.14, w + 0.12, 0.16), (sx * (plane + 0.07), u, z0 + 0.08))


def velvet_panel(s: Skin, face: str, plane: float, u: float, zc: float, w: float, h: float, medallion: bool = True):
    """Burgundy velvet inset in a stepped gold frame, with a gold diamond medallion in the middle."""
    if face in ("front", "back"):
        sy = -1 if face == "front" else 1
        s.box("Gold", (w, 0.05, h), (u, sy * (plane + 0.025), zc))
        s.box("Wood", (w - 0.12, 0.07, h - 0.12), (u, sy * (plane + 0.035), zc))
        s.box("Velvet", (w - 0.3, 0.09, h - 0.3), (u, sy * (plane + 0.045), zc))
        if medallion:
            s.box("Gold", (0.42, 0.05, 0.42), (u, sy * (plane + 0.1), zc), rot_y=math.radians(45))
            s.box("Velvet", (0.24, 0.05, 0.24), (u, sy * (plane + 0.13), zc), rot_y=math.radians(45))
            s.box("Gold", (0.08, 0.05, 0.08), (u, sy * (plane + 0.16), zc), rot_y=math.radians(45))
    else:
        sx = -1 if face == "left" else 1
        s.box("Gold", (0.05, w, h), (sx * (plane + 0.025), u, zc))
        s.box("Wood", (0.07, w - 0.12, h - 0.12), (sx * (plane + 0.035), u, zc))
        s.box("Velvet", (0.09, w - 0.3, h - 0.3), (sx * (plane + 0.045), u, zc))
        if medallion:
            s.box("Gold", (0.05, 0.42, 0.42), (sx * (plane + 0.1), u, zc), rot_x=math.radians(45))
            s.box("Velvet", (0.05, 0.24, 0.24), (sx * (plane + 0.13), u, zc), rot_x=math.radians(45))
            s.box("Gold", (0.05, 0.08, 0.08), (sx * (plane + 0.16), u, zc), rot_x=math.radians(45))


def gold_spot(s: Skin, x: float, y: float, size: float):
    """A flush item spot on the marble top: gold frame round a velvet square (top stays at exactly 4.2)."""
    t = 0.09
    s.box("Gold", (size, t, 0.012), (x, y - size / 2 + t / 2, TOP - 0.006))
    s.box("Gold", (size, t, 0.012), (x, y + size / 2 - t / 2, TOP - 0.006))
    s.box("Gold", (t, size - 2 * t, 0.012), (x - size / 2 + t / 2, y, TOP - 0.006))
    s.box("Gold", (t, size - 2 * t, 0.012), (x + size / 2 - t / 2, y, TOP - 0.006))
    s.box("Velvet", (size - 2 * t, size - 2 * t, 0.01), (x, y, TOP - 0.005))


def shelf_gilded():
    s = Skin("ShelfGilded")
    gilded_mats(s)
    L, D = 11.2, 4.2
    # plinth with a gold toe strip, walnut carcass, gold band, glowing lip, marble top slab with a gold edge
    s.box("WoodDark", (L, D, 0.42), (0, 0, 0.21))
    s.box("Gold", (L - 0.1, D - 0.1, 0.07), (0, 0, 0.455))
    s.box("Wood", (L - 0.4, D - 0.4, 3.1), (0, 0, 0.49 + 3.1 / 2))
    s.box("Gold", (L - 0.25, D - 0.25, 0.08), (0, 0, 3.6))
    s.box("Glow", (L - 0.3, D - 0.3, 0.06), (0, 0, 3.67))
    s.box("Marble", (L, D, 0.5), (0, 0, 3.7 + 0.49 / 2))  # 3.7 .. 4.19: the flush spots make the top exactly 4.2
    for sy in (-1, 1):
        s.box("Gold", (L + 0.02, 0.03, 0.08), (0, sy * (D / 2 + 0.005), 3.95))
    for sx in (-1, 1):
        s.box("Gold", (0.03, D + 0.02, 0.08), (sx * (L / 2 + 0.005), 0, 3.95))
    for x in (-3.5, 0.0, 3.5):
        gold_spot(s, x, 0, 2.5)
    plane = (D - 0.4) / 2
    for face in ("front", "back"):
        for x in (-3.55, 0.0, 3.55):
            velvet_panel(s, face, plane, x, 2.05, 2.8, 2.3)
        for x in (-5.25, -1.775, 1.775, 5.25):
            fluted_pilaster(s, face, plane, x, 0.5, 3.55)
    for face in ("left", "right"):
        velvet_panel(s, face, (L - 0.4) / 2, 0, 2.05, 2.6, 2.3)
    # gold corner brackets under the top lip (little stepped corbels)
    for sx in (-1, 1):
        for sy in (-1, 1):
            for k, (w, h) in enumerate(((0.5, 0.12), (0.36, 0.12), (0.22, 0.12))):
                s.box("Gold", (w, w, h), (sx * (L / 2 - 0.3), sy * (D / 2 - 0.3), 3.5 - k * 0.12))
    return s.build()


def pedestal_gilded():
    s = Skin("PedestalGilded")
    gilded_mats(s)
    W = 2.8
    # stepped walnut + gold base, white marble fluted column with gold rings, stepped capital, marble top
    s.box("WoodDark", (W, W, 0.3), (0, 0, 0.15))
    s.box("Gold", (2.6, 2.6, 0.08), (0, 0, 0.34))
    s.box("Marble", (2.4, 2.4, 0.26), (0, 0, 0.38 + 0.13))
    cyl(s, "Gold", 0.98, 0.12, (0, 0, 0.7), verts=24)
    cyl(s, "Marble", 0.86, 2.5, (0, 0, 0.76 + 1.25), verts=24)
    for k in range(12):  # gold flutes round the column
        a = k * math.pi * 2 / 12
        s.box("Gold", (0.06, 0.06, 2.2), (0.87 * math.cos(a), 0.87 * math.sin(a), 2.01), rot_z=a)
    cyl(s, "Gold", 0.98, 0.12, (0, 0, 3.3), verts=24)
    s.box("Gold", (2.3, 2.3, 0.1), (0, 0, 3.41))
    s.box("Glow", (2.42, 2.42, 0.07), (0, 0, 3.495))
    s.box("Marble", (W, W, 0.66), (0, 0, 3.53 + 0.66 / 2))  # 3.53 .. 4.19
    for sy in (-1, 1):
        s.box("Gold", (W + 0.02, 0.03, 0.08), (0, sy * (W / 2 + 0.005), 3.95))
        s.box("Gold", (0.03, W + 0.02, 0.08), (sy * (W / 2 + 0.005), 0, 3.95))
    gold_spot(s, 0, 0, 2.3)
    # a velvet ribbon with a gold medallion hanging on each face of the base (museum rope look)
    for k in range(4):
        ang = k * math.pi / 2
        ca, sa = math.cos(ang), math.sin(ang)

        def at(u, v, z):
            return (u * ca + v * sa, u * sa - v * ca, z)

        s.box("Velvet", (1.4, 0.04, 0.14), at(0, 1.21, 0.52), rot_z=ang)
        s.box("Gold", (0.24, 0.05, 0.24), at(0, 1.24, 0.52), rot_z=ang)
    return s.build()


def cashier_gilded():
    s = Skin("CashierGilded")
    gilded_mats(s)
    s.mat("Paper", "D8C49A", roughness=0.85)
    s.mat("Dark", "2A1E18", roughness=0.5)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    y_f, yb = counter_shell(s, "Marble", "Wood", "Wood", "Gold", plinth_part="WoodDark", upright_part="WoodDark",
                            shelf_part="WoodDark", back_part="Velvet")
    # customer face: three velvet panels with medallions between gold fluted pilasters, glow strip under the lip
    plane = -y_f
    for x in (-2.55, 0.0, 2.55):
        velvet_panel(s, "front", plane, x, 1.55, 2.2, 2.0)
    for x in (-3.8, -1.275, 1.275, 3.8):
        fluted_pilaster(s, "front", plane, x, 0.35, 2.75, w=0.34)
    s.box("Glow", (CW - 0.3, 0.05, 0.07), (0, y_f - 0.05, 2.73))
    for sx in (-1, 1):
        velvet_panel(s, "left" if sx < 0 else "right", CW / 2 - 0.1, 0, 1.55, 1.7, 2.0, medallion=True)
    for sy in (-1, 1):  # gold edge round the marble top
        s.box("Gold", (CW + 0.24, 0.03, 0.07), (0, sy * (CD / 2 + 0.115), CH - 0.12))
    for sx in (-1, 1):
        s.box("Gold", (0.03, CD + 0.24, 0.07), (sx * (CW / 2 + 0.115), 0, CH - 0.12))
    # owner bays: gold-ribboned boxes, a paper stack, the cash tray
    for x in (-3.15, -2.15, -0.25, 2.05, 3.05):
        s.box("Velvet", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
        s.box("Gold", (0.82, 0.08, 0.57), (x, yb, 0.4 + 0.275))
    for k in range(5):
        s.box("Paper", (0.6, 0.5, 0.07), (-0.1 + (k % 2) * 0.04, yb, 1.64 + k * 0.08))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Gold", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    # antique gold register on a walnut base, marble keys, velvet tray, gold bell
    register_set(s, {"base": "WoodDark", "trim": "Gold", "body": "Gold", "deck": "Wood", "keys": "Marble",
                     "pole": "Gold", "frame": "Gold", "screen": "Glow", "drawer": "Wood", "tray": "Gold",
                     "inset": "Velvet", "bellbase": "WoodDark", "bell": "Gold", "bill": "Bill", "collar": "Gold"})
    return s.build()


# ===== RARE / EPIC shared shapes (2026-12-04) =====
# Painted templates (Studio attribute Paint = true): SkinModelController.paint recolours Body / Frame / Top / Trim (and Glow
# with look.light) from each skin's look, so ONE shape serves every skin of that rarity: Rare = Brass Trim, Marble, Narra,
# Insider's Plinth; Epic = Teal Cabinet, Velvet Top, Capiz Pearl. Other parts (Brass, Glass, Dark, register props) keep
# their colours. Default colours here are only the Blender preview.

def tier_mats(s: Skin):
    s.mat("Body", "785032", roughness=0.6)
    s.mat("Frame", "4E3420", roughness=0.65)
    s.mat("Top", "4E3420", roughness=0.5)
    s.mat("Trim", "D6A846", metallic=0.8, roughness=0.35)


def pull(s: Skin, x: float, y: float, z: float, w: float = 0.5):
    """A drawer pull: two posts and a bar, standing off a front face at y (front = -Y)."""
    for dx in (-w / 2, w / 2):
        s.box("Trim", (0.06, 0.08, 0.06), (x + dx, y - 0.04, z))
    s.box("Trim", (w + 0.06, 0.05, 0.06), (x, y - 0.1, z))


def shelf_rare():
    s = Skin("ShelfRare")
    tier_mats(s)
    L, D = 11.2, 4.2
    s.box("Frame", (L, D, 0.4), (0, 0, 0.2))
    s.box("Body", (L - 0.3, D - 0.3, 3.3), (0, 0, 0.4 + 3.3 / 2))
    s.box("Trim", (L - 0.2, D - 0.2, 0.08), (0, 0, 3.66))  # thin rail under the top
    s.box("Top", (L, D, 0.5), (0, 0, 3.7 + 0.5 / 2))
    plane = (D - 0.3) / 2
    for sy in (-1, 1):
        for x in (-3.6, 0.0, 3.6):  # three framed drawer fronts with a pull each
            s.box("Frame", (3.2, 0.05, 2.7), (x, sy * (plane + 0.025), 2.0))
            s.box("Body", (2.9, 0.08, 2.4), (x, sy * (plane + 0.04), 2.0))
            if sy < 0:
                pull(s, x, -(plane + 0.08), 2.75)
            else:
                py = plane + 0.08
                for dx in (-0.25, 0.25):
                    s.box("Trim", (0.06, 0.08, 0.06), (x + dx, py + 0.04, 2.75))
                s.box("Trim", (0.56, 0.05, 0.06), (x, py + 0.1, 2.75))
    for sx in (-1, 1):  # end panels
        s.box("Frame", (0.05, 3.2, 2.7), (sx * ((L - 0.3) / 2 + 0.025), 0, 2.0))
        s.box("Body", (0.08, 2.9, 2.4), (sx * ((L - 0.3) / 2 + 0.04), 0, 2.0))
        for sy in (-1, 1):  # brass corner caps, top and bottom
            for z in (0.5, 3.5):
                s.box("Trim", (0.3, 0.3, 0.26), (sx * (L / 2 - 0.12), sy * (D / 2 - 0.12), z))
    return s.build()


def pedestal_rare():
    s = Skin("PedestalRare")
    tier_mats(s)
    W = 2.8
    s.box("Frame", (W, W, 0.3), (0, 0, 0.15))
    s.box("Frame", (2.5, 2.5, 0.25), (0, 0, 0.3 + 0.125))
    s.box("Trim", (2.24, 2.24, 0.08), (0, 0, 0.59))
    s.box("Body", (2.1, 2.1, 2.75), (0, 0, 0.63 + 2.75 / 2))
    s.box("Trim", (2.24, 2.24, 0.08), (0, 0, 3.42))
    s.box("Top", (2.5, 2.5, 0.2), (0, 0, 3.46 + 0.1))
    s.box("Top", (W, W, 0.54), (0, 0, 3.66 + 0.54 / 2))
    for k in range(4):  # a recessed panel on every face
        ang = k * math.pi / 2
        ca, sa = math.cos(ang), math.sin(ang)
        s.box("Frame", (1.5, 0.04, 2.1), (1.07 * sa, -1.07 * ca, 2.0), rot_z=ang)
    return s.build()


def cashier_rare():
    s = Skin("CashierRare")
    tier_mats(s)
    s.mat("Dark", "23252A", roughness=0.5)
    s.mat("Grey", "9AA0A6", metallic=0.5, roughness=0.4)
    s.mat("Screen", "2B3D2B", roughness=0.2)
    s.mat("Paper", "C8A878", roughness=0.9)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Bell", "C9A227", metallic=0.9, roughness=0.3)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    y_f, yb = counter_shell(s, "Top", "Frame", "Frame", "Trim")
    for x in (-2.55, 0.0, 2.55):  # three framed drawer fronts with pulls
        s.box("Frame", (2.3, 0.05, 2.2), (x, y_f - 0.025, 1.5))
        s.box("Body", (2.05, 0.08, 1.95), (x, y_f - 0.04, 1.5))
        pull(s, x, y_f - 0.08, 2.2)
    for sx in (-1, 1):
        xf = sx * (CW / 2 - 0.1)
        s.box("Body", (0.08, 1.7, 1.9), (xf + sx * 0.04, 0, 1.5))
        for z in (0.45, 2.65):
            s.box("Trim", (0.24, 0.24, 0.24), (sx * (CW / 2 - 0.06), -CD / 2 + 0.06, z))
    for x in (-3.15, -2.15, 2.05, 3.05):
        s.box("Paper", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Grey", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Dark", "trim": "Grey", "body": "Dark", "deck": "Grey", "keys": "Receipt", "pole": "Grey",
                     "frame": "Dark", "screen": "Screen", "drawer": "Dark", "tray": "Trim", "inset": "Dark",
                     "bellbase": "Dark", "bell": "Bell", "bill": "Bill", "collar": "Grey"})
    return s.build()


def epic_mats(s: Skin):
    s.mat("Body", "1F7A7A", roughness=0.4)
    s.mat("Frame", "155454", roughness=0.5)
    s.mat("Top", "155454", roughness=0.4)
    s.mat("Trim", "F0E8D6", roughness=0.5)
    s.mat("Brass", "D6A846", metallic=0.9, roughness=0.3)
    s.mat("Glow", "FFE6B0", emission=3.0)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Dark", "1E1A18", roughness=0.7)


def glass_window(s: Skin, x: float, y_face: float, zc: float, w: float, h: float):
    """A glass-front display niche on a front face (-Y): Trim frame, dark back, glowing top strip, glass, brass sill."""
    s.box("Trim", (w + 0.24, 0.06, h + 0.24), (x, y_face - 0.03, zc))
    s.box("Dark", (w, 0.04, h), (x, y_face - 0.07, zc))
    s.box("Glow", (w - 0.1, 0.05, 0.06), (x, y_face - 0.1, zc + h / 2 - 0.08))
    s.box("Glass", (w, 0.03, h), (x, y_face - 0.13, zc))
    s.box("Brass", (w + 0.3, 0.12, 0.07), (x, y_face - 0.1, zc - h / 2 - 0.1))


def shelf_epic():
    s = Skin("ShelfEpic")
    epic_mats(s)
    L, D = 11.2, 4.2
    s.box("Frame", (L, D, 0.42), (0, 0, 0.21))
    s.box("Brass", (L - 0.1, D - 0.1, 0.06), (0, 0, 0.45))
    s.box("Body", (L - 0.3, D - 0.3, 3.18), (0, 0, 0.48 + 3.18 / 2))
    s.box("Glow", (L - 0.25, D - 0.25, 0.06), (0, 0, 3.69))
    s.box("Top", (L, D, 0.48), (0, 0, 3.72 + 0.48 / 2))
    plane = (D - 0.3) / 2
    for sy in (-1, 1):
        if sy < 0:
            glass_window(s, 0.0, -plane, 2.05, 3.0, 2.2)
            xs = (-3.75, 3.75)
        else:
            xs = (-3.75, 0.0, 3.75)
        for x in xs:  # cream framed raised panels
            s.box("Trim", (2.9, 0.05, 2.5), (x, sy * (plane + 0.025), 2.05))
            s.box("Body", (2.6, 0.08, 2.2), (x, sy * (plane + 0.04), 2.05))
            s.box("Trim", (1.6, 0.1, 0.06), (x, sy * (plane + 0.06), 2.05))
    for sx in (-1, 1):
        s.box("Trim", (0.05, 3.2, 2.5), (sx * ((L - 0.3) / 2 + 0.025), 0, 2.05))
        s.box("Body", (0.08, 2.9, 2.2), (sx * ((L - 0.3) / 2 + 0.04), 0, 2.05))
        for sy in (-1, 1):  # cream corner pilasters with brass caps
            cx, cy = sx * (L / 2 - 0.15), sy * (D / 2 - 0.15)
            s.box("Trim", (0.34, 0.34, 3.1), (cx, cy, 2.05))
            s.box("Brass", (0.42, 0.42, 0.1), (cx, cy, 3.6))
            s.box("Brass", (0.42, 0.42, 0.1), (cx, cy, 0.53))
    return s.build()


def pedestal_epic():
    s = Skin("PedestalEpic")
    epic_mats(s)
    W = 2.8
    s.box("Frame", (W, W, 0.32), (0, 0, 0.16))
    s.box("Brass", (2.56, 2.56, 0.08), (0, 0, 0.36))
    s.box("Body", (2.2, 2.2, 2.9), (0, 0, 0.4 + 2.9 / 2))
    for cx in (-1.1, 1.1):
        for cy in (-1.1, 1.1):
            s.box("Trim", (0.16, 0.16, 2.9), (cx, cy, 0.4 + 2.9 / 2))
    s.box("Brass", (2.36, 2.36, 0.1), (0, 0, 3.35))
    s.box("Glow", (2.46, 2.46, 0.06), (0, 0, 3.43))
    s.box("Frame", (W, W, 0.5), (0, 0, 3.46 + 0.25))  # 3.46 .. 3.96
    # the cushion (Trim = the velvet colour) sits in a brass rim; its top is exactly 4.2
    s.box("Brass", (2.5, 2.5, 0.08), (0, 0, 4.0))
    s.box("Trim", (2.3, 2.3, 0.2), (0, 0, 4.1))
    for k in range(4):  # rope trim round the cushion + a brass diamond on each face of the column
        ang = k * math.pi / 2
        ca, sa = math.cos(ang), math.sin(ang)
        s.box("Trim", (2.5, 0.06, 0.08), (1.25 * sa, -1.25 * ca, 3.92), rot_z=ang)
        s.box("Brass", (0.36, 0.04, 0.36), (1.12 * sa, -1.12 * ca, 2.0), rot_z=ang)
    return s.build()


def cashier_epic():
    s = Skin("CashierEpic")
    epic_mats(s)
    s.mat("Paper", "C8A878", roughness=0.9)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    s.mat("Grey", "9AA0A6", metallic=0.5, roughness=0.4)
    s.mat("Screen", "2B3D2B", roughness=0.2)
    y_f, yb = counter_shell(s, "Top", "Frame", "Frame", "Trim")
    glass_window(s, 0.0, y_f, 1.5, 2.4, 1.8)
    for x in (-2.75, 2.75):
        s.box("Trim", (2.2, 0.05, 2.1), (x, y_f - 0.025, 1.5))
        s.box("Body", (1.95, 0.08, 1.85), (x, y_f - 0.04, 1.5))
        s.box("Trim", (1.2, 0.1, 0.06), (x, y_f - 0.06, 1.5))
    s.box("Glow", (CW - 0.3, 0.05, 0.07), (0, y_f - 0.05, 2.73))
    for sx in (-1, 1):
        xf = sx * (CW / 2 - 0.1)
        s.box("Body", (0.08, 1.7, 1.9), (xf + sx * 0.04, 0, 1.5))
        s.box("Trim", (0.3, 0.3, 2.5), (sx * (CW / 2 - 0.1), -CD / 2 + 0.1, 1.55))
    for x in (-3.15, -2.15, 2.05, 3.05):
        s.box("Paper", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Brass", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Frame", "trim": "Brass", "body": "Trim", "deck": "Frame", "keys": "Brass", "pole": "Brass",
                     "frame": "Brass", "screen": "Glow", "drawer": "Frame", "tray": "Brass", "inset": "Dark",
                     "bellbase": "Frame", "bell": "Brass", "bill": "Bill", "collar": "Brass"})
    return s.build()


# ===== RARE / EPIC shared shapes (2026-12-04) =====
# Painted templates (Studio attribute Paint = true): SkinModelController.paint recolours Body / Frame / Top / Trim (and Glow
# with look.light) from each skin's look, so ONE shape serves every skin of that rarity: Rare = Brass Trim, Marble, Narra,
# Insider's Plinth; Epic = Teal Cabinet, Velvet Top, Capiz Pearl. Other parts (Brass, Glass, Dark, register props) keep
# their colours. Default colours here are only the Blender preview.

def tier_mats(s: Skin):
    s.mat("Body", "785032", roughness=0.6)
    s.mat("Frame", "4E3420", roughness=0.65)
    s.mat("Top", "4E3420", roughness=0.5)
    s.mat("Trim", "D6A846", metallic=0.8, roughness=0.35)


def pull(s: Skin, x: float, y: float, z: float, w: float = 0.5):
    """A drawer pull: two posts and a bar, standing off a front face at y (front = -Y)."""
    for dx in (-w / 2, w / 2):
        s.box("Trim", (0.06, 0.08, 0.06), (x + dx, y - 0.04, z))
    s.box("Trim", (w + 0.06, 0.05, 0.06), (x, y - 0.1, z))


def shelf_rare():
    s = Skin("ShelfRare")
    tier_mats(s)
    L, D = 11.2, 4.2
    s.box("Frame", (L, D, 0.4), (0, 0, 0.2))
    s.box("Body", (L - 0.3, D - 0.3, 3.3), (0, 0, 0.4 + 3.3 / 2))
    s.box("Trim", (L - 0.2, D - 0.2, 0.08), (0, 0, 3.66))  # thin rail under the top
    s.box("Top", (L, D, 0.5), (0, 0, 3.7 + 0.5 / 2))
    plane = (D - 0.3) / 2
    for sy in (-1, 1):
        for x in (-3.6, 0.0, 3.6):  # three framed drawer fronts with a pull each
            s.box("Frame", (3.2, 0.05, 2.7), (x, sy * (plane + 0.025), 2.0))
            s.box("Body", (2.9, 0.08, 2.4), (x, sy * (plane + 0.04), 2.0))
            if sy < 0:
                pull(s, x, -(plane + 0.08), 2.75)
            else:
                py = plane + 0.08
                for dx in (-0.25, 0.25):
                    s.box("Trim", (0.06, 0.08, 0.06), (x + dx, py + 0.04, 2.75))
                s.box("Trim", (0.56, 0.05, 0.06), (x, py + 0.1, 2.75))
    for sx in (-1, 1):  # end panels
        s.box("Frame", (0.05, 3.2, 2.7), (sx * ((L - 0.3) / 2 + 0.025), 0, 2.0))
        s.box("Body", (0.08, 2.9, 2.4), (sx * ((L - 0.3) / 2 + 0.04), 0, 2.0))
        for sy in (-1, 1):  # brass corner caps, top and bottom
            for z in (0.5, 3.5):
                s.box("Trim", (0.3, 0.3, 0.26), (sx * (L / 2 - 0.12), sy * (D / 2 - 0.12), z))
    return s.build()


def pedestal_rare():
    s = Skin("PedestalRare")
    tier_mats(s)
    W = 2.8
    s.box("Frame", (W, W, 0.3), (0, 0, 0.15))
    s.box("Frame", (2.5, 2.5, 0.25), (0, 0, 0.3 + 0.125))
    s.box("Trim", (2.24, 2.24, 0.08), (0, 0, 0.59))
    s.box("Body", (2.1, 2.1, 2.75), (0, 0, 0.63 + 2.75 / 2))
    s.box("Trim", (2.24, 2.24, 0.08), (0, 0, 3.42))
    s.box("Top", (2.5, 2.5, 0.2), (0, 0, 3.46 + 0.1))
    s.box("Top", (W, W, 0.54), (0, 0, 3.66 + 0.54 / 2))
    for k in range(4):  # a recessed panel on every face
        ang = k * math.pi / 2
        ca, sa = math.cos(ang), math.sin(ang)
        s.box("Frame", (1.5, 0.04, 2.1), (1.07 * sa, -1.07 * ca, 2.0), rot_z=ang)
    return s.build()


def cashier_rare():
    s = Skin("CashierRare")
    tier_mats(s)
    s.mat("Dark", "23252A", roughness=0.5)
    s.mat("Grey", "9AA0A6", metallic=0.5, roughness=0.4)
    s.mat("Screen", "2B3D2B", roughness=0.2)
    s.mat("Paper", "C8A878", roughness=0.9)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Bell", "C9A227", metallic=0.9, roughness=0.3)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    y_f, yb = counter_shell(s, "Top", "Frame", "Frame", "Trim")
    for x in (-2.55, 0.0, 2.55):  # three framed drawer fronts with pulls
        s.box("Frame", (2.3, 0.05, 2.2), (x, y_f - 0.025, 1.5))
        s.box("Body", (2.05, 0.08, 1.95), (x, y_f - 0.04, 1.5))
        pull(s, x, y_f - 0.08, 2.2)
    for sx in (-1, 1):
        xf = sx * (CW / 2 - 0.1)
        s.box("Body", (0.08, 1.7, 1.9), (xf + sx * 0.04, 0, 1.5))
        for z in (0.45, 2.65):
            s.box("Trim", (0.24, 0.24, 0.24), (sx * (CW / 2 - 0.06), -CD / 2 + 0.06, z))
    for x in (-3.15, -2.15, 2.05, 3.05):
        s.box("Paper", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Grey", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Dark", "trim": "Grey", "body": "Dark", "deck": "Grey", "keys": "Receipt", "pole": "Grey",
                     "frame": "Dark", "screen": "Screen", "drawer": "Dark", "tray": "Trim", "inset": "Dark",
                     "bellbase": "Dark", "bell": "Bell", "bill": "Bill", "collar": "Grey"})
    return s.build()


def epic_mats(s: Skin):
    s.mat("Body", "1F7A7A", roughness=0.4)
    s.mat("Frame", "155454", roughness=0.5)
    s.mat("Top", "155454", roughness=0.4)
    s.mat("Trim", "F0E8D6", roughness=0.5)
    s.mat("Brass", "D6A846", metallic=0.9, roughness=0.3)
    s.mat("Glow", "FFE6B0", emission=3.0)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Dark", "1E1A18", roughness=0.7)


def glass_window(s: Skin, x: float, y_face: float, zc: float, w: float, h: float):
    """A glass-front display niche on a front face (-Y): Trim frame, dark back, glowing top strip, glass, brass sill."""
    s.box("Trim", (w + 0.24, 0.06, h + 0.24), (x, y_face - 0.03, zc))
    s.box("Dark", (w, 0.04, h), (x, y_face - 0.07, zc))
    s.box("Glow", (w - 0.1, 0.05, 0.06), (x, y_face - 0.1, zc + h / 2 - 0.08))
    s.box("Glass", (w, 0.03, h), (x, y_face - 0.13, zc))
    s.box("Brass", (w + 0.3, 0.12, 0.07), (x, y_face - 0.1, zc - h / 2 - 0.1))


def shelf_epic():
    s = Skin("ShelfEpic")
    epic_mats(s)
    L, D = 11.2, 4.2
    s.box("Frame", (L, D, 0.42), (0, 0, 0.21))
    s.box("Brass", (L - 0.1, D - 0.1, 0.06), (0, 0, 0.45))
    s.box("Body", (L - 0.3, D - 0.3, 3.18), (0, 0, 0.48 + 3.18 / 2))
    s.box("Glow", (L - 0.25, D - 0.25, 0.06), (0, 0, 3.69))
    s.box("Top", (L, D, 0.48), (0, 0, 3.72 + 0.48 / 2))
    plane = (D - 0.3) / 2
    for sy in (-1, 1):
        if sy < 0:
            glass_window(s, 0.0, -plane, 2.05, 3.0, 2.2)
            xs = (-3.75, 3.75)
        else:
            xs = (-3.75, 0.0, 3.75)
        for x in xs:  # cream framed raised panels
            s.box("Trim", (2.9, 0.05, 2.5), (x, sy * (plane + 0.025), 2.05))
            s.box("Body", (2.6, 0.08, 2.2), (x, sy * (plane + 0.04), 2.05))
            s.box("Trim", (1.6, 0.1, 0.06), (x, sy * (plane + 0.06), 2.05))
    for sx in (-1, 1):
        s.box("Trim", (0.05, 3.2, 2.5), (sx * ((L - 0.3) / 2 + 0.025), 0, 2.05))
        s.box("Body", (0.08, 2.9, 2.2), (sx * ((L - 0.3) / 2 + 0.04), 0, 2.05))
        for sy in (-1, 1):  # cream corner pilasters with brass caps
            cx, cy = sx * (L / 2 - 0.15), sy * (D / 2 - 0.15)
            s.box("Trim", (0.34, 0.34, 3.1), (cx, cy, 2.05))
            s.box("Brass", (0.42, 0.42, 0.1), (cx, cy, 3.6))
            s.box("Brass", (0.42, 0.42, 0.1), (cx, cy, 0.53))
    return s.build()


def pedestal_epic():
    s = Skin("PedestalEpic")
    epic_mats(s)
    W = 2.8
    s.box("Frame", (W, W, 0.32), (0, 0, 0.16))
    s.box("Brass", (2.56, 2.56, 0.08), (0, 0, 0.36))
    s.box("Body", (2.2, 2.2, 2.9), (0, 0, 0.4 + 2.9 / 2))
    for cx in (-1.1, 1.1):
        for cy in (-1.1, 1.1):
            s.box("Trim", (0.16, 0.16, 2.9), (cx, cy, 0.4 + 2.9 / 2))
    s.box("Brass", (2.36, 2.36, 0.1), (0, 0, 3.35))
    s.box("Glow", (2.46, 2.46, 0.06), (0, 0, 3.43))
    s.box("Frame", (W, W, 0.5), (0, 0, 3.46 + 0.25))  # 3.46 .. 3.96
    # the cushion (Trim = the velvet colour) sits in a brass rim; its top is exactly 4.2
    s.box("Brass", (2.5, 2.5, 0.08), (0, 0, 4.0))
    s.box("Trim", (2.3, 2.3, 0.2), (0, 0, 4.1))
    for k in range(4):  # rope trim round the cushion + a brass diamond on each face of the column
        ang = k * math.pi / 2
        ca, sa = math.cos(ang), math.sin(ang)
        s.box("Trim", (2.5, 0.06, 0.08), (1.25 * sa, -1.25 * ca, 3.92), rot_z=ang)
        s.box("Brass", (0.36, 0.04, 0.36), (1.12 * sa, -1.12 * ca, 2.0), rot_z=ang)
    return s.build()


def cashier_epic():
    s = Skin("CashierEpic")
    epic_mats(s)
    s.mat("Paper", "C8A878", roughness=0.9)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    s.mat("Grey", "9AA0A6", metallic=0.5, roughness=0.4)
    s.mat("Screen", "2B3D2B", roughness=0.2)
    y_f, yb = counter_shell(s, "Top", "Frame", "Frame", "Trim")
    glass_window(s, 0.0, y_f, 1.5, 2.4, 1.8)
    for x in (-2.75, 2.75):
        s.box("Trim", (2.2, 0.05, 2.1), (x, y_f - 0.025, 1.5))
        s.box("Body", (1.95, 0.08, 1.85), (x, y_f - 0.04, 1.5))
        s.box("Trim", (1.2, 0.1, 0.06), (x, y_f - 0.06, 1.5))
    s.box("Glow", (CW - 0.3, 0.05, 0.07), (0, y_f - 0.05, 2.73))
    for sx in (-1, 1):
        xf = sx * (CW / 2 - 0.1)
        s.box("Body", (0.08, 1.7, 1.9), (xf + sx * 0.04, 0, 1.5))
        s.box("Trim", (0.3, 0.3, 2.5), (sx * (CW / 2 - 0.1), -CD / 2 + 0.1, 1.55))
    for x in (-3.15, -2.15, 2.05, 3.05):
        s.box("Paper", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Brass", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Frame", "trim": "Brass", "body": "Trim", "deck": "Frame", "keys": "Brass", "pole": "Brass",
                     "frame": "Brass", "screen": "Glow", "drawer": "Frame", "tray": "Brass", "inset": "Dark",
                     "bellbase": "Frame", "bell": "Brass", "bill": "Bill", "collar": "Brass"})
    return s.build()


# ===== RARE / EPIC shared shapes (2026-12-04) =====
# Painted templates (Studio attribute Paint = true): SkinModelController.paint recolours Body / Frame / Top / Trim (and Glow
# with look.light) from each skin's look, so ONE shape serves every skin of that rarity: Rare = Brass Trim, Marble, Narra,
# Insider's Plinth; Epic = Teal Cabinet, Velvet Top, Capiz Pearl. Other parts (Brass, Glass, Dark, register props) keep
# their colours. Default colours here are only the Blender preview.

def tier_mats(s: Skin):
    s.mat("Body", "785032", roughness=0.6)
    s.mat("Frame", "4E3420", roughness=0.65)
    s.mat("Top", "4E3420", roughness=0.5)
    s.mat("Trim", "D6A846", metallic=0.8, roughness=0.35)


def pull(s: Skin, x: float, y: float, z: float, w: float = 0.5):
    """A drawer pull: two posts and a bar, standing off a front face at y (front = -Y)."""
    for dx in (-w / 2, w / 2):
        s.box("Trim", (0.06, 0.08, 0.06), (x + dx, y - 0.04, z))
    s.box("Trim", (w + 0.06, 0.05, 0.06), (x, y - 0.1, z))


def shelf_rare():
    s = Skin("ShelfRare")
    tier_mats(s)
    L, D = 11.2, 4.2
    s.box("Frame", (L, D, 0.4), (0, 0, 0.2))
    s.box("Body", (L - 0.3, D - 0.3, 3.3), (0, 0, 0.4 + 3.3 / 2))
    s.box("Trim", (L - 0.2, D - 0.2, 0.08), (0, 0, 3.66))  # thin rail under the top
    s.box("Top", (L, D, 0.5), (0, 0, 3.7 + 0.5 / 2))
    plane = (D - 0.3) / 2
    for sy in (-1, 1):
        for x in (-3.6, 0.0, 3.6):  # three framed drawer fronts with a pull each
            s.box("Frame", (3.2, 0.05, 2.7), (x, sy * (plane + 0.025), 2.0))
            s.box("Body", (2.9, 0.08, 2.4), (x, sy * (plane + 0.04), 2.0))
            if sy < 0:
                pull(s, x, -(plane + 0.08), 2.75)
            else:
                py = plane + 0.08
                for dx in (-0.25, 0.25):
                    s.box("Trim", (0.06, 0.08, 0.06), (x + dx, py + 0.04, 2.75))
                s.box("Trim", (0.56, 0.05, 0.06), (x, py + 0.1, 2.75))
    for sx in (-1, 1):  # end panels
        s.box("Frame", (0.05, 3.2, 2.7), (sx * ((L - 0.3) / 2 + 0.025), 0, 2.0))
        s.box("Body", (0.08, 2.9, 2.4), (sx * ((L - 0.3) / 2 + 0.04), 0, 2.0))
        for sy in (-1, 1):  # brass corner caps, top and bottom
            for z in (0.5, 3.5):
                s.box("Trim", (0.3, 0.3, 0.26), (sx * (L / 2 - 0.12), sy * (D / 2 - 0.12), z))
    return s.build()


def pedestal_rare():
    s = Skin("PedestalRare")
    tier_mats(s)
    W = 2.8
    s.box("Frame", (W, W, 0.3), (0, 0, 0.15))
    s.box("Frame", (2.5, 2.5, 0.25), (0, 0, 0.3 + 0.125))
    s.box("Trim", (2.24, 2.24, 0.08), (0, 0, 0.59))
    s.box("Body", (2.1, 2.1, 2.75), (0, 0, 0.63 + 2.75 / 2))
    s.box("Trim", (2.24, 2.24, 0.08), (0, 0, 3.42))
    s.box("Top", (2.5, 2.5, 0.2), (0, 0, 3.46 + 0.1))
    s.box("Top", (W, W, 0.54), (0, 0, 3.66 + 0.54 / 2))
    for k in range(4):  # a recessed panel on every face
        ang = k * math.pi / 2
        ca, sa = math.cos(ang), math.sin(ang)
        s.box("Frame", (1.5, 0.04, 2.1), (1.07 * sa, -1.07 * ca, 2.0), rot_z=ang)
    return s.build()


def cashier_rare():
    s = Skin("CashierRare")
    tier_mats(s)
    s.mat("Dark", "23252A", roughness=0.5)
    s.mat("Grey", "9AA0A6", metallic=0.5, roughness=0.4)
    s.mat("Screen", "2B3D2B", roughness=0.2)
    s.mat("Paper", "C8A878", roughness=0.9)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Bell", "C9A227", metallic=0.9, roughness=0.3)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    y_f, yb = counter_shell(s, "Top", "Frame", "Frame", "Trim")
    for x in (-2.55, 0.0, 2.55):  # three framed drawer fronts with pulls
        s.box("Frame", (2.3, 0.05, 2.2), (x, y_f - 0.025, 1.5))
        s.box("Body", (2.05, 0.08, 1.95), (x, y_f - 0.04, 1.5))
        pull(s, x, y_f - 0.08, 2.2)
    for sx in (-1, 1):
        xf = sx * (CW / 2 - 0.1)
        s.box("Body", (0.08, 1.7, 1.9), (xf + sx * 0.04, 0, 1.5))
        for z in (0.45, 2.65):
            s.box("Trim", (0.24, 0.24, 0.24), (sx * (CW / 2 - 0.06), -CD / 2 + 0.06, z))
    for x in (-3.15, -2.15, 2.05, 3.05):
        s.box("Paper", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Grey", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Dark", "trim": "Grey", "body": "Dark", "deck": "Grey", "keys": "Receipt", "pole": "Grey",
                     "frame": "Dark", "screen": "Screen", "drawer": "Dark", "tray": "Trim", "inset": "Dark",
                     "bellbase": "Dark", "bell": "Bell", "bill": "Bill", "collar": "Grey"})
    return s.build()


def epic_mats(s: Skin):
    s.mat("Body", "1F7A7A", roughness=0.4)
    s.mat("Frame", "155454", roughness=0.5)
    s.mat("Top", "155454", roughness=0.4)
    s.mat("Trim", "F0E8D6", roughness=0.5)
    s.mat("Brass", "D6A846", metallic=0.9, roughness=0.3)
    s.mat("Glow", "FFE6B0", emission=3.0)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Dark", "1E1A18", roughness=0.7)


def glass_window(s: Skin, x: float, y_face: float, zc: float, w: float, h: float):
    """A glass-front display niche on a front face (-Y): Trim frame, dark back, glowing top strip, glass, brass sill."""
    s.box("Trim", (w + 0.24, 0.06, h + 0.24), (x, y_face - 0.03, zc))
    s.box("Dark", (w, 0.04, h), (x, y_face - 0.07, zc))
    s.box("Glow", (w - 0.1, 0.05, 0.06), (x, y_face - 0.1, zc + h / 2 - 0.08))
    s.box("Glass", (w, 0.03, h), (x, y_face - 0.13, zc))
    s.box("Brass", (w + 0.3, 0.12, 0.07), (x, y_face - 0.1, zc - h / 2 - 0.1))


def shelf_epic():
    s = Skin("ShelfEpic")
    epic_mats(s)
    L, D = 11.2, 4.2
    s.box("Frame", (L, D, 0.42), (0, 0, 0.21))
    s.box("Brass", (L - 0.1, D - 0.1, 0.06), (0, 0, 0.45))
    s.box("Body", (L - 0.3, D - 0.3, 3.18), (0, 0, 0.48 + 3.18 / 2))
    s.box("Glow", (L - 0.25, D - 0.25, 0.06), (0, 0, 3.69))
    s.box("Top", (L, D, 0.48), (0, 0, 3.72 + 0.48 / 2))
    plane = (D - 0.3) / 2
    for sy in (-1, 1):
        if sy < 0:
            glass_window(s, 0.0, -plane, 2.05, 3.0, 2.2)
            xs = (-3.75, 3.75)
        else:
            xs = (-3.75, 0.0, 3.75)
        for x in xs:  # cream framed raised panels
            s.box("Trim", (2.9, 0.05, 2.5), (x, sy * (plane + 0.025), 2.05))
            s.box("Body", (2.6, 0.08, 2.2), (x, sy * (plane + 0.04), 2.05))
            s.box("Trim", (1.6, 0.1, 0.06), (x, sy * (plane + 0.06), 2.05))
    for sx in (-1, 1):
        s.box("Trim", (0.05, 3.2, 2.5), (sx * ((L - 0.3) / 2 + 0.025), 0, 2.05))
        s.box("Body", (0.08, 2.9, 2.2), (sx * ((L - 0.3) / 2 + 0.04), 0, 2.05))
        for sy in (-1, 1):  # cream corner pilasters with brass caps
            cx, cy = sx * (L / 2 - 0.15), sy * (D / 2 - 0.15)
            s.box("Trim", (0.34, 0.34, 3.1), (cx, cy, 2.05))
            s.box("Brass", (0.42, 0.42, 0.1), (cx, cy, 3.6))
            s.box("Brass", (0.42, 0.42, 0.1), (cx, cy, 0.53))
    return s.build()


def pedestal_epic():
    s = Skin("PedestalEpic")
    epic_mats(s)
    W = 2.8
    s.box("Frame", (W, W, 0.32), (0, 0, 0.16))
    s.box("Brass", (2.56, 2.56, 0.08), (0, 0, 0.36))
    s.box("Body", (2.2, 2.2, 2.9), (0, 0, 0.4 + 2.9 / 2))
    for cx in (-1.1, 1.1):
        for cy in (-1.1, 1.1):
            s.box("Trim", (0.16, 0.16, 2.9), (cx, cy, 0.4 + 2.9 / 2))
    s.box("Brass", (2.36, 2.36, 0.1), (0, 0, 3.35))
    s.box("Glow", (2.46, 2.46, 0.06), (0, 0, 3.43))
    s.box("Frame", (W, W, 0.5), (0, 0, 3.46 + 0.25))  # 3.46 .. 3.96
    # the cushion (Trim = the velvet colour) sits in a brass rim; its top is exactly 4.2
    s.box("Brass", (2.5, 2.5, 0.08), (0, 0, 4.0))
    s.box("Trim", (2.3, 2.3, 0.2), (0, 0, 4.1))
    for k in range(4):  # rope trim round the cushion + a brass diamond on each face of the column
        ang = k * math.pi / 2
        ca, sa = math.cos(ang), math.sin(ang)
        s.box("Trim", (2.5, 0.06, 0.08), (1.25 * sa, -1.25 * ca, 3.92), rot_z=ang)
        s.box("Brass", (0.36, 0.04, 0.36), (1.12 * sa, -1.12 * ca, 2.0), rot_z=ang)
    return s.build()


def cashier_epic():
    s = Skin("CashierEpic")
    epic_mats(s)
    s.mat("Paper", "C8A878", roughness=0.9)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    s.mat("Grey", "9AA0A6", metallic=0.5, roughness=0.4)
    s.mat("Screen", "2B3D2B", roughness=0.2)
    y_f, yb = counter_shell(s, "Top", "Frame", "Frame", "Trim")
    glass_window(s, 0.0, y_f, 1.5, 2.4, 1.8)
    for x in (-2.75, 2.75):
        s.box("Trim", (2.2, 0.05, 2.1), (x, y_f - 0.025, 1.5))
        s.box("Body", (1.95, 0.08, 1.85), (x, y_f - 0.04, 1.5))
        s.box("Trim", (1.2, 0.1, 0.06), (x, y_f - 0.06, 1.5))
    s.box("Glow", (CW - 0.3, 0.05, 0.07), (0, y_f - 0.05, 2.73))
    for sx in (-1, 1):
        xf = sx * (CW / 2 - 0.1)
        s.box("Body", (0.08, 1.7, 1.9), (xf + sx * 0.04, 0, 1.5))
        s.box("Trim", (0.3, 0.3, 2.5), (sx * (CW / 2 - 0.1), -CD / 2 + 0.1, 1.55))
    for x in (-3.15, -2.15, 2.05, 3.05):
        s.box("Paper", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Brass", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Frame", "trim": "Brass", "body": "Trim", "deck": "Frame", "keys": "Brass", "pole": "Brass",
                     "frame": "Brass", "screen": "Glow", "drawer": "Frame", "tray": "Brass", "inset": "Dark",
                     "bellbase": "Frame", "bell": "Brass", "bill": "Bill", "collar": "Brass"})
    return s.build()


# ===== RARE / EPIC shared shapes (2026-12-04) =====
# Painted templates (Studio attribute Paint = true): SkinModelController.paint recolours Body / Frame / Top / Trim (and Glow
# with look.light) from each skin's look, so ONE shape serves every skin of that rarity: Rare = Brass Trim, Marble, Narra,
# Insider's Plinth; Epic = Teal Cabinet, Velvet Top, Capiz Pearl. Other parts (Brass, Glass, Dark, register props) keep
# their colours. Default colours here are only the Blender preview.

def tier_mats(s: Skin):
    s.mat("Body", "785032", roughness=0.6)
    s.mat("Frame", "4E3420", roughness=0.65)
    s.mat("Top", "4E3420", roughness=0.5)
    s.mat("Trim", "D6A846", metallic=0.8, roughness=0.35)


def pull(s: Skin, x: float, y: float, z: float, w: float = 0.5):
    """A drawer pull: two posts and a bar, standing off a front face at y (front = -Y)."""
    for dx in (-w / 2, w / 2):
        s.box("Trim", (0.06, 0.08, 0.06), (x + dx, y - 0.04, z))
    s.box("Trim", (w + 0.06, 0.05, 0.06), (x, y - 0.1, z))


def shelf_rare():
    s = Skin("ShelfRare")
    tier_mats(s)
    L, D = 11.2, 4.2
    s.box("Frame", (L, D, 0.4), (0, 0, 0.2))
    s.box("Body", (L - 0.3, D - 0.3, 3.3), (0, 0, 0.4 + 3.3 / 2))
    s.box("Trim", (L - 0.2, D - 0.2, 0.08), (0, 0, 3.66))  # thin rail under the top
    s.box("Top", (L, D, 0.5), (0, 0, 3.7 + 0.5 / 2))
    plane = (D - 0.3) / 2
    for sy in (-1, 1):
        for x in (-3.6, 0.0, 3.6):  # three framed drawer fronts with a pull each
            s.box("Frame", (3.2, 0.05, 2.7), (x, sy * (plane + 0.025), 2.0))
            s.box("Body", (2.9, 0.08, 2.4), (x, sy * (plane + 0.04), 2.0))
            if sy < 0:
                pull(s, x, -(plane + 0.08), 2.75)
            else:
                py = plane + 0.08
                for dx in (-0.25, 0.25):
                    s.box("Trim", (0.06, 0.08, 0.06), (x + dx, py + 0.04, 2.75))
                s.box("Trim", (0.56, 0.05, 0.06), (x, py + 0.1, 2.75))
    for sx in (-1, 1):  # end panels
        s.box("Frame", (0.05, 3.2, 2.7), (sx * ((L - 0.3) / 2 + 0.025), 0, 2.0))
        s.box("Body", (0.08, 2.9, 2.4), (sx * ((L - 0.3) / 2 + 0.04), 0, 2.0))
        for sy in (-1, 1):  # brass corner caps, top and bottom
            for z in (0.5, 3.5):
                s.box("Trim", (0.3, 0.3, 0.26), (sx * (L / 2 - 0.12), sy * (D / 2 - 0.12), z))
    return s.build()


def pedestal_rare():
    s = Skin("PedestalRare")
    tier_mats(s)
    W = 2.8
    s.box("Frame", (W, W, 0.3), (0, 0, 0.15))
    s.box("Frame", (2.5, 2.5, 0.25), (0, 0, 0.3 + 0.125))
    s.box("Trim", (2.24, 2.24, 0.08), (0, 0, 0.59))
    s.box("Body", (2.1, 2.1, 2.75), (0, 0, 0.63 + 2.75 / 2))
    s.box("Trim", (2.24, 2.24, 0.08), (0, 0, 3.42))
    s.box("Top", (2.5, 2.5, 0.2), (0, 0, 3.46 + 0.1))
    s.box("Top", (W, W, 0.54), (0, 0, 3.66 + 0.54 / 2))
    for k in range(4):  # a recessed panel on every face
        ang = k * math.pi / 2
        ca, sa = math.cos(ang), math.sin(ang)
        s.box("Frame", (1.5, 0.04, 2.1), (1.07 * sa, -1.07 * ca, 2.0), rot_z=ang)
    return s.build()


def cashier_rare():
    s = Skin("CashierRare")
    tier_mats(s)
    s.mat("Dark", "23252A", roughness=0.5)
    s.mat("Grey", "9AA0A6", metallic=0.5, roughness=0.4)
    s.mat("Screen", "2B3D2B", roughness=0.2)
    s.mat("Paper", "C8A878", roughness=0.9)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Bell", "C9A227", metallic=0.9, roughness=0.3)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    y_f, yb = counter_shell(s, "Top", "Frame", "Frame", "Trim")
    for x in (-2.55, 0.0, 2.55):  # three framed drawer fronts with pulls
        s.box("Frame", (2.3, 0.05, 2.2), (x, y_f - 0.025, 1.5))
        s.box("Body", (2.05, 0.08, 1.95), (x, y_f - 0.04, 1.5))
        pull(s, x, y_f - 0.08, 2.2)
    for sx in (-1, 1):
        xf = sx * (CW / 2 - 0.1)
        s.box("Body", (0.08, 1.7, 1.9), (xf + sx * 0.04, 0, 1.5))
        for z in (0.45, 2.65):
            s.box("Trim", (0.24, 0.24, 0.24), (sx * (CW / 2 - 0.06), -CD / 2 + 0.06, z))
    for x in (-3.15, -2.15, 2.05, 3.05):
        s.box("Paper", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Grey", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Dark", "trim": "Grey", "body": "Dark", "deck": "Grey", "keys": "Receipt", "pole": "Grey",
                     "frame": "Dark", "screen": "Screen", "drawer": "Dark", "tray": "Trim", "inset": "Dark",
                     "bellbase": "Dark", "bell": "Bell", "bill": "Bill", "collar": "Grey"})
    return s.build()


def epic_mats(s: Skin):
    s.mat("Body", "1F7A7A", roughness=0.4)
    s.mat("Frame", "155454", roughness=0.5)
    s.mat("Top", "155454", roughness=0.4)
    s.mat("Trim", "F0E8D6", roughness=0.5)
    s.mat("Brass", "D6A846", metallic=0.9, roughness=0.3)
    s.mat("Glow", "FFE6B0", emission=3.0)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Dark", "1E1A18", roughness=0.7)


def glass_window(s: Skin, x: float, y_face: float, zc: float, w: float, h: float):
    """A glass-front display niche on a front face (-Y): Trim frame, dark back, glowing top strip, glass, brass sill."""
    s.box("Trim", (w + 0.24, 0.06, h + 0.24), (x, y_face - 0.03, zc))
    s.box("Dark", (w, 0.04, h), (x, y_face - 0.07, zc))
    s.box("Glow", (w - 0.1, 0.05, 0.06), (x, y_face - 0.1, zc + h / 2 - 0.08))
    s.box("Glass", (w, 0.03, h), (x, y_face - 0.13, zc))
    s.box("Brass", (w + 0.3, 0.12, 0.07), (x, y_face - 0.1, zc - h / 2 - 0.1))


def shelf_epic():
    s = Skin("ShelfEpic")
    epic_mats(s)
    L, D = 11.2, 4.2
    s.box("Frame", (L, D, 0.42), (0, 0, 0.21))
    s.box("Brass", (L - 0.1, D - 0.1, 0.06), (0, 0, 0.45))
    s.box("Body", (L - 0.3, D - 0.3, 3.18), (0, 0, 0.48 + 3.18 / 2))
    s.box("Glow", (L - 0.25, D - 0.25, 0.06), (0, 0, 3.69))
    s.box("Top", (L, D, 0.48), (0, 0, 3.72 + 0.48 / 2))
    plane = (D - 0.3) / 2
    for sy in (-1, 1):
        if sy < 0:
            glass_window(s, 0.0, -plane, 2.05, 3.0, 2.2)
            xs = (-3.75, 3.75)
        else:
            xs = (-3.75, 0.0, 3.75)
        for x in xs:  # cream framed raised panels
            s.box("Trim", (2.9, 0.05, 2.5), (x, sy * (plane + 0.025), 2.05))
            s.box("Body", (2.6, 0.08, 2.2), (x, sy * (plane + 0.04), 2.05))
            s.box("Trim", (1.6, 0.1, 0.06), (x, sy * (plane + 0.06), 2.05))
    for sx in (-1, 1):
        s.box("Trim", (0.05, 3.2, 2.5), (sx * ((L - 0.3) / 2 + 0.025), 0, 2.05))
        s.box("Body", (0.08, 2.9, 2.2), (sx * ((L - 0.3) / 2 + 0.04), 0, 2.05))
        for sy in (-1, 1):  # cream corner pilasters with brass caps
            cx, cy = sx * (L / 2 - 0.15), sy * (D / 2 - 0.15)
            s.box("Trim", (0.34, 0.34, 3.1), (cx, cy, 2.05))
            s.box("Brass", (0.42, 0.42, 0.1), (cx, cy, 3.6))
            s.box("Brass", (0.42, 0.42, 0.1), (cx, cy, 0.53))
    return s.build()


def pedestal_epic():
    s = Skin("PedestalEpic")
    epic_mats(s)
    W = 2.8
    s.box("Frame", (W, W, 0.32), (0, 0, 0.16))
    s.box("Brass", (2.56, 2.56, 0.08), (0, 0, 0.36))
    s.box("Body", (2.2, 2.2, 2.9), (0, 0, 0.4 + 2.9 / 2))
    for cx in (-1.1, 1.1):
        for cy in (-1.1, 1.1):
            s.box("Trim", (0.16, 0.16, 2.9), (cx, cy, 0.4 + 2.9 / 2))
    s.box("Brass", (2.36, 2.36, 0.1), (0, 0, 3.35))
    s.box("Glow", (2.46, 2.46, 0.06), (0, 0, 3.43))
    s.box("Frame", (W, W, 0.5), (0, 0, 3.46 + 0.25))  # 3.46 .. 3.96
    # the cushion (Trim = the velvet colour) sits in a brass rim; its top is exactly 4.2
    s.box("Brass", (2.5, 2.5, 0.08), (0, 0, 4.0))
    s.box("Trim", (2.3, 2.3, 0.2), (0, 0, 4.1))
    for k in range(4):  # rope trim round the cushion + a brass diamond on each face of the column
        ang = k * math.pi / 2
        ca, sa = math.cos(ang), math.sin(ang)
        s.box("Trim", (2.5, 0.06, 0.08), (1.25 * sa, -1.25 * ca, 3.92), rot_z=ang)
        s.box("Brass", (0.36, 0.04, 0.36), (1.12 * sa, -1.12 * ca, 2.0), rot_z=ang)
    return s.build()


def cashier_epic():
    s = Skin("CashierEpic")
    epic_mats(s)
    s.mat("Paper", "C8A878", roughness=0.9)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    s.mat("Grey", "9AA0A6", metallic=0.5, roughness=0.4)
    s.mat("Screen", "2B3D2B", roughness=0.2)
    y_f, yb = counter_shell(s, "Top", "Frame", "Frame", "Trim")
    glass_window(s, 0.0, y_f, 1.5, 2.4, 1.8)
    for x in (-2.75, 2.75):
        s.box("Trim", (2.2, 0.05, 2.1), (x, y_f - 0.025, 1.5))
        s.box("Body", (1.95, 0.08, 1.85), (x, y_f - 0.04, 1.5))
        s.box("Trim", (1.2, 0.1, 0.06), (x, y_f - 0.06, 1.5))
    s.box("Glow", (CW - 0.3, 0.05, 0.07), (0, y_f - 0.05, 2.73))
    for sx in (-1, 1):
        xf = sx * (CW / 2 - 0.1)
        s.box("Body", (0.08, 1.7, 1.9), (xf + sx * 0.04, 0, 1.5))
        s.box("Trim", (0.3, 0.3, 2.5), (sx * (CW / 2 - 0.1), -CD / 2 + 0.1, 1.55))
    for x in (-3.15, -2.15, 2.05, 3.05):
        s.box("Paper", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Brass", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Frame", "trim": "Brass", "body": "Trim", "deck": "Frame", "keys": "Brass", "pole": "Brass",
                     "frame": "Brass", "screen": "Glow", "drawer": "Frame", "tray": "Brass", "inset": "Dark",
                     "bellbase": "Frame", "bell": "Brass", "bill": "Bill", "collar": "Brass"})
    return s.build()



# ===== LUXURY SETS (2026-12-04, Ace: "very luxury", one Relic + two Secret) =====
# Galleon Trade (Relic): polished mahogany, navy leather panels, gold compass roses and anchor, gilded rope, amber portholes.
# Perlas ng Silangan (Secret): mother-of-pearl, rose gold, scallop shells in relief, strings of pearls, glowing pearls.
# Bakunawa Eclipse (Secret): black lacquer, gold dragon scales, crimson, eclipse medallions, a gold serpent winding round.
# Same footprints and flat tops as every skin (shelf 11.2 x 4.2, pedestal 2.8, top at 4.2; cashier = counter_shell).


def _apply_rot(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)


def ball(s: Skin, part: str, r: float, center, scale=(1, 1, 1), seg: int = 10, rings: int = 6):
    o = c.sphere(f"{s.id}_{part}", r, center, scale=scale, segments=seg, rings=rings)
    return s.add(part, o)


def ring(s: Skin, part: str, major: float, minor: float, center, axis: str = "y", seg: int = 20):
    """A torus facing along an axis: 'y' = on a front / back face, 'x' = on an end face, 'z' = lying flat."""
    rot = {"y": (math.pi / 2, 0, 0), "x": (0, math.pi / 2, 0), "z": (0, 0, 0)}[axis]
    o = c.torus(f"{s.id}_{part}", major, minor, center, rot, major_seg=seg, minor_seg=6)
    _apply_rot(o)
    return s.add(part, o)


def disc(s: Skin, part: str, r: float, depth: float, center, axis: str = "y", verts: int = 20):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=center)
    o = bpy.context.active_object
    o.name = f"{s.id}_{part}"
    if axis == "y":
        o.rotation_euler = (math.pi / 2, 0, 0)
        _apply_rot(o)
    elif axis == "x":
        o.rotation_euler = (0, math.pi / 2, 0)
        _apply_rot(o)
    return s.add(part, o)


def frame_y(s: Skin, part: str, x: float, y: float, z: float, w: float, h: float, t: float = 0.07, d: float = 0.05):
    """A thin rectangular moulding on a front / back face (y = the face plane)."""
    s.box(part, (w, d, t), (x, y, z + h / 2 - t / 2))
    s.box(part, (w, d, t), (x, y, z - h / 2 + t / 2))
    s.box(part, (t, d, h), (x - w / 2 + t / 2, y, z))
    s.box(part, (t, d, h), (x + w / 2 - t / 2, y, z))


def frame_x(s: Skin, part: str, x: float, y: float, z: float, w: float, h: float, t: float = 0.07, d: float = 0.05):
    s.box(part, (d, w, t), (x, y, z + h / 2 - t / 2))
    s.box(part, (d, w, t), (x, y, z - h / 2 + t / 2))
    s.box(part, (d, t, h), (x, y - w / 2 + t / 2, z))
    s.box(part, (d, t, h), (x, y + w / 2 - t / 2, z))


def shelf_body(s: Skin, base: str, band: str, body: str, slab: str, inset: str):
    """The luxury shelf block: plinth, gold band, body, gold band, top slab, three flush squares where items stand."""
    L, D = 11.2, 4.2
    s.box(base, (L, D, 0.4), (0, 0, 0.2))
    s.box(band, (L - 0.08, D - 0.08, 0.07), (0, 0, 0.435))
    s.box(body, (L - 0.4, D - 0.4, 3.1), (0, 0, 0.47 + 1.55))
    s.box(band, (L - 0.08, D - 0.08, 0.08), (0, 0, 3.61))
    s.box(slab, (L, D, 0.55), (0, 0, TOP - 0.275))
    for x in (-3.5, 0.0, 3.5):
        s.box(inset, (2.6, 2.6, 0.01), (x, 0, TOP - 0.005))
    return L, D


def pedestal_body(s: Skin, base: str, band: str, body: str, cap: str, inset: str):
    W = 2.8
    s.box(base, (W, W, 0.32), (0, 0, 0.16))
    s.box(band, (2.62, 2.62, 0.08), (0, 0, 0.36))
    s.box(base, (2.5, 2.5, 0.2), (0, 0, 0.5))
    s.box(body, (2.2, 2.2, 2.9), (0, 0, 0.6 + 1.45))
    s.box(band, (2.5, 2.5, 0.08), (0, 0, 3.54))
    s.box(cap, (W, W, 0.62), (0, 0, TOP - 0.31))
    s.box(inset, (2.3, 2.3, 0.01), (0, 0, TOP - 0.005))
    return W


def faces4(fn):
    """Call fn(at, rot) for the 4 faces of a pedestal; at(u, v, z) = point u along the face, v outward from the centre."""
    for k in range(4):
        ang = k * math.pi / 2
        ca, sa = math.cos(ang), math.sin(ang)

        def at(u, v, z, ca=ca, sa=sa):
            return (u * ca + v * sa, u * sa - v * ca, z)

        fn(at, ang)


# ----- GALLEON TRADE (Relic) -----
MAHOGANY, MAHOGANY_DK, GOLD, NAVY, IVORY, AMBER, ROPE = "5A2418", "3A160E", "E8B850", "1E2A4A", "F2E6CC", "FFB45A", "D9B86C"


def galleon_mats(s: Skin):
    s.mat("Wood", MAHOGANY, roughness=0.3)
    s.mat("WoodDark", MAHOGANY_DK, roughness=0.35)
    s.mat("Gold", GOLD, metallic=0.95, roughness=0.22)
    s.mat("Leather", NAVY, roughness=0.6)
    s.mat("Ivory", IVORY, roughness=0.35)
    s.mat("Glow", AMBER, emission=3.0)
    s.mat("Rope", ROPE, metallic=0.6, roughness=0.4)


def compass_rose_y(s: Skin, x: float, y: float, z: float, size: float):
    """A gold compass rose on a front face: 4 long points, 4 short, an ivory centre with a gold ring."""
    s.box("Gold", (0.07, 0.03, size), (x, y, z))
    s.box("Gold", (size, 0.03, 0.07), (x, y, z))
    for a in (math.pi / 4, -math.pi / 4):
        s.box("Gold", (0.06, 0.03, size * 0.62), (x, y, z), rot_y=a)
    disc(s, "Ivory", size * 0.14, 0.04, (x, y - 0.01, z))
    ring(s, "Gold", size * 0.3, 0.025, (x, y - 0.01, z))


def anchor_y(s: Skin, x: float, y: float, z: float, h: float):
    s.box("Gold", (0.1, 0.04, h), (x, y, z))  # shank
    s.box("Gold", (h * 0.5, 0.04, 0.09), (x, y, z + h * 0.32))  # stock
    ring(s, "Gold", h * 0.09, 0.03, (x, y, z + h * 0.55))
    for sgn in (-1, 1):  # arms + flukes
        s.box("Gold", (h * 0.36, 0.04, 0.09), (x + sgn * h * 0.14, y, z - h * 0.42), rot_y=-sgn * 0.55)
        s.box("Gold", (0.16, 0.04, 0.22), (x + sgn * h * 0.3, y, z - h * 0.3), rot_y=-sgn * 0.5)


def porthole_y(s: Skin, x: float, y: float, z: float, r: float):
    ring(s, "Gold", r, 0.07, (x, y, z))
    disc(s, "Glow", r * 0.85, 0.04, (x, y + 0.02, z))
    for k in range(6):  # bolts round the ring
        a = k * math.pi / 3
        ball(s, "Gold", 0.035, (x + math.cos(a) * (r + 0.1), y - 0.02, z + math.sin(a) * (r + 0.1)), seg=6, rings=4)


def rope_row(s: Skin, x0: float, x1: float, y: float, z: float, axis: str = "x"):
    """Gilded twisted rope: slanted beads along an edge."""
    n = int((x1 - x0) / 0.18)
    for i in range(n):
        t = x0 + (i + 0.5) * (x1 - x0) / n
        o = ball(s, "Rope", 0.075, (t, y, z) if axis == "x" else (y, t, z), scale=(1.7, 1, 1) if axis == "x" else (1, 1.7, 1), seg=8, rings=5)
        o.rotation_euler = (0, 0.7, 0) if axis == "x" else (0.7, 0, 0)
        _apply_rot(o)


def shelf_galleon():
    s = Skin("ShelfGalleon")
    galleon_mats(s)
    L, D = shelf_body(s, "WoodDark", "Gold", "Wood", "Wood", "Leather")
    fy = -(D - 0.4) / 2
    # front: navy leather panels in gold frames (compass roses left / right, the anchor in the middle), ivory pilasters
    for x in (-3.55, 0.0, 3.55):
        s.box("Leather", (2.8, 0.05, 2.3), (x, fy - 0.025, 2.0))
        frame_y(s, "Gold", x, fy - 0.06, 2.0, 2.9, 2.4)
        if x == 0.0:
            anchor_y(s, x, fy - 0.08, 2.0, 1.6)
        else:
            compass_rose_y(s, x, fy - 0.08, 2.0, 1.5)
    for x in (-5.3, -1.775, 1.775, 5.3):
        s.box("Ivory", (0.46, 0.1, 2.9), (x, fy - 0.05, 2.02))
        s.box("Gold", (0.6, 0.14, 0.12), (x, fy - 0.07, 3.45))  # capital
        s.box("Gold", (0.6, 0.14, 0.12), (x, fy - 0.07, 0.6))  # base
        if abs(x) > 5:
            porthole_y(s, x, fy - 0.12, 2.0, 0.2)
        else:
            for z in (1.2, 2.0, 2.8):
                ball(s, "Gold", 0.06, (x, fy - 0.12, z), seg=8, rings=5)
    rope_row(s, -L / 2 + 0.15, L / 2 - 0.15, -D / 2 - 0.02, 3.52)
    # back (owner side): three framed mahogany panels
    by = (D - 0.4) / 2
    for x in (-3.55, 0.0, 3.55):
        frame_y(s, "Gold", x, by + 0.03, 2.0, 2.9, 2.3)
    # ends: a leather panel with a porthole each
    for sg in (-1, 1):
        xf = sg * (L - 0.4) / 2
        s.box("Leather", (0.05, 2.6, 2.3), (xf + sg * 0.025, 0, 2.0))
        frame_x(s, "Gold", xf + sg * 0.06, 0, 2.0, 2.7, 2.4)
        ring(s, "Gold", 0.42, 0.07, (xf + sg * 0.1, 0, 2.0), axis="x")
        disc(s, "Glow", 0.36, 0.04, (xf + sg * 0.08, 0, 2.0), axis="x")
    return s.build()


def pedestal_galleon():
    s = Skin("PedestalGalleon")
    galleon_mats(s)
    pedestal_body(s, "WoodDark", "Gold", "Wood", "Wood", "Leather")

    def face(at, rot):
        s.box("Leather", (1.6, 0.05, 2.3), at(0, 1.12, 2.05), rot_z=rot)
        s.box("Gold", (1.7, 0.05, 0.07), at(0, 1.14, 3.2), rot_z=rot)
        s.box("Gold", (1.7, 0.05, 0.07), at(0, 1.14, 0.9), rot_z=rot)
        s.box("Gold", (0.07, 0.05, 2.37), at(-0.82, 1.14, 2.05), rot_z=rot)
        s.box("Gold", (0.07, 0.05, 2.37), at(0.82, 1.14, 2.05), rot_z=rot)
        # a porthole medallion high, a compass star low
        cx, cy, cz = at(0, 1.18, 2.55)
        o = c.torus(f"{s.id}_Gold", 0.36, 0.06, (cx, cy, cz), (math.pi / 2, 0, rot), major_seg=20, minor_seg=6)
        _apply_rot(o)
        s.add("Gold", o)
        bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=0.3, depth=0.04, location=at(0, 1.16, 2.55))
        g = bpy.context.active_object
        g.rotation_euler = (math.pi / 2, 0, rot)
        _apply_rot(g)
        s.add("Glow", g)
        for a in (0, math.pi / 2, math.pi / 4, -math.pi / 4):
            ln = 0.9 if a in (0, math.pi / 2) else 0.55
            o2 = s.box("Gold", (0.06, 0.03, ln), at(0, 1.17, 1.45))
            o2.rotation_euler = (0, a, rot)
            _apply_rot(o2)
    faces4(face)
    # gilded rope round the column top and bottom
    for z in (3.42, 0.72):
        n = 56
        for i in range(n):
            a = i * 2 * math.pi / n
            o = ball(s, "Rope", 0.075, (math.cos(a) * 1.17, math.sin(a) * 1.17, z), scale=(1.7, 1, 1), seg=8, rings=5)
            o.rotation_euler = (0, 0.7, a + math.pi / 2)
            _apply_rot(o)
    for cx in (-1.1, 1.1):  # gold corner beads
        for cy in (-1.1, 1.1):
            s.box("Gold", (0.1, 0.1, 2.9), (cx, cy, 2.05))
    return s.build()


def cashier_galleon():
    s = Skin("CashierGalleon")
    galleon_mats(s)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Paper", "E8DCC0", roughness=0.9)
    y_f, yb = counter_shell(s, "Wood", "Wood", "WoodDark", "Gold")
    # customer face: the captain's desk, three leather panels (compass, anchor, compass), ivory pilasters, portholes at the ends
    for x in (-2.55, 0.0, 2.55):
        s.box("Leather", (2.1, 0.05, 1.8), (x, y_f - 0.025, 1.45))
        frame_y(s, "Gold", x, y_f - 0.06, 1.45, 2.2, 1.9)
        if x == 0.0:
            anchor_y(s, x, y_f - 0.08, 1.45, 1.25)
        else:
            compass_rose_y(s, x, y_f - 0.08, 1.45, 1.15)
    for x in (-3.8, -1.275, 1.275, 3.8):
        s.box("Ivory", (0.3, 0.1, 2.3), (x, y_f - 0.05, 1.6))
        s.box("Gold", (0.42, 0.14, 0.1), (x, y_f - 0.07, 2.72))
    rope_row(s, -CW / 2 + 0.1, CW / 2 - 0.1, -CD / 2 - 0.02, 2.62)
    for sg in (-1, 1):
        xf = sg * (CW / 2 - 0.1)
        ring(s, "Gold", 0.4, 0.07, (xf + sg * 0.12, 0, 1.5), axis="x")
        disc(s, "Glow", 0.34, 0.04, (xf + sg * 0.1, 0, 1.5), axis="x")
    # owner bays: rolled sea charts and a small chest
    for x in (-3.0, -2.6, -2.2):
        disc(s, "Paper", 0.12, 0.7, (x, yb, 1.75), axis="y")
    s.box("WoodDark", (0.9, 0.6, 0.5), (2.4, yb, 0.65))
    s.box("Gold", (0.94, 0.64, 0.06), (2.4, yb, 0.75))
    # on the top: a brass chronometer register under a glass dome, a ship's lantern, a gold bell
    top, rx = CH, -2.3
    s.box("WoodDark", (1.8, 1.3, 0.32), (rx, 0.15, top + 0.16))
    s.box("Gold", (1.86, 1.36, 0.06), (rx, 0.15, top + 0.34))
    disc(s, "Gold", 0.5, 0.18, (rx, 0.1, top + 0.46), axis="z")
    disc(s, "Ivory", 0.42, 0.04, (rx, 0.1, top + 0.56), axis="z")
    ball(s, "Glass", 0.5, (rx, 0.1, top + 0.56), scale=(1, 1, 0.75), seg=16, rings=8)
    s.box("Gold", (0.05, 0.36, 0.03), (rx, 0.1, top + 0.6))
    s.box("Gold", (0.28, 0.05, 0.03), (rx + 0.1, 0.1, top + 0.6))
    s.box("Leather", (1.4, 0.4, 0.2), (rx, 0.72, top + 0.44))  # key deck toward the owner
    lx = 2.9  # ship's lantern
    s.box("Gold", (0.5, 0.5, 0.08), (lx, 0.3, top + 0.04))
    for dx in (-0.2, 0.2):
        for dy in (-0.2, 0.2):
            s.box("Gold", (0.05, 0.05, 0.6), (lx + dx, 0.3 + dy, top + 0.38))
    s.box("Glow", (0.32, 0.32, 0.45), (lx, 0.3, top + 0.35))
    s.box("Gold", (0.5, 0.5, 0.08), (lx, 0.3, top + 0.7))
    ring(s, "Gold", 0.12, 0.025, (lx, 0.3, top + 0.84), axis="y")
    disc(s, "Gold", 0.2, 0.06, (0.6, 0.0, top + 0.03), axis="z")
    ball(s, "Gold", 0.18, (0.6, 0.0, top + 0.12), scale=(1, 1, 0.8))
    return s.build()


# ----- PERLAS NG SILANGAN (Secret) -----
PEARL, BLUSH, AQUA, ROSEGOLD, PEARL_GLOW = "F4ECE8", "E79AB6", "2F8A96", "D4805C", "E6F6FF"
PERLAS_DEEP = "143C49"  # v2: a deep ocean-teal body so the pearls and rose gold pop like jewellery on velvet


def perlas_mats(s: Skin):
    s.mat("Pearl", PEARL, roughness=0.25)
    s.mat("Blush", BLUSH, roughness=0.3)
    s.mat("Aqua", AQUA, roughness=0.3)
    s.mat("RoseGold", ROSEGOLD, metallic=0.95, roughness=0.22)
    s.mat("Glow", PEARL_GLOW, emission=2.4)
    s.mat("Bead", "FFFCFA", roughness=0.15)


def fan(s: Skin, part: str, center, r: float, depth: float = 0.05, rot_z: float = 0.0, n: int = 9):
    """A scallop-shell silhouette: a fan from a hinge (at center) through the upper half circle with a wavy edge, front face toward
    -Y (turned by rot_z). Built as one mesh."""
    pts = []
    steps = n * 4
    for i in range(steps + 1):
        a = math.radians(12) + (math.radians(156)) * i / steps
        wave = 1.0 - 0.08 * (0.5 - 0.5 * math.cos(i * 2 * math.pi / 4))  # one bump per rib
        pts.append((math.cos(a) * r * wave, math.sin(a) * r * wave))
    verts = [(0, 0, 0), (0, depth, 0)]
    for u, v in pts:
        verts.append((u, 0, v))
        verts.append((u, depth, v))
    faces = []
    m = len(pts)
    for i in range(m - 1):
        f0, b0, f1, b1 = 2 + i * 2, 3 + i * 2, 4 + i * 2, 5 + i * 2
        faces.append((0, f1, f0))
        faces.append((1, b0, b1))
        faces.append((f0, f1, b1, b0))
    faces.append((0, 2, 3, 1))
    last = 2 + (m - 1) * 2
    faces.append((0, 1, last + 1, last))
    mesh = bpy.data.meshes.new(f"{s.id}_{part}_fan")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    o = bpy.data.objects.new(f"{s.id}_{part}", mesh)
    bpy.context.collection.objects.link(o)
    o.location = center
    o.rotation_euler = (0, 0, rot_z)
    _apply_rot(o)
    return s.add(part, o)


def scallop_y(s: Skin, x: float, y: float, z: float, r: float, part: str = "Blush", rot_z: float = 0.0):
    """A scallop shell in relief on a face: a blush fan with rose-gold ribs from the hinge and a rose-gold hinge bar."""
    r *= 0.62
    fan(s, part, (x, y, z), r, 0.05, rot_z)
    ca, sa = math.cos(rot_z), math.sin(rot_z)
    for k in range(9):
        a = math.radians(20) + math.radians(140) * k / 8
        u, v = math.cos(a) * r * 0.48, math.sin(a) * r * 0.48
        o = s.box("RoseGold", (0.035, 0.03, r * 0.86), (x + u * ca, y + u * sa - 0.02 * ca, z + v))
        o.rotation_euler = (0, math.pi / 2 - a, rot_z)
        o.location = (x + u * ca - (-0.02) * sa * 0, y + u * sa - 0.02 * ca, z + v)
        _apply_rot(o)
    s.box("RoseGold", (r * 0.42, 0.07, r * 0.14), (x, y - 0.02, z), rot_z=rot_z)


def bead_row(s: Skin, x0: float, x1: float, y: float, z: float, r: float = 0.07, axis: str = "x"):
    n = int((x1 - x0) / (r * 2.3))
    for i in range(n):
        t = x0 + (i + 0.5) * (x1 - x0) / n
        ball(s, "Bead", r, (t, y, z) if axis == "x" else (y, t, z), seg=6, rings=4)



# ----- BAKUNAWA ECLIPSE (Secret) -----
LACQUER, LACQUER_RED, BGOLD, CRIMSON, MOON = "141218", "5A0E16", "E2B04A", "FF3A2A", "FFE8B8"


def bakunawa_mats(s: Skin):
    s.mat("Lacquer", LACQUER, roughness=0.12)
    s.mat("Red", LACQUER_RED, roughness=0.15)
    s.mat("Gold", BGOLD, metallic=0.95, roughness=0.2)
    s.mat("Glow", CRIMSON, emission=3.2)
    s.mat("Moon", MOON, emission=2.2)


def scales_y(s: Skin, x0: float, x1: float, y: float, z0: float, z1: float, size: float = 0.22):
    """Rows of gold dragon scales (diamonds) on a front face, every other row offset."""
    rows = int((z1 - z0) / (size * 0.8))
    for r in range(rows):
        z = z0 + (r + 0.5) * (z1 - z0) / rows
        off = size * 0.5 if r % 2 else 0
        n = int((x1 - x0) / size)
        for i in range(n):
            x = x0 + off + (i + 0.5) * (x1 - x0 - off) / n
            s.box("Gold", (size * 0.62, 0.03, size * 0.62), (x, y, z), rot_y=math.pi / 4)


def eclipse_y(s: Skin, x: float, y: float, z: float, r: float):
    """The Bakunawa's eclipse medallion: a gold ring, a crimson corona, the pale moon half-swallowed by a black disc."""
    ring(s, "Gold", r, 0.06, (x, y, z), seg=24)
    disc(s, "Glow", r * 0.92, 0.03, (x, y + 0.02, z), verts=24)
    disc(s, "Moon", r * 0.8, 0.04, (x, y, z), verts=24)
    disc(s, "Lacquer", r * 0.78, 0.05, (x + r * 0.32, y - 0.02, z + r * 0.08), verts=24)
    for k in range(12):  # gold rays
        a = k * math.pi / 6
        s.box("Gold", (0.05, 0.03, r * 0.35), (x + math.cos(a) * r * 1.25, y, z + math.sin(a) * r * 1.25), rot_y=-a + math.pi / 2)


def serpent_y(s: Skin, x0: float, x1: float, y: float, z: float, amp: float, head_right: bool = True):
    """A gold serpent winding along a front face: tapering body beads, crimson fins, a horned head with glowing eyes."""
    n = int((x1 - x0) / 0.16)
    for i in range(n + 1):
        t = i / n
        x = x0 + (x1 - x0) * t
        k = t if head_right else 1 - t
        rr = 0.07 + 0.11 * k
        zz = z + math.sin(t * math.pi * 3) * amp
        ball(s, "Gold", rr, (x, y - rr * 0.6, zz), seg=8, rings=5)
        if i % 3 == 0 and 0.1 < k < 0.9:
            s.box("Red", (0.05, 0.04, rr * 1.6), (x, y - rr * 0.9, zz + rr * 1.1))
    hx = x1 if head_right else x0
    hz = z + math.sin(math.pi * 3 * (1 if head_right else 0)) * amp
    sg = 1 if head_right else -1
    ball(s, "Gold", 0.24, (hx + sg * 0.12, y - 0.1, hz), scale=(1.3, 0.8, 0.8), seg=10, rings=6)
    for dx in (0.0, -0.12):
        ball(s, "Glow", 0.045, (hx + sg * (0.28 + dx), y - 0.26, hz + 0.06), seg=6, rings=4)
    s.box("Gold", (0.05, 0.05, 0.36), (hx, y - 0.16, hz + 0.28), rot_y=-sg * 0.6)
    s.box("Gold", (0.05, 0.05, 0.3), (hx - sg * 0.1, y - 0.16, hz + 0.26), rot_y=-sg * 0.9)




# ===== SECRET SETS v2 (2026-12-04, Ace: "make it worth the title secret") =====
# Much denser than any Relic / Mythic: every surface carries ornament, both sets glow from underneath (Neon underglow strip),
# and each has a hero piece across the customer face:
#   Perlas ng Silangan: pearl garlands swagging between the pilasters with teardrop pendants, prong-set glowing pearls, coral.
#   Bakunawa Eclipse: TWIN gold serpents winding in from both ends, jaws open, devouring the eclipse moon in the middle (the myth),
#   gold key-fret borders, cloud scrolls, red silk tassels.


def cone(s: Skin, part: str, r1: float, r2: float, h: float, center, verts: int = 10):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=h, location=center)
    o = bpy.context.active_object
    o.name = f"{s.id}_{part}"
    return s.add(part, o)


def swag(s: Skin, part: str, x0: float, x1: float, y: float, z: float, sag: float, r: float = 0.055):
    """A string of pearls hanging between two points (a parabola), on a front face."""
    n = max(4, int(abs(x1 - x0) / (r * 2.1)))
    for i in range(n + 1):
        t = i / n
        ball(s, part, r, (x0 + (x1 - x0) * t, y, z - sag * 4 * t * (1 - t)), seg=6, rings=4)


def pendant(s: Skin, x: float, y: float, z: float, scale: float = 1.0):
    """A teardrop pearl hanging from a rose-gold cap."""
    ball(s, "RoseGold", 0.04 * scale, (x, y, z), seg=6, rings=4)
    ball(s, "Bead", 0.09 * scale, (x, y, z - 0.13 * scale), scale=(1, 1, 1.35), seg=10, rings=6)


def pearl_setting(s: Skin, x: float, y: float, z: float, r: float):
    """A glowing pearl held by 8 rose-gold claws in a rose-gold collar, on a front face."""
    ring(s, "RoseGold", r + 0.06, 0.035, (x, y, z), seg=24)
    ring(s, "Bead", r + 0.15, 0.025, (x, y + 0.01, z), seg=28)
    for k in range(8):
        a = k * math.pi / 4
        s.box("RoseGold", (0.04, 0.05, 0.16), (x + math.cos(a) * (r + 0.02), y - 0.04, z + math.sin(a) * (r + 0.02)), rot_y=-a + math.pi / 2)
    ball(s, "Glow", r, (x, y - r * 0.2, z), seg=14, rings=9)


def pearl_setting_on(s: Skin, at, rot: float, u: float, v: float, z: float, r: float):
    """pearl_setting turned onto any pedestal face (faces4's at / rot)."""
    for part, rr, mn in (("RoseGold", r + 0.06, 0.035), ("Bead", r + 0.15, 0.025)):
        cx, cy, cz = at(u, v, z)
        o = c.torus(f"{s.id}_{part}", rr, mn, (cx, cy, cz), (math.pi / 2, 0, rot), major_seg=24, minor_seg=6)
        _apply_rot(o)
        s.add(part, o)
    ball(s, "Glow", r, at(u, v + r * 0.45, z), seg=14, rings=9)


def coral(s: Skin, x: float, y: float, z: float, h: float, plane: str = "x", flip: float = 1.0):
    """A branching pink coral growing up from (x, y, z). plane 'x' = branches spread along X (front relief), 'y' = along Y."""
    cone(s, "Coral", 0.06, 0.035, h, (x, y, z + h / 2), verts=8)
    for k, (zz, ang, ln) in enumerate(((0.3, 0.7, 0.45), (0.5, -0.65, 0.4), (0.68, 0.5, 0.3), (0.42, -0.2, 0.32))):
        a = ang * flip
        bz = z + h * zz
        dx, dz = math.sin(a) * ln / 2, math.cos(a) * ln / 2
        if plane == "x":
            o = cone(s, "Coral", 0.035, 0.02, ln, (x + dx, y, bz + dz), verts=6)
            o.rotation_euler = (0, a, 0)
        else:
            o = cone(s, "Coral", 0.035, 0.02, ln, (x, y + dx, bz + dz), verts=6)
            o.rotation_euler = (-a, 0, 0)
        _apply_rot(o)
        tip = (x + dx * 2, y, bz + dz * 2) if plane == "x" else (x, y + dx * 2, bz + dz * 2)
        ball(s, "Coral", 0.03, tip, seg=6, rings=4)
    ball(s, "Coral", 0.04, (x, y, z + h), seg=6, rings=4)


def mermaid_scales_x(s: Skin, x: float, y0: float, y1: float, z0: float, z1: float, r: float = 0.13):
    """Rows of overlapping half-discs (fish scales) on an end face (x = the face plane)."""
    rows = int((z1 - z0) / (r * 1.1))
    for row in range(rows):
        z = z1 - row * r * 1.1
        off = r if row % 2 else 0
        n = int((y1 - y0 - off) / (r * 2))
        for i in range(n):
            yy = y0 + off + r + i * r * 2
            disc(s, "Blush" if (i + row) % 3 else "Pearl", r, 0.03, (x, yy, z), axis="x", verts=12)


# ----- Perlas v2 -----
def perlas_mats2(s: Skin):
    perlas_mats(s)
    s.mat("AquaGlow", "6FE3E8", emission=2.6)
    s.mat("Deep", PERLAS_DEEP, roughness=0.2)
    s.mat("Garland", "FFFCFA", roughness=0.15)  # the swagged strings: the same pearl as Bead, its own object (triangle limit)
    s.mat("Coral", "EE7090", roughness=0.5)


def shelf_perlas():
    s = Skin("ShelfPerlas")
    perlas_mats2(s)
    L, D = shelf_body(s, "Deep", "RoseGold", "Deep", "Pearl", "Aqua")
    fy = -(D - 0.4) / 2
    pil = (-5.3, -1.775, 1.775, 5.3)
    for x in (-3.55, 0.0, 3.55):
        s.box("Aqua", (2.8, 0.05, 2.3), (x, fy - 0.025, 2.0))
        frame_y(s, "RoseGold", x, fy - 0.06, 2.0, 2.9, 2.4)
        frame_y(s, "AquaGlow", x, fy - 0.07, 2.0, 2.5, 2.0, t=0.035, d=0.03)
        scallop_y(s, x, fy - 0.08, 1.05, 1.9)
        pearl_setting(s, x, fy - 0.08, 1.55, 0.22)
        for dx in (-1.0, 1.0):  # little shells in the upper corners
            scallop_y(s, x + dx, fy - 0.08, 2.72, 0.55)
    for i in range(3):  # pearl garlands swagging between the pilasters, a teardrop at each low point
        x0, x1 = pil[i] + 0.25, pil[i + 1] - 0.25
        swag(s, "Garland", x0, x1, fy - 0.16, 3.32, 0.42, 0.055)
        swag(s, "Garland", x0 + 0.3, x1 - 0.3, fy - 0.15, 3.2, 0.2, 0.04)
        pendant(s, (x0 + x1) / 2, fy - 0.16, 3.32 - 0.42 - 0.05, 1.3)
    for x in pil:
        for dx in (-0.14, 0.0, 0.14):
            s.box("Pearl", (0.1, 0.1, 2.9), (x + dx, fy - 0.05, 2.02))
        for dx in (-0.07, 0.07):
            s.box("RoseGold", (0.02, 0.08, 2.8), (x + dx, fy - 0.07, 2.02))
        s.box("RoseGold", (0.6, 0.14, 0.12), (x, fy - 0.07, 0.6))
        scallop_y(s, x, fy - 0.12, 3.18, 0.6)  # a scallop capital
        ball(s, "Bead", 0.13, (x, fy - 0.14, 3.45), seg=10, rings=6)
        pendant(s, x, fy - 0.14, 3.3, 0.8)
    bead_row(s, -L / 2 + 0.1, L / 2 - 0.1, -D / 2 - 0.02, 3.6, r=0.075)
    bead_row(s, -L / 2 + 0.1, L / 2 - 0.1, -D / 2 - 0.02, 0.45, r=0.06)
    s.box("AquaGlow", (L - 0.6, 0.04, 0.06), (0, fy - 0.03, 0.53))  # underglow
    by = (D - 0.4) / 2
    for x in (-3.55, 0.0, 3.55):
        frame_y(s, "RoseGold", x, by + 0.03, 2.0, 2.9, 2.3)
    bead_row(s, -L / 2 + 0.1, L / 2 - 0.1, D / 2 + 0.02, 3.6, r=0.075)
    s.box("AquaGlow", (L - 0.6, 0.04, 0.06), (0, by + 0.03, 0.53))
    for sg in (-1, 1):
        xf = sg * (L - 0.4) / 2
        s.box("Aqua", (0.05, 2.6, 2.3), (xf + sg * 0.025, 0, 2.0))
        frame_x(s, "RoseGold", xf + sg * 0.06, 0, 2.0, 2.7, 2.4)
        mermaid_scales_x(s, xf + sg * 0.07, -1.15, 1.15, 0.95, 3.0)
        scallop_y(s, xf + sg * 0.1, 0, 1.25, 1.9, rot_z=-sg * math.pi / 2)
        ball(s, "Glow", 0.2, (xf + sg * 0.12, 0, 1.45), seg=14, rings=9)
        for yy in (-1.5, 1.5):
            coral(s, xf + sg * 0.12, yy * 0.75, 0.55, 1.1, plane="y", flip=sg * (1 if yy > 0 else -1))
        s.box("AquaGlow", (0.04, D - 0.6, 0.06), (xf + sg * 0.03, 0, 0.53))
    return s.build()


def pedestal_perlas():
    s = Skin("PedestalPerlas")
    perlas_mats2(s)
    pedestal_body(s, "Deep", "RoseGold", "Deep", "Pearl", "Aqua")

    def face(at, rot):
        for u in (-0.75, -0.45, -0.15, 0.15, 0.45, 0.75):
            s.box("Pearl", (0.14, 0.08, 2.7), at(u, 1.13, 2.05), rot_z=rot)
        for u in (-0.6, -0.3, 0.0, 0.3, 0.6):
            s.box("RoseGold", (0.025, 0.05, 2.6), at(u, 1.12, 2.05), rot_z=rot)
        cx, cy, cz = at(0, 1.42, 3.62)
        scallop_y(s, cx, cy, cz, 0.95, rot_z=rot)
        pearl_setting_on(s, at, rot, 0, 1.2, 2.2, 0.19)
        n = 16  # a garland across the face, a teardrop in the middle
        for i in range(n + 1):
            t = i / n
            ball(s, "Bead", 0.045, at(-0.95 + 1.9 * t, 1.2, 3.35 - 0.3 * 4 * t * (1 - t)), seg=8, rings=5)
        px, py, pz = at(0, 1.2, 3.0)
        pendant(s, px, py, pz, 1.1)
        gx, gy, gz = at(0, 1.13, 0.68)
        s.box("AquaGlow", (2.0, 0.04, 0.06), (gx, gy, gz), rot_z=rot)
    faces4(face)
    for z in (3.47, 0.78):
        n = 56
        for i in range(n):
            a = i * 2 * math.pi / n
            ca, sa = math.cos(a), math.sin(a)
            ball(s, "Bead", 0.065, (math.copysign(abs(ca) ** 0.35, ca) * 1.24, math.copysign(abs(sa) ** 0.35, sa) * 1.24, z), seg=8, rings=5)
    for cx in (-1.22, 1.22):
        for cy in (-1.22, 1.22):
            coral(s, cx, cy, 0.6, 0.85, plane="x", flip=1 if cx * cy > 0 else -1)
    return s.build()


def cashier_perlas():
    s = Skin("CashierPerlas")
    perlas_mats2(s)
    s.mat("Glass", "E8F4F8", roughness=0.05)
    y_f, yb = counter_shell(s, "Pearl", "Deep", "Deep", "RoseGold")
    pil = (-3.8, -1.275, 1.275, 3.8)
    for x in (-2.55, 0.0, 2.55):
        s.box("Aqua", (2.1, 0.05, 1.8), (x, y_f - 0.025, 1.45))
        frame_y(s, "RoseGold", x, y_f - 0.06, 1.45, 2.2, 1.9)
        frame_y(s, "AquaGlow", x, y_f - 0.07, 1.45, 1.86, 1.56, t=0.03, d=0.03)
        scallop_y(s, x, y_f - 0.08, 0.72, 1.5)
        pearl_setting(s, x, y_f - 0.08, 1.15, 0.18)
    for i in range(3):
        x0, x1 = pil[i] + 0.2, pil[i + 1] - 0.2
        swag(s, "Garland", x0, x1, y_f - 0.15, 2.5, 0.32, 0.05)
        pendant(s, (x0 + x1) / 2, y_f - 0.15, 2.5 - 0.32 - 0.05, 1.15)
    for x in pil:
        for dx in (-0.09, 0.09):
            s.box("Pearl", (0.1, 0.1, 2.3), (x + dx, y_f - 0.05, 1.6))
        s.box("RoseGold", (0.42, 0.14, 0.1), (x, y_f - 0.07, 2.72))
        ball(s, "Bead", 0.1, (x, y_f - 0.13, 2.58), seg=10, rings=6)
    bead_row(s, -CW / 2 + 0.1, CW / 2 - 0.1, -CD / 2 - 0.02, 2.62, r=0.07)
    s.box("AquaGlow", (CW - 0.5, 0.04, 0.06), (0, y_f - 0.03, 0.42))
    for sg in (-1, 1):
        coral(s, sg * (CW / 2 + 0.02), -0.4, 0.3, 1.3, plane="y", flip=sg)
        coral(s, sg * (CW / 2 + 0.02), 0.5, 0.3, 1.0, plane="y", flip=-sg)
    for x in (-3.0, -2.4, 2.4, 3.0):  # owner bays: pearl jars
        disc(s, "Glass", 0.2, 0.5, (x, yb, 1.85), axis="z")
        for k in range(3):
            ball(s, "Bead", 0.07, (x - 0.06 + k * 0.06, yb, 1.68 + k * 0.08), seg=8, rings=5)
    top, rx = CH, -2.3
    s.box("Blush", (1.8, 1.3, 0.32), (rx, 0.15, top + 0.16))
    s.box("RoseGold", (1.86, 1.36, 0.06), (rx, 0.15, top + 0.34))
    s.box("Pearl", (1.7, 1.0, 0.4), (rx, 0.0, top + 0.57))
    s.box("RoseGold", (1.3, 0.5, 0.06), (rx, 0.55, top + 0.8))
    for r in range(2):
        for k in range(4):
            ball(s, "Bead", 0.08, (rx - 0.45 + k * 0.3, 0.45 + r * 0.22, top + 0.86), seg=8, rings=5)
    s.box("RoseGold", (0.8, 0.14, 0.3), (rx, -0.55, top + 0.95))
    s.box("AquaGlow", (0.62, 0.03, 0.16), (rx, -0.63, top + 0.95))
    bead_row(s, rx - 0.85, rx + 0.85, -0.52, top + 0.38, r=0.045)
    # the giant clam, rose-gold lips, a big glowing pearl on a pearl bed
    cx = 1.0
    ball(s, "Blush", 0.75, (cx, 0.1, top + 0.14), scale=(1, 1, 0.3), seg=16, rings=8)
    ring(s, "RoseGold", 0.74, 0.04, (cx, 0.1, top + 0.2), axis="z", seg=28)
    lid = ball(s, "Pearl", 0.75, (cx, 0.52, top + 0.62), scale=(1, 0.3, 1), seg=16, rings=8)
    lid.rotation_euler = (-0.5, 0, 0)
    _apply_rot(lid)
    for k in range(9):
        a = math.radians(20) + math.radians(140) * k / 8
        o = s.box("RoseGold", (0.03, 0.03, 0.62), (cx + math.cos(a) * 0.33, 0.44, top + 0.5 + math.sin(a) * 0.33))
        o.rotation_euler = (-0.5, math.pi / 2 - a, 0)
        _apply_rot(o)
    ball(s, "Glow", 0.26, (cx, 0.05, top + 0.42), seg=16, rings=10)
    for k in range(8):
        a = k * math.pi / 4
        ball(s, "Bead", 0.06, (cx + math.cos(a) * 0.42, 0.05 + math.sin(a) * 0.32, top + 0.27), seg=8, rings=5)
    # a three-tier pearl stand
    px = 2.9
    s.box("RoseGold", (0.05, 0.05, 1.0), (px, 0.2, top + 0.5))
    for i, (zz, rr) in enumerate(((0.12, 0.38), (0.5, 0.28), (0.86, 0.18))):
        disc(s, "RoseGold", rr, 0.04, (px, 0.2, top + zz), axis="z", verts=20)
        n = 6 + (2 - i) * 3
        for k in range(n):
            a = k * 2 * math.pi / n
            ball(s, "Bead", 0.055, (px + math.cos(a) * (rr - 0.07), 0.2 + math.sin(a) * (rr - 0.07), top + zz + 0.07), seg=8, rings=5)
    ball(s, "Glow", 0.1, (px, 0.2, top + 1.05), seg=12, rings=8)
    return s.build()


# ----- Bakunawa v2 -----
def bakunawa_mats2(s: Skin):
    bakunawa_mats(s)
    s.mat("Bone", "F2E6CC", roughness=0.4)
    # same gold, split into more objects so no single mesh passes Roblox's 20k-triangle limit
    s.mat("Fret", BGOLD, metallic=0.95, roughness=0.2)
    s.mat("Serpent", BGOLD, metallic=0.95, roughness=0.2)


def key_fret(s: Skin, x0: float, x1: float, y: float, z: float, h: float = 0.22, part: str = "Fret"):
    """A gold Greek-key / Chinese fret band on a front face, between x0 and x1, centred at height z."""
    t = 0.035
    s.box(part, (x1 - x0, 0.03, t), (0.5 * (x0 + x1), y, z - h / 2))
    s.box(part, (x1 - x0, 0.03, t), (0.5 * (x0 + x1), y, z + h / 2))
    u = h * 1.15
    n = int((x1 - x0) / u)
    x = x0 + ((x1 - x0) - n * u) / 2
    b, hh = z - h / 2 + t, h - 2 * t
    for _ in range(n):
        s.box(part, (t, 0.03, hh), (x + t / 2, y, b + hh / 2))
        s.box(part, (u * 0.7, 0.03, t), (x + u * 0.35, y, b + hh - t / 2))
        s.box(part, (t, 0.03, hh * 0.62), (x + u * 0.7 - t / 2, y, b + hh - hh * 0.31))
        s.box(part, (u * 0.35, 0.03, t), (x + u * 0.525, y, b + hh * 0.38))
        s.box(part, (t, 0.03, hh * 0.3), (x + u * 0.35, y, b + hh * 0.53))
        x += u


def cloud_scroll(s: Skin, x: float, y: float, z: float, r: float, d: float = 1.0):
    """A gold ruyi cloud: a big curl, a small curl and a trailing tail, on a front face."""
    ring(s, "Gold", r, 0.028, (x, y, z), seg=18)
    ring(s, "Gold", r * 0.45, 0.025, (x, y, z), seg=12)
    ring(s, "Gold", r * 0.6, 0.026, (x + d * r * 1.45, y, z - r * 0.25), seg=14)
    s.box("Gold", (r * 2.2, 0.03, 0.035), (x + d * r * 0.4, y, z - r * 0.95))


def tassel(s: Skin, x: float, y: float, ztop: float, ln: float = 0.6):
    ball(s, "Gold", 0.065, (x, y, ztop - 0.06), seg=8, rings=5)
    cone(s, "Gold", 0.05, 0.035, 0.08, (x, y, ztop - 0.16), verts=8)
    cone(s, "Red", 0.03, 0.09, ln, (x, y, ztop - 0.2 - ln / 2), verts=10)
    s.box("Gold", (0.13, 0.13, 0.04), (x, y, ztop - 0.27))


def dragon_head(s: Skin, x: float, y: float, z: float, d: float, size: float = 1.0):
    """A gold dragon head on a front face pointing along +X (d = 1) or -X (d = -1), jaws open, glowing eyes and mouth."""
    k = size
    ball(s, "Serpent", 0.2 * k, (x, y, z), scale=(1.45, 0.9, 0.9), seg=12, rings=8)  # skull
    o = ball(s, "Serpent", 0.13 * k, (x + d * 0.34 * k, y, z + 0.05 * k), scale=(1.9, 0.8, 0.55), seg=10, rings=6)  # upper jaw
    o.rotation_euler = (0, -d * 0.28, 0)
    _apply_rot(o)
    o = ball(s, "Serpent", 0.11 * k, (x + d * 0.3 * k, y, z - 0.13 * k), scale=(1.8, 0.7, 0.45), seg=10, rings=6)  # lower jaw, dropped
    o.rotation_euler = (0, d * 0.42, 0)
    _apply_rot(o)
    ball(s, "Glow", 0.07 * k, (x + d * 0.28 * k, y - 0.02, z - 0.04 * k), seg=8, rings=5)  # the fire in its mouth
    for dz, ox in ((-0.02, 0.44), (-0.09, 0.38)):  # fangs
        s.box("Bone", (0.03 * k, 0.03, 0.09 * k), (x + d * ox * k, y - 0.05, z + dz * k))
    ball(s, "Glow", 0.05 * k, (x + d * 0.14 * k, y - 0.16 * k, z + 0.09 * k), seg=8, rings=5)  # eye (toward the viewer)
    ball(s, "Red", 0.03 * k, (x + d * 0.5 * k, y - 0.06, z + 0.09 * k), seg=6, rings=4)  # nostril knob
    for ln, a, oz in ((0.48, 0.75, 0.2), (0.36, 1.0, 0.14)):  # horns sweeping back
        s.box("Serpent", (0.05 * k, 0.05, ln * k), (x - d * 0.12 * k, y + 0.02, z + oz * k + ln * k * 0.35), rot_y=d * a)
    for a in (1.2, 1.6, 2.0, 2.4):  # crimson mane
        s.box("Red", (0.035 * k, 0.04, 0.32 * k), (x - d * 0.22 * k, y + 0.03, z), rot_y=d * a)
    for dz, a in ((0.0, 1.85), (-0.06, 2.1)):  # whiskers trailing back from the snout
        s.box("Serpent", (0.018, 0.02, 0.5 * k), (x + d * 0.3 * k, y - 0.09, z + dz * k - 0.12 * k), rot_y=-d * a)


def serpent_body(s: Skin, pts, rmax: float, rmin: float = 0.05):
    """A tapering gold body through a list of points (tail first), a crimson spine fin every few beads, scale rings."""
    n = len(pts)
    for i, p in enumerate(pts):
        k = i / (n - 1)
        r = rmin + (rmax - rmin) * min(1.0, k * 1.8)
        ball(s, "Serpent", r, p, seg=6, rings=4)
        if i % 4 == 2 and 0.08 < k < 0.95:
            s.box("Red", (0.045, 0.04, r * 1.5), (p[0], p[1] + 0.02, p[2] + r * 1.05))


def twin_serpents_y(s: Skin, x_end: float, x_head: float, y: float, zc: float, amp: float, waves: float, rmax: float, size: float = 1.0):
    """Two serpents winding in from both ends of a front face to bite the moon in the middle (heads at ±x_head)."""
    for sg in (-1, 1):
        pts = []
        n = int(abs(x_end - x_head) / 0.07)
        for i in range(n + 1):
            t = i / n
            x = sg * (x_end + (x_head - x_end) * t)
            flat = 1 - t ** 3  # the wave settles so the head lines up with the moon
            z = zc + amp * math.sin(t * waves * 2 * math.pi) * flat
            r = 0.05 + (rmax - 0.05) * min(1.0, t * 1.8)
            pts.append((x, y - r * 0.8, z))
        serpent_body(s, pts, rmax)
        dragon_head(s, sg * (x_head - 0.05 * size), y - rmax * 0.8, zc, -sg, size)


def eclipse_big_y(s: Skin, x: float, y: float, z: float, r: float):
    """The devoured moon: eclipse_y plus a neon corona ring, 16 alternating rays and a beaded gold rim."""
    eclipse_y(s, x, y, z, r)
    ring(s, "Glow", r * 1.08, 0.035, (x, y - 0.02, z), seg=28)
    ring(s, "Gold", r * 1.55, 0.03, (x, y, z), seg=32)
    for k in range(16):
        a = k * math.pi / 8 + math.pi / 16
        ln = r * (0.3 if k % 2 else 0.18)
        s.box("Gold", (0.04, 0.03, ln), (x + math.cos(a) * r * 1.3, y, z + math.sin(a) * r * 1.3), rot_y=-a + math.pi / 2)
    for k in range(24):
        a = k * math.pi / 12
        ball(s, "Gold", 0.035, (x + math.cos(a) * r * 1.55, y - 0.03, z + math.sin(a) * r * 1.55), seg=6, rings=4)


def shelf_bakunawa():
    s = Skin("ShelfBakunawa")
    bakunawa_mats2(s)
    L, D = shelf_body(s, "Lacquer", "Gold", "Lacquer", "Lacquer", "Red")
    fy = -(D - 0.4) / 2
    for x in (-3.55, 3.55):
        s.box("Red", (2.8, 0.05, 2.3), (x, fy - 0.025, 1.95))
        frame_y(s, "Gold", x, fy - 0.06, 1.95, 2.9, 2.4)
        scales_y(s, x - 1.25, x + 1.25, fy - 0.07, 1.2, 2.75)
        key_fret(s, x - 1.3, x + 1.3, fy - 0.07, 2.92, 0.2)
        key_fret(s, x - 1.3, x + 1.3, fy - 0.07, 0.98, 0.2)
    s.box("Lacquer", (2.8, 0.05, 2.3), (0, fy - 0.025, 1.95))
    frame_y(s, "Gold", 0, fy - 0.06, 1.95, 2.9, 2.4)
    eclipse_big_y(s, 0, fy - 0.09, 1.95, 0.62)
    for dx in (-1.0, 1.0):
        cloud_scroll(s, dx * 0.95 - 0.15 * dx, fy - 0.08, 2.88, 0.12, -dx)
        cloud_scroll(s, dx * 0.95 - 0.15 * dx, fy - 0.08, 1.0, 0.12, -dx)
    twin_serpents_y(s, 5.0, 0.95, fy - 0.03, 2.0, 0.55, 1.5, 0.15)
    for x in (-5.3, -1.775, 1.775, 5.3):
        s.box("Lacquer", (0.46, 0.1, 2.9), (x, fy - 0.05, 2.02))
        s.box("Gold", (0.07, 0.12, 2.6), (x, fy - 0.08, 2.02))
        s.box("Gold", (0.6, 0.14, 0.12), (x, fy - 0.07, 3.45))
        s.box("Gold", (0.6, 0.14, 0.12), (x, fy - 0.07, 0.6))
        tassel(s, x, fy - 0.17, 3.4, 0.55)
    s.box("Glow", (L - 0.6, 0.04, 0.06), (0, fy - 0.03, 0.53))  # crimson underglow
    key_fret(s, -L / 2 + 0.2, L / 2 - 0.2, -D / 2 - 0.02, 3.92, 0.24)  # fret along the top slab edge
    by = (D - 0.4) / 2
    for x in (-3.55, 0.0, 3.55):
        frame_y(s, "Gold", x, by + 0.03, 2.0, 2.9, 2.3)
    key_fret(s, -L / 2 + 0.2, L / 2 - 0.2, D / 2 + 0.02, 3.92, 0.24)
    s.box("Glow", (L - 0.6, 0.04, 0.06), (0, by + 0.03, 0.53))
    for sg in (-1, 1):
        xf = sg * (L - 0.4) / 2
        s.box("Red", (0.05, 2.6, 2.3), (xf + sg * 0.025, 0, 1.95))
        frame_x(s, "Gold", xf + sg * 0.06, 0, 1.95, 2.7, 2.4)
        ring(s, "Gold", 0.62, 0.05, (xf + sg * 0.1, 0, 1.95), axis="x", seg=28)
        ring(s, "Glow", 0.55, 0.035, (xf + sg * 0.09, 0, 1.95), axis="x", seg=28)
        disc(s, "Moon", 0.48, 0.04, (xf + sg * 0.08, 0, 1.95), axis="x")
        disc(s, "Lacquer", 0.46, 0.05, (xf + sg * 0.1, 0.18, 2.0), axis="x")
        for k in range(12):
            a = k * math.pi / 6
            s.box("Gold", (0.03, 0.04, 0.2), (xf + sg * 0.1, math.cos(a) * 0.82, 1.95 + math.sin(a) * 0.82), rot_x=a - math.pi / 2)
        s.box("Glow", (0.04, D - 0.6, 0.06), (xf + sg * 0.03, 0, 0.53))
        for yy in (-1.0, 1.0):
            tassel(s, xf + sg * 0.12, yy * 1.35, 3.4, 0.5)
    return s.build()


def pedestal_bakunawa():
    s = Skin("PedestalBakunawa")
    bakunawa_mats2(s)
    pedestal_body(s, "Lacquer", "Gold", "Lacquer", "Lacquer", "Red")

    def face(at, rot):
        s.box("Red", (1.6, 0.05, 2.3), at(0, 1.12, 2.05), rot_z=rot)
        for part, r, v, du, dz, depth in (("Glow", 0.44, 1.15, 0, 0, 0.03), ("Moon", 0.36, 1.16, 0, 0, 0.03), ("Lacquer", 0.35, 1.18, 0.13, 0.04, 0.03)):
            bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=r, depth=depth, location=at(du, v, 2.3 + dz))
            g = bpy.context.active_object
            g.rotation_euler = (math.pi / 2, 0, rot)
            _apply_rot(g)
            s.add(part, g)
        cx, cy, cz = at(0, 1.17, 2.3)
        o = c.torus(f"{s.id}_Gold", 0.48, 0.045, (cx, cy, cz), (math.pi / 2, 0, rot), major_seg=24, minor_seg=6)
        _apply_rot(o)
        s.add("Gold", o)
        for k in range(12):
            a = k * math.pi / 6
            bx, by_, bz = at(math.cos(a) * 0.62, 1.15, 2.3 + math.sin(a) * 0.62)
            o = s.box("Gold", (0.03, 0.03, 0.14), (bx, by_, bz))
            o.rotation_euler = (0, -a + math.pi / 2, rot)
            _apply_rot(o)
        for zz in (3.1, 1.0):  # fret strips (plain gold bars: the full fret is too fine at this size)
            for dz in (-0.06, 0.06):
                s.box("Gold", (1.5, 0.04, 0.03), at(0, 1.15, zz + dz), rot_z=rot)
            for u in (-0.6, -0.3, 0.0, 0.3, 0.6):
                s.box("Gold", (0.03, 0.04, 0.12), at(u, 1.15, zz), rot_z=rot)
        gx, gy, gz = at(0, 1.13, 0.68)
        s.box("Glow", (2.0, 0.04, 0.06), (gx, gy, gz), rot_z=rot)
    faces4(face)

    def sq(a, R):
        ca, sa = math.cos(a), math.sin(a)
        return math.copysign(abs(ca) ** 0.5, ca) * R, math.copysign(abs(sa) ** 0.5, sa) * R

    a_end = -math.pi / 2 + 4 * math.pi
    a0 = a_end - 4.25 * math.pi
    n = 210
    pts = []
    for i in range(n):
        t = i / (n - 1)
        a = a0 + (a_end - a0) * t
        r = 0.05 + 0.1 * min(1.0, t * 1.8)
        px, py = sq(a, 1.3 + r * 0.5)
        pts.append((px, py, 0.75 + t * 2.55))
    serpent_body(s, pts, 0.15)
    hx, hy, hz = pts[-1]
    dragon_head(s, hx + 0.25, hy + 0.14, hz, 1, 0.85)
    for cx in (-1.25, 1.25):
        for cy in (-1.25, 1.25):
            s.box("Gold", (0.1, 0.1, 2.9), (cx * 0.88, cy * 0.88, 2.05))
            tassel(s, cx, cy, 3.56, 0.5)
    return s.build()


def cashier_bakunawa():
    s = Skin("CashierBakunawa")
    bakunawa_mats2(s)
    y_f, yb = counter_shell(s, "Lacquer", "Lacquer", "Red", "Gold")
    for x in (-2.55, 2.55):
        s.box("Red", (2.1, 0.05, 1.8), (x, y_f - 0.025, 1.4))
        frame_y(s, "Gold", x, y_f - 0.06, 1.4, 2.2, 1.9)
        scales_y(s, x - 0.9, x + 0.9, y_f - 0.07, 0.75, 2.0, size=0.2)
        key_fret(s, x - 1.0, x + 1.0, y_f - 0.07, 2.18, 0.17)
        key_fret(s, x - 1.0, x + 1.0, y_f - 0.07, 0.62, 0.17)
    s.box("Lacquer", (2.1, 0.05, 1.8), (0, y_f - 0.025, 1.4))
    frame_y(s, "Gold", 0, y_f - 0.06, 1.4, 2.2, 1.9)
    eclipse_big_y(s, 0, y_f - 0.09, 1.4, 0.45)
    twin_serpents_y(s, 3.7, 0.75, y_f - 0.03, 1.4, 0.45, 1.25, 0.13, 0.8)
    for x in (-3.8, -1.275, 1.275, 3.8):
        s.box("Lacquer", (0.3, 0.1, 2.3), (x, y_f - 0.05, 1.6))
        s.box("Gold", (0.06, 0.12, 2.0), (x, y_f - 0.08, 1.6))
        tassel(s, x, y_f - 0.15, 2.72, 0.45)
    s.box("Glow", (CW - 0.5, 0.04, 0.06), (0, y_f - 0.03, 0.42))
    key_fret(s, -CW / 2, CW / 2, -CD / 2 - 0.12, CH - 0.14, 0.2)
    for x in (-3.0, -2.5):
        for k in range(3):
            s.box("Gold", (0.4, 0.22, 0.12), (x, yb, 1.66 + k * 0.13))
    for x in (2.2, 3.0):
        s.box("Red", (0.6, 0.6, 0.45), (x, yb, 0.62))
        s.box("Gold", (0.64, 0.64, 0.05), (x, yb, 0.8))
    top, rx = CH, -2.3
    s.box("Lacquer", (1.8, 1.3, 0.32), (rx, 0.15, top + 0.16))
    s.box("Gold", (1.86, 1.36, 0.06), (rx, 0.15, top + 0.34))
    s.box("Red", (1.7, 1.0, 0.4), (rx, 0.0, top + 0.57))
    scales_y(s, rx - 0.75, rx + 0.75, -0.52, top + 0.4, top + 0.74, size=0.16)
    s.box("Gold", (1.3, 0.5, 0.06), (rx, 0.55, top + 0.8))
    s.box("Gold", (0.8, 0.14, 0.3), (rx, -0.55, top + 0.95))
    s.box("Glow", (0.62, 0.03, 0.16), (rx, -0.63, top + 0.95))
    # the eclipse gong: a gold frame (two posts, a curved top beam), the moon hanging in it
    gx = 1.6
    s.box("Lacquer", (1.5, 0.45, 0.12), (gx, 0.25, top + 0.06))
    for dx in (-0.62, 0.62):
        s.box("Gold", (0.08, 0.08, 1.45), (gx + dx, 0.25, top + 0.78))
        ball(s, "Gold", 0.07, (gx + dx, 0.25, top + 1.55), seg=8, rings=5)
    s.box("Gold", (1.5, 0.1, 0.08), (gx, 0.25, top + 1.45))
    for dx in (-0.2, 0.2):
        s.box("Gold", (0.02, 0.02, 0.18), (gx + dx, 0.25, top + 1.33))
    eclipse_big_y(s, gx, 0.2, top + 0.82, 0.3)
    dragon_head(s, gx - 0.75, 0.2, top + 1.6, -1, 0.5)
    dragon_head(s, gx + 0.75, 0.2, top + 1.6, 1, 0.5)
    disc(s, "Gold", 0.26, 0.16, (0.0, 0.0, top + 0.08), axis="z")
    disc(s, "Glow", 0.2, 0.02, (0.0, 0.0, top + 0.17), axis="z")
    for k in range(3):
        s.box("Gold", (0.03, 0.03, 0.4), (-0.06 + k * 0.06, 0.0, top + 0.36))
    return s.build()


# ===== RARE / EPIC shared shapes (2026-12-04) =====
# Painted templates (Studio attribute Paint = true): SkinModelController.paint recolours Body / Frame / Top / Trim (and Glow
# with look.light) from each skin's look, so ONE shape serves every skin of that rarity: Rare = Brass Trim, Marble, Narra,
# Insider's Plinth; Epic = Teal Cabinet, Velvet Top, Capiz Pearl. Other parts (Brass, Glass, Dark, register props) keep
# their colours. Default colours here are only the Blender preview.

def tier_mats(s: Skin):
    s.mat("Body", "785032", roughness=0.6)
    s.mat("Frame", "4E3420", roughness=0.65)
    s.mat("Top", "4E3420", roughness=0.5)
    s.mat("Trim", "D6A846", metallic=0.8, roughness=0.35)


def pull(s: Skin, x: float, y: float, z: float, w: float = 0.5):
    """A drawer pull: two posts and a bar, standing off a front face at y (front = -Y)."""
    for dx in (-w / 2, w / 2):
        s.box("Trim", (0.06, 0.08, 0.06), (x + dx, y - 0.04, z))
    s.box("Trim", (w + 0.06, 0.05, 0.06), (x, y - 0.1, z))


def shelf_rare():
    s = Skin("ShelfRare")
    tier_mats(s)
    L, D = 11.2, 4.2
    s.box("Frame", (L, D, 0.4), (0, 0, 0.2))
    s.box("Body", (L - 0.3, D - 0.3, 3.3), (0, 0, 0.4 + 3.3 / 2))
    s.box("Trim", (L - 0.2, D - 0.2, 0.08), (0, 0, 3.66))  # thin rail under the top
    s.box("Top", (L, D, 0.5), (0, 0, 3.7 + 0.5 / 2))
    plane = (D - 0.3) / 2
    for sy in (-1, 1):
        for x in (-3.6, 0.0, 3.6):  # three framed drawer fronts with a pull each
            s.box("Frame", (3.2, 0.05, 2.7), (x, sy * (plane + 0.025), 2.0))
            s.box("Body", (2.9, 0.08, 2.4), (x, sy * (plane + 0.04), 2.0))
            if sy < 0:
                pull(s, x, -(plane + 0.08), 2.75)
            else:
                py = plane + 0.08
                for dx in (-0.25, 0.25):
                    s.box("Trim", (0.06, 0.08, 0.06), (x + dx, py + 0.04, 2.75))
                s.box("Trim", (0.56, 0.05, 0.06), (x, py + 0.1, 2.75))
    for sx in (-1, 1):  # end panels
        s.box("Frame", (0.05, 3.2, 2.7), (sx * ((L - 0.3) / 2 + 0.025), 0, 2.0))
        s.box("Body", (0.08, 2.9, 2.4), (sx * ((L - 0.3) / 2 + 0.04), 0, 2.0))
        for sy in (-1, 1):  # brass corner caps, top and bottom
            for z in (0.5, 3.5):
                s.box("Trim", (0.3, 0.3, 0.26), (sx * (L / 2 - 0.12), sy * (D / 2 - 0.12), z))
    return s.build()


def pedestal_rare():
    s = Skin("PedestalRare")
    tier_mats(s)
    W = 2.8
    s.box("Frame", (W, W, 0.3), (0, 0, 0.15))
    s.box("Frame", (2.5, 2.5, 0.25), (0, 0, 0.3 + 0.125))
    s.box("Trim", (2.24, 2.24, 0.08), (0, 0, 0.59))
    s.box("Body", (2.1, 2.1, 2.75), (0, 0, 0.63 + 2.75 / 2))
    s.box("Trim", (2.24, 2.24, 0.08), (0, 0, 3.42))
    s.box("Top", (2.5, 2.5, 0.2), (0, 0, 3.46 + 0.1))
    s.box("Top", (W, W, 0.54), (0, 0, 3.66 + 0.54 / 2))
    for k in range(4):  # a recessed panel on every face
        ang = k * math.pi / 2
        ca, sa = math.cos(ang), math.sin(ang)
        s.box("Frame", (1.5, 0.04, 2.1), (1.07 * sa, -1.07 * ca, 2.0), rot_z=ang)
    return s.build()


def cashier_rare():
    s = Skin("CashierRare")
    tier_mats(s)
    s.mat("Dark", "23252A", roughness=0.5)
    s.mat("Grey", "9AA0A6", metallic=0.5, roughness=0.4)
    s.mat("Screen", "2B3D2B", roughness=0.2)
    s.mat("Paper", "C8A878", roughness=0.9)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Bell", "C9A227", metallic=0.9, roughness=0.3)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    y_f, yb = counter_shell(s, "Top", "Frame", "Frame", "Trim")
    for x in (-2.55, 0.0, 2.55):  # three framed drawer fronts with pulls
        s.box("Frame", (2.3, 0.05, 2.2), (x, y_f - 0.025, 1.5))
        s.box("Body", (2.05, 0.08, 1.95), (x, y_f - 0.04, 1.5))
        pull(s, x, y_f - 0.08, 2.2)
    for sx in (-1, 1):
        xf = sx * (CW / 2 - 0.1)
        s.box("Body", (0.08, 1.7, 1.9), (xf + sx * 0.04, 0, 1.5))
        for z in (0.45, 2.65):
            s.box("Trim", (0.24, 0.24, 0.24), (sx * (CW / 2 - 0.06), -CD / 2 + 0.06, z))
    for x in (-3.15, -2.15, 2.05, 3.05):
        s.box("Paper", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Grey", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Dark", "trim": "Grey", "body": "Dark", "deck": "Grey", "keys": "Receipt", "pole": "Grey",
                     "frame": "Dark", "screen": "Screen", "drawer": "Dark", "tray": "Trim", "inset": "Dark",
                     "bellbase": "Dark", "bell": "Bell", "bill": "Bill", "collar": "Grey"})
    return s.build()


def epic_mats(s: Skin):
    s.mat("Body", "1F7A7A", roughness=0.4)
    s.mat("Frame", "155454", roughness=0.5)
    s.mat("Top", "155454", roughness=0.4)
    s.mat("Trim", "F0E8D6", roughness=0.5)
    s.mat("Brass", "D6A846", metallic=0.9, roughness=0.3)
    s.mat("Glow", "FFE6B0", emission=3.0)
    s.mat("Glass", "D8E8EE", roughness=0.05)
    s.mat("Dark", "1E1A18", roughness=0.7)


def glass_window(s: Skin, x: float, y_face: float, zc: float, w: float, h: float):
    """A glass-front display niche on a front face (-Y): Trim frame, dark back, glowing top strip, glass, brass sill."""
    s.box("Trim", (w + 0.24, 0.06, h + 0.24), (x, y_face - 0.03, zc))
    s.box("Dark", (w, 0.04, h), (x, y_face - 0.07, zc))
    s.box("Glow", (w - 0.1, 0.05, 0.06), (x, y_face - 0.1, zc + h / 2 - 0.08))
    s.box("Glass", (w, 0.03, h), (x, y_face - 0.13, zc))
    s.box("Brass", (w + 0.3, 0.12, 0.07), (x, y_face - 0.1, zc - h / 2 - 0.1))


def shelf_epic():
    s = Skin("ShelfEpic")
    epic_mats(s)
    L, D = 11.2, 4.2
    s.box("Frame", (L, D, 0.42), (0, 0, 0.21))
    s.box("Brass", (L - 0.1, D - 0.1, 0.06), (0, 0, 0.45))
    s.box("Body", (L - 0.3, D - 0.3, 3.18), (0, 0, 0.48 + 3.18 / 2))
    s.box("Glow", (L - 0.25, D - 0.25, 0.06), (0, 0, 3.69))
    s.box("Top", (L, D, 0.48), (0, 0, 3.72 + 0.48 / 2))
    plane = (D - 0.3) / 2
    for sy in (-1, 1):
        if sy < 0:
            glass_window(s, 0.0, -plane, 2.05, 3.0, 2.2)
            xs = (-3.75, 3.75)
        else:
            xs = (-3.75, 0.0, 3.75)
        for x in xs:  # cream framed raised panels
            s.box("Trim", (2.9, 0.05, 2.5), (x, sy * (plane + 0.025), 2.05))
            s.box("Body", (2.6, 0.08, 2.2), (x, sy * (plane + 0.04), 2.05))
            s.box("Trim", (1.6, 0.1, 0.06), (x, sy * (plane + 0.06), 2.05))
    for sx in (-1, 1):
        s.box("Trim", (0.05, 3.2, 2.5), (sx * ((L - 0.3) / 2 + 0.025), 0, 2.05))
        s.box("Body", (0.08, 2.9, 2.2), (sx * ((L - 0.3) / 2 + 0.04), 0, 2.05))
        for sy in (-1, 1):  # cream corner pilasters with brass caps
            cx, cy = sx * (L / 2 - 0.15), sy * (D / 2 - 0.15)
            s.box("Trim", (0.34, 0.34, 3.1), (cx, cy, 2.05))
            s.box("Brass", (0.42, 0.42, 0.1), (cx, cy, 3.6))
            s.box("Brass", (0.42, 0.42, 0.1), (cx, cy, 0.53))
    return s.build()


def pedestal_epic():
    s = Skin("PedestalEpic")
    epic_mats(s)
    W = 2.8
    s.box("Frame", (W, W, 0.32), (0, 0, 0.16))
    s.box("Brass", (2.56, 2.56, 0.08), (0, 0, 0.36))
    s.box("Body", (2.2, 2.2, 2.9), (0, 0, 0.4 + 2.9 / 2))
    for cx in (-1.1, 1.1):
        for cy in (-1.1, 1.1):
            s.box("Trim", (0.16, 0.16, 2.9), (cx, cy, 0.4 + 2.9 / 2))
    s.box("Brass", (2.36, 2.36, 0.1), (0, 0, 3.35))
    s.box("Glow", (2.46, 2.46, 0.06), (0, 0, 3.43))
    s.box("Frame", (W, W, 0.5), (0, 0, 3.46 + 0.25))  # 3.46 .. 3.96
    # the cushion (Trim = the velvet colour) sits in a brass rim; its top is exactly 4.2
    s.box("Brass", (2.5, 2.5, 0.08), (0, 0, 4.0))
    s.box("Trim", (2.3, 2.3, 0.2), (0, 0, 4.1))
    for k in range(4):  # rope trim round the cushion + a brass diamond on each face of the column
        ang = k * math.pi / 2
        ca, sa = math.cos(ang), math.sin(ang)
        s.box("Trim", (2.5, 0.06, 0.08), (1.25 * sa, -1.25 * ca, 3.92), rot_z=ang)
        s.box("Brass", (0.36, 0.04, 0.36), (1.12 * sa, -1.12 * ca, 2.0), rot_z=ang)
    return s.build()


def cashier_epic():
    s = Skin("CashierEpic")
    epic_mats(s)
    s.mat("Paper", "C8A878", roughness=0.9)
    s.mat("Bill", "6BAF6B", roughness=0.8)
    s.mat("Receipt", "F4F0E8", roughness=0.6)
    s.mat("Grey", "9AA0A6", metallic=0.5, roughness=0.4)
    s.mat("Screen", "2B3D2B", roughness=0.2)
    y_f, yb = counter_shell(s, "Top", "Frame", "Frame", "Trim")
    glass_window(s, 0.0, y_f, 1.5, 2.4, 1.8)
    for x in (-2.75, 2.75):
        s.box("Trim", (2.2, 0.05, 2.1), (x, y_f - 0.025, 1.5))
        s.box("Body", (1.95, 0.08, 1.85), (x, y_f - 0.04, 1.5))
        s.box("Trim", (1.2, 0.1, 0.06), (x, y_f - 0.06, 1.5))
    s.box("Glow", (CW - 0.3, 0.05, 0.07), (0, y_f - 0.05, 2.73))
    for sx in (-1, 1):
        xf = sx * (CW / 2 - 0.1)
        s.box("Body", (0.08, 1.7, 1.9), (xf + sx * 0.04, 0, 1.5))
        s.box("Trim", (0.3, 0.3, 2.5), (sx * (CW / 2 - 0.1), -CD / 2 + 0.1, 1.55))
    for x in (-3.15, -2.15, 2.05, 3.05):
        s.box("Paper", (0.8, 0.7, 0.55), (x, yb, 0.4 + 0.275))
    s.box("Dark", (1.7, 0.9, 0.28), (2.65, yb, 2.6))
    for i in range(4):
        s.box("Bill" if i < 3 else "Brass", (0.32, 0.6, 0.03), (2.1 + i * 0.37, yb, 2.75))
    register_set(s, {"base": "Frame", "trim": "Brass", "body": "Trim", "deck": "Frame", "keys": "Brass", "pole": "Brass",
                     "frame": "Brass", "screen": "Glow", "drawer": "Frame", "tray": "Brass", "inset": "Dark",
                     "bellbase": "Frame", "bell": "Brass", "bill": "Bill", "collar": "Brass"})
    return s.build()


BUILDERS = {
    "ShelfRare": shelf_rare,
    "PedestalRare": pedestal_rare,
    "CashierRare": cashier_rare,
    "ShelfEpic": shelf_epic,
    "PedestalEpic": pedestal_epic,
    "CashierEpic": cashier_epic,
    "ShelfRare": shelf_rare,
    "PedestalRare": pedestal_rare,
    "CashierRare": cashier_rare,
    "ShelfEpic": shelf_epic,
    "PedestalEpic": pedestal_epic,
    "CashierEpic": cashier_epic,
    "ShelfRare": shelf_rare,
    "PedestalRare": pedestal_rare,
    "CashierRare": cashier_rare,
    "ShelfEpic": shelf_epic,
    "PedestalEpic": pedestal_epic,
    "CashierEpic": cashier_epic,
    "ShelfRare": shelf_rare,
    "PedestalRare": pedestal_rare,
    "CashierRare": cashier_rare,
    "ShelfEpic": shelf_epic,
    "PedestalEpic": pedestal_epic,
    "CashierEpic": cashier_epic,
    "ShelfRare": shelf_rare,
    "PedestalRare": pedestal_rare,
    "CashierRare": cashier_rare,
    "ShelfEpic": shelf_epic,
    "PedestalEpic": pedestal_epic,
    "CashierEpic": cashier_epic,
    "ShelfGilded": shelf_gilded,
    "PedestalGilded": pedestal_gilded,
    "CashierGilded": cashier_gilded,
    "ShelfArcade": shelf_arcade,
    "PedestalArcade": pedestal_arcade,
    "CashierArcade": cashier_arcade,
    "ShelfCabin": shelf_cabin,
    "PedestalCabin": pedestal_cabin,
    "CashierCabin": cashier_cabin,
    "ShelfPasko": shelf_pasko,
    "PedestalPasko": pedestal_pasko,
    "CashierPasko": cashier_pasko,
    "ShelfWinter": shelf_winter,
    "PedestalWinter": pedestal_winter,
    "CashierWinter": cashier_winter,
    "ShelfSpooky": shelf_spooky,
    "PedestalSpooky": pedestal_spooky,
    "CashierSpooky": cashier_spooky,
    "ShelfBanig": shelf_banig,
    "PedestalBanig": pedestal_banig,
    "CashierBanig": cashier_banig,
    "ShelfBeach": shelf_beach,
    "CashierBeach": cashier_beach,
    "PedestalBeach": pedestal_beach,
    "KitsuneHead": kitsune_head_test,
    "PedestalKitsune": pedestal_kitsune_secret,
    "ShelfKitsune": shelf_kitsune,
    "CashierKitsune": cashier_kitsune,
    "ShelfSakura": shelf_sakura,
    "PedestalSakura": pedestal_sakura,
    "CashierSakura": cashier_sakura,
    "CashierRunic": cashier_runic,
    "CashierClassic": cashier_classic,
    "CashierCelestial": cashier_celestial,
    "CashierCosmic": cashier_cosmic,
    "ShelfRunic": shelf_runic,
    "PedestalRunic": pedestal_runic,
    "ShelfCelestial": shelf_celestial,
    "PedestalCelestial": pedestal_celestial,
    "ShelfCosmic": shelf_cosmic,
    "PedestalCosmic": pedestal_cosmic,
    "ShelfGalleon": shelf_galleon,
    "PedestalGalleon": pedestal_galleon,
    "CashierGalleon": cashier_galleon,
    "ShelfPerlas": shelf_perlas,
    "PedestalPerlas": pedestal_perlas,
    "CashierPerlas": cashier_perlas,
    "ShelfBakunawa": shelf_bakunawa,
    "PedestalBakunawa": pedestal_bakunawa,
    "CashierBakunawa": cashier_bakunawa,
}


# ===== preview + export =====

def render_preview(path: str, objs, kind: str):
    import mathutils

    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1000
    scene.render.resolution_y = 760
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.93, 0.89, 0.8, 1)
    bg.inputs["Strength"].default_value = 0.9
    scene.world = world
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(o, do_unlink=True)
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    bpy.context.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    bpy.context.collection.objects.link(cam)
    size = 11.2 if kind == "Shelf" else 2.8
    dist = {"Shelf": 12.5, "Cashier": 10.5}.get(kind, 7.5)
    cam.location = (dist * 0.6, -dist, 2.1 + dist * 0.45)
    if kind == "Head":  # close, a little to the side and above, like the design renders
        cam.location = (0.8, -6.2, 2.9)
    target = mathutils.Vector((0, 0, 2.6 if os.environ.get("DF_PREVIEW_TALL") else 2.0))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 46 if kind == "Pedestal" else 50
    scene.camera = cam
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.hide_render = o not in objs
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    _ = size


# ===== Z-fighting fix (2026-12-04, Ace: "parts overlapping so the paint glitches") =====
# Two faces of DIFFERENT objects in the same plane, facing the same way and overlapping, flicker in Roblox (the GPU can't
# tell which is in front). tools/blender/find_zfight.py finds them in an exported .glb; this fixes them at build time: the
# face of the object that should be ON TOP (trim over inlay over body, by RANK) is lifted ZF_LIFT along its normal. Only the
# fighting faces move (by 0.01 studs: invisible), so shapes stay as built.
ZF_RANK = {
    "Lacquer": 0, "Wood": 0, "WoodDark": 0, "Ivory": 0, "Pearl": 0, "Deep": 0, "Body": 0, "Marble": 0,
    "Red": 1, "Leather": 1, "Aqua": 1, "Blush": 1, "Glow": 1, "Coral": 1, "AquaGlow": 1, "Glass": 1, "Velvet": 1,
    "Moon": 2,
    "Gold": 3, "RoseGold": 3, "Fret": 3, "Serpent": 3, "Bone": 3, "Garland": 3, "Bead": 3, "Brass": 3, "Silver": 3,
}
ZF_TOL, ZF_LIFT, ZF_DOT, ZF_MIN_AREA = 0.004, 0.01, 0.999, 0.0004


def fix_zfight(objs):
    from collections import defaultdict
    from mathutils import Vector

    def part(o):
        return o.name.split("_")[-1].split(".")[0]

    faces = []  # (obj index, face index, world normal, plane d, lo, hi)
    meshes = []
    for oi, o in enumerate(objs):
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.faces.ensure_lookup_table()
        meshes.append(bm)
        mw = o.matrix_world
        nm = mw.to_3x3().inverted().transposed()
        for f in bm.faces:
            if f.calc_area() < ZF_MIN_AREA:
                continue
            n = (nm @ f.normal).normalized()
            vs = [mw @ v.co for v in f.verts]
            ctr = sum(vs, Vector()) / len(vs)
            lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
            hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
            faces.append((oi, f.index, n, n.dot(ctr), lo, hi))
    buckets = defaultdict(list)
    for fc in faces:
        n = fc[2]
        buckets[(round(n.x, 2), round(n.y, 2), round(n.z, 2), round(fc[3] / 0.01))].append(fc)
    lift = defaultdict(set)  # obj index -> face indices to lift
    for key, mine in buckets.items():
        group = []
        for dk in (-1, 0, 1):
            group += buckets.get((key[0], key[1], key[2], key[3] + dk), [])
        for a in mine:
            for b in group:
                if a[0] >= b[0] or a[2].dot(b[2]) < ZF_DOT or abs(a[3] - b[3]) > ZF_TOL:
                    continue
                axes = sorted(range(3), key=lambda i: abs(a[2][i]))[:2]
                if any(min(a[5][i], b[5][i]) - max(a[4][i], b[4][i]) <= 0.002 for i in axes):
                    continue
                ra, rb = ZF_RANK.get(part(objs[a[0]]), 1), ZF_RANK.get(part(objs[b[0]]), 1)
                top = a if (ra > rb or (ra == rb and part(objs[a[0]]) > part(objs[b[0]]))) else b
                lift[top[0]].add(top[1])
    moved = 0
    for oi, idxs in lift.items():
        o, bm = objs[oi], meshes[oi]
        mw = o.matrix_world
        inv = mw.inverted()
        nm = mw.to_3x3().inverted().transposed()
        offsets = defaultdict(Vector)
        for fi in idxs:
            f = bm.faces[fi]
            n = (nm @ f.normal).normalized()
            for v in f.verts:
                offsets[v.index] = offsets[v.index] + n * ZF_LIFT
        bm.verts.ensure_lookup_table()
        for vi, off in offsets.items():
            v = bm.verts[vi]
            v.co = inv @ ((mw @ v.co) + off)
        bm.to_mesh(o.data)
        o.data.update()
        moved += len(idxs)
    for bm in meshes:
        bm.free()
    return moved


def main():
    c.reset_scene()
    wanted = os.environ.get("DF_SKINS")
    ids = [i.strip() for i in wanted.split(",")] if wanted else list(BUILDERS)
    preview_dir = os.environ.get("DF_PREVIEW_DIR") or os.path.join(c.OUT_PREVIEWS, "skins")
    os.makedirs(preview_dir, exist_ok=True)
    built = {}
    for i, sid in enumerate(ids):
        objs = BUILDERS[sid]()
        lifted = fix_zfight([o for o in objs if o.type == "MESH"])
        if lifted:
            print(f"  z-fight fix {sid}: lifted {lifted} face(s)")
        # spread skins out so a kept .blend shows them side by side (export re-centres nothing: each skin is its own group)
        built[sid] = objs
        tris = c.triangle_count(objs)
        lo = [min((o.matrix_world @ v.co)[k] for o in objs for v in o.data.vertices) for k in range(3)]
        hi = [max((o.matrix_world @ v.co)[k] for o in objs for v in o.data.vertices) for k in range(3)]
        print(f"SKIN {sid}: {len(objs)} objects, {tris} triangles, size x {hi[0]-lo[0]:.2f} y {hi[1]-lo[1]:.2f} z {lo[2]:.2f}..{hi[2]:.3f}")
        if os.environ.get("DF_EXTENTS"):  # which part sticks out (footprint checks)
            for o in objs:
                ys = [(o.matrix_world @ v.co).y for v in o.data.vertices]
                xs = [(o.matrix_world @ v.co).x for v in o.data.vertices]
                print(f"    {o.name}: x {min(xs):.2f}..{max(xs):.2f} y {min(ys):.2f}..{max(ys):.2f}")
        worst = max(objs, key=lambda o: c.triangle_count([o]))
        if c.triangle_count([worst]) > 15000:  # Roblox refuses a mesh over 20k triangles; keep a margin
            print(f"  WARNING {worst.name}: {c.triangle_count([worst])} triangles in one object")
    for sid, objs in built.items():
        kind = "Shelf" if sid.startswith("Shelf") else ("Cashier" if sid.startswith("Cashier") else "Pedestal")
        if sid == "KitsuneHead":
            kind = "Head"
        render_preview(os.path.join(preview_dir, sid + ".png"), objs, kind)
    if os.environ.get("DF_EXPORT"):
        allobjs = [o for objs in built.values() for o in objs]
        out = os.environ.get("DF_EXPORT_PATH") or os.path.join(c.OUT_MODELS, "Skins.glb")
        c.export_glb(out, allobjs)
        print("EXPORTED", out)
    keep = os.environ.get("DF_KEEP")
    if keep:
        # lay the skins out side by side for hand editing
        x = 0.0
        for sid, objs in built.items():
            for o in objs:
                o.location.x += x
            x += 14.0 if not sid.startswith("Pedestal") else 5.0
        bpy.ops.wm.save_as_mainfile(filepath=keep)
        print("SAVED", keep)
    print("done")


main()
