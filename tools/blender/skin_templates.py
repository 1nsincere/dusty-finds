"""Dusty Finds: a Blender file with the exact blocks of the shelf, pedestal and cashier, for modelling skins by hand.

Builds assets/template/DustyFinds_SkinTemplates.blend (git-ignored; rebuild any time):
  - one collection per piece, side by side: Shelf (x = 0), Pedestal (x = 10), Cashier (x = 18)
  - <Piece>_Block       the game's block at its exact size (model your skin round / over it, then hide it)
  - <Piece>_MaxOverhang wireframe: nothing may go outside it (footprint + 0.15 each side); heads / spires may go above
  - <Piece>_Slot*       the item squares on the flat top (items sit exactly here, at the top height)
  - Cashier_RegisterZone wireframe: where the register sits (it may stick up to 4.2)
  - text labels: size, front, top height

The rules (same as tools/blender/skins.py and the game's SkinModelController):
  1 Blender unit = 1 stud. Origin (0, 0, 0 of each piece) = bottom centre. Front = -Y. Up = +Z.
  Shelf 11.2 (X) x 4.2 (Y), flat top at Z 4.2, slots at X -3.5 / 0 / 3.5 (2.8 square each).
  Pedestal 2.8 x 2.8, flat top at Z 4.2, one slot in the middle (2.8 square).
  Cashier 8.04 x 2.51, counter top at Z 3.13, the register to Z 4.2 (left of centre, X about -2.3).
  The top where items sit must be flat at exactly the top height.

Run:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/skin_templates.py
"""

import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
import common as c  # noqa: E402

OVER = 0.15
PIECES = {
    # name: (offset x, length X, depth Y, top Z, slots [x], slot size)
    "Shelf": (0.0, 11.2, 4.2, 4.2, (-3.5, 0.0, 3.5), 2.8),
    "Pedestal": (10.0, 2.8, 2.8, 4.2, (0.0,), 2.8),
    "Cashier": (18.0, 8.04, 2.51, 3.13, (), 0.0),
}


def mat(name: str, rgba):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.diffuse_color = rgba
    return m


def collection(name: str):
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def put(obj, col):
    for old in list(obj.users_collection):
        old.objects.unlink(obj)
    col.objects.link(obj)
    return obj


def label(text: str, loc, size: float, col, rot_x: float = 1.5708):
    curve = bpy.data.curves.new(text[:20], type="FONT")
    curve.body = text
    curve.size = size
    curve.align_x = "CENTER"
    obj = bpy.data.objects.new("Label_" + text[:20], curve)
    obj.location = loc
    obj.rotation_euler = (rot_x, 0, 0)
    obj.data.materials.append(mat("Label", (0.1, 0.1, 0.1, 1)))
    col.objects.link(obj)
    return obj


def main():
    c.reset_scene()
    block_mat = mat("Block (hide when done)", (0.75, 0.75, 0.78, 0.35))
    slot_mat = mat("Item slot", (1.0, 0.62, 0.43, 1))
    guide_mat = mat("Guide", (0.9, 0.2, 0.2, 1))
    for name, (ox, L, D, top, slots, slot) in PIECES.items():
        col = collection(name)
        block = put(c.box(f"{name}_Block", (L, D, top), (ox, 0, top / 2)), col)
        block.data.materials.append(block_mat)
        block.show_transparent = True
        # the overhang limit: a wireframe a little bigger than the footprint, taller so heads / spires fit inside
        limit = put(c.box(f"{name}_MaxOverhang", (L + 2 * OVER, D + 2 * OVER, top + 1.6), (ox, 0, (top + 1.6) / 2)), col)
        limit.display_type = "WIRE"
        limit.hide_render = True
        limit.data.materials.append(guide_mat)
        for i, x in enumerate(slots):
            s = put(c.box(f"{name}_Slot{i + 1}", (slot, slot, 0.01), (ox + x, 0, top + 0.005)), col)
            s.data.materials.append(slot_mat)
        if name == "Cashier":
            reg = put(c.box("Cashier_RegisterZone", (1.96, 1.5, 4.2 - top), (ox - 2.3, 0.15, top + (4.2 - top) / 2)), col)
            reg.display_type = "WIRE"
            reg.hide_render = True
            reg.data.materials.append(guide_mat)
        # front marker: a small wedge pointing to -Y on the ground, and labels
        arrow = put(c.box(f"{name}_FrontMarker", (0.6, 0.6, 0.02), (ox, -D / 2 - 0.8, 0.01)), col)
        arrow.rotation_euler = (0, 0, 0.785)
        arrow.data.materials.append(guide_mat)
        put(label(f"{name.upper()}  {L} x {D}, top at {top}", (ox, -D / 2 - 0.3, top + 0.9), 0.32, col), col)
        put(label("FRONT (-Y)", (ox, -D / 2 - 1.5, 0.05), 0.3, col, rot_x=0.0), col)
    rules = collection("Rules")
    lines = [
        "1 unit = 1 stud. Each piece: origin = bottom centre, front = -Y, up = +Z.",
        "Items sit on the orange squares: keep that top FLAT at the top height.",
        "Stay inside the red wireframe (0.15 past the footprint). Heads / spires may go above the top.",
        "Name glowing parts Glow. Keep each piece under ~10k triangles.",
        "Model your skin, hide the _Block / guides, export the skin only as .glb into assets/skin-designs.",
    ]
    for i, line in enumerate(lines):
        put(label(line, (9.0, 6.0, 8.0 - i * 0.55), 0.3, rules), rules)
    # a camera-friendly start: look at all three from the front
    out_dir = os.path.join(c.ROOT, "assets", "template")
    os.makedirs(out_dir, exist_ok=True)
    out = os.path.join(out_dir, "DustyFinds_SkinTemplates.blend")
    bpy.ops.wm.save_as_mainfile(filepath=out)
    print("SAVED", out)


main()
