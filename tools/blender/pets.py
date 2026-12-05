"""Dusty Finds companion pets: Cat, Bunny, Pup (Blender 5.x, headless). Replaces the ball-and-block pets FlairController draws
(src/Client/Controllers/FlairController.luau keeps those as the fallback). Pet ids / colours: Config/Monetization VIP.Pets.

Run:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/pets.py
Env:
  DF_PETS  comma list: Cat,Bunny,Pup (default: all)
Writes assets/models/Pet_<Kind>.glb and assets/previews/pets/Pet_<Kind>.png (both git-ignored).

Rules (Ace's dusty-blender skill): 1 Blender unit = 1 stud, Z up, FRONT faces -Y, origin = bottom centre. Chibi proportions: a
round sitting body, a big head, big shiny eyes. One object per colour role, named Pet_<Kind>_<Part>:
  Fur, EarL, EarR, Tail      the pet's colour (the game tints these: VIP PetColors or the pet's natural colour)
  Light                      belly / muzzle / paws: a lighter shade of the same colour (the game tints it too)
  TailPuff (Bunny)           the cotton tail: Light colour, animated like a tail
  EarInL, EarInR             inner ears (pink)         Eyes, Nose      dark (Cat / Bunny nose: pink)
  Shine                      eye highlights (white)    Tongue (Pup) pink, Teeth (Bunny) white
EarL / EarR / EarInL / EarInR / Tail / TailPuff are separate so the game can twitch the ears and wag the tail; Eyes is one object
so a blink can squash it. Each pet stays under ~2,500 triangles (every player can have one on screen).
Plain colours only (no textures): the fur is recoloured at run time and must stay a flat tint.
"""

import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
import common as c  # noqa: E402

WANT = [s for s in os.environ.get("DF_PETS", "Cat,Bunny,Pup").split(",") if s]
PREVIEWS = os.path.join(c.OUT_PREVIEWS, "pets")

c.PALETTE.update({
    "catfur": "F0AA5A", "catlight": "FFE2BE", "bunnyfur": "F5F0EC", "bunnylight": "FFFFFF", "pupfur": "BE8C60",
    "puplight": "F2DCC2", "pink": "FFA3BC", "eye": "2A2424", "shine": "FFFFFF", "nose": "2A2424", "tongue": "FF7F9A",
    "teeth": "FFFFFF",
})


# ---------- shape helpers --------------------------------------------------------------------------------------------

def ball(r, loc, scale=(1, 1, 1), seg=12, rings=8, rot=(0, 0, 0)):
    o = c.sphere("b", r, loc, scale=scale, segments=seg, rings=rings)
    if rot != (0, 0, 0):
        o.rotation_euler = rot
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        o.select_set(False)
    return o


def cone(r, depth, loc, rot, verts=12):
    bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r * 0.12, depth=depth, location=loc, rotation=rot, vertices=verts)
    o = bpy.context.active_object
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return o


def apply_all(o):
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.select_set(False)
    return o


def group(objs, name, color, subsurf=0, smooth=True):
    o = c.join(objs, name) if len(objs) > 1 else objs[0]
    return c.finish(o, name, color, subsurf=subsurf, smooth=smooth)


# ---------- the shared chibi base: body, haunches, paws, head, belly, eyes ---------------------------------------------

HEAD = (0.0, -0.12, 1.32)  # head centre
HEAD_R = 0.56


def base(kind, head_scale=(1.15, 1.0, 0.95)):
    fur = [
        ball(0.6, (0, 0.05, 0.6), scale=(1.0, 1.05, 0.98)),  # body (sitting)
        ball(0.3, (-0.4, 0.15, 0.3), scale=(1, 1.2, 0.9)),  # haunches
        ball(0.3, (0.4, 0.15, 0.3), scale=(1, 1.2, 0.9)),
        ball(HEAD_R, HEAD, scale=head_scale, seg=16, rings=10),  # big head
    ]
    light = [
        ball(0.36, (0, -0.46, 0.62), scale=(1, 0.55, 1.25), seg=14, rings=9),  # belly / chest, sits clearly in front of the body
        ball(0.15, (-0.21, -0.4, 0.11), scale=(1, 1.2, 0.75)),  # front paws, tucked against the chest
        ball(0.15, (0.21, -0.4, 0.11), scale=(1, 1.2, 0.75)),
    ]
    hx, hy, hz = HEAD
    eyes = [ball(0.12, (x, hy - 0.52, hz + 0.08), scale=(1, 0.5, 1.3)) for x in (-0.24, 0.24)]
    # highlights well inside each eye (upper big dot, lower small dot), just in front of the eye surface
    shine = [ball(0.038, (x + 0.035, hy - 0.585, hz + 0.13), seg=8, rings=6) for x in (-0.24, 0.24)]
    shine += [ball(0.02, (x - 0.03, hy - 0.58, hz + 0.03), seg=8, rings=6) for x in (-0.24, 0.24)]
    return fur, light, eyes, shine


def finish_common(kind, fur, light, eyes, shine, furc, lightc):
    out = [
        group(fur, f"Pet_{kind}_Fur", furc),
        group(light, f"Pet_{kind}_Light", lightc),
        group(eyes, f"Pet_{kind}_Eyes", "eye"),
        group(shine, f"Pet_{kind}_Shine", "shine"),
    ]
    return out


# ---------- the pets ----------------------------------------------------------------------------------------------------

def build_cat():
    fur, light, eyes, shine = base("Cat")
    hx, hy, hz = HEAD
    # muzzle: two cheek puffs and a chin, a little pink nose
    light += [ball(0.14, (x, hy - 0.5, hz - 0.12), scale=(1.1, 0.8, 0.85)) for x in (-0.11, 0.11)]
    nose = [ball(0.055, (0, hy - 0.62, hz - 0.03), scale=(1.3, 0.8, 0.8), seg=10, rings=6)]
    objs = finish_common("Cat", fur, light, eyes, shine, "catfur", "catlight")
    objs.append(group(nose, "Pet_Cat_Nose", "pink"))
    # pointed ears, tipped outward, pink insides a little forward
    for side, nm in ((-1, "L"), (1, "R")):
        ear = cone(0.21, 0.42, (side * 0.34, hy - 0.02, hz + 0.5), (math.radians(-8), math.radians(side * 22), 0))
        objs.append(group([ear], f"Pet_Cat_Ear{nm}", "catfur", ))
        inner = cone(0.13, 0.28, (side * 0.33, hy - 0.1, hz + 0.47), (math.radians(-8), math.radians(side * 22), 0))
        objs.append(group([inner], f"Pet_Cat_EarIn{nm}", "pink", ))
    # a long tail curling up behind
    tail = c.tube("t", [(0.05, 0.6, 0.18), (0.38, 0.88, 0.3), (0.5, 0.86, 0.75), (0.32, 0.72, 1.08)], [1.0, 0.9, 0.8, 0.6], bevel=0.11, resolution=8)
    objs.append(group([tail], "Pet_Cat_Tail", "catfur"))
    return objs


def build_bunny():
    fur, light, eyes, shine = base("Bunny", head_scale=(1.12, 1.0, 1.0))
    hx, hy, hz = HEAD
    light += [ball(0.16, (x, hy - 0.48, hz - 0.12), scale=(1.1, 0.8, 0.85)) for x in (-0.12, 0.12)]  # big cheeks
    nose = [ball(0.05, (0, hy - 0.6, hz - 0.02), scale=(1.4, 0.8, 0.9), seg=10, rings=6)]
    teeth = [c.box("tt", (0.11, 0.04, 0.09), (0, hy - 0.6, hz - 0.22))]
    objs = finish_common("Bunny", fur, light, eyes, shine, "bunnyfur", "bunnylight")
    objs.append(group(nose, "Pet_Bunny_Nose", "pink"))
    objs.append(c.finish(teeth[0], "Pet_Bunny_Teeth", "teeth", bevel=0.015))
    # long upright ears, leaning slightly out and back, pink inside
    for side, nm in ((-1, "L"), (1, "R")):
        rot = (math.radians(12), math.radians(side * 12), 0)
        ear = ball(1.0, (side * 0.2, hy + 0.06, hz + 0.88), scale=(0.17, 0.09, 0.52), rot=rot)
        objs.append(group([ear], f"Pet_Bunny_Ear{nm}", "bunnyfur", ))
        inner = ball(1.0, (side * 0.2, hy + 0.0, hz + 0.86), scale=(0.1, 0.05, 0.42), rot=rot)
        objs.append(group([inner], f"Pet_Bunny_EarIn{nm}", "pink", ))
    puff = ball(0.22, (0, 0.66, 0.32), seg=14, rings=8)
    objs.append(group([puff], "Pet_Bunny_TailPuff", "bunnylight", ))
    return objs


def build_pup():
    fur, light, eyes, shine = base("Pup", head_scale=(1.15, 1.02, 0.95))
    hx, hy, hz = HEAD
    snout = ball(0.22, (0, hy - 0.52, hz - 0.12), scale=(1.15, 1.05, 0.85))
    light.append(snout)
    nose = [ball(0.08, (0, hy - 0.73, hz - 0.04), scale=(1.3, 0.9, 0.85), seg=12, rings=8)]
    tongue = [ball(0.07, (0, hy - 0.66, hz - 0.3), scale=(1.0, 0.7, 1.3), seg=10, rings=6)]
    objs = finish_common("Pup", fur, light, eyes, shine, "pupfur", "puplight")
    objs.append(group(nose, "Pet_Pup_Nose", "nose"))
    objs.append(group(tongue, "Pet_Pup_Tongue", "tongue"))
    # floppy ears hanging down the sides of the head (a darker shade is set by the game from the fur colour)
    for side, nm in ((-1, "L"), (1, "R")):
        ear = ball(1.0, (side * 0.67, hy + 0.04, hz - 0.02), scale=(0.1, 0.2, 0.36), rot=(0, math.radians(side * -14), 0))
        objs.append(group([ear], f"Pet_Pup_Ear{nm}", "pupfur", ))
    tail = c.tube("t", [(0, 0.6, 0.35), (0.02, 0.8, 0.55), (0.0, 0.88, 0.82)], [1.0, 0.85, 0.6], bevel=0.09, resolution=8)
    objs.append(group([tail], "Pet_Pup_Tail", "pupfur"))
    return objs


BUILDERS = {"Cat": build_cat, "Bunny": build_bunny, "Pup": build_pup}


def look(objs, path):
    import mathutils
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_cavity = True
    scene.render.resolution_x, scene.render.resolution_y = 700, 700
    world = bpy.data.worlds.new("W")
    world.color = (0.82, 0.86, 0.9)
    scene.world = world
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    bpy.context.collection.objects.link(cam)
    cam.location = (2.6, -4.2, 2.3)
    cam.rotation_euler = (mathutils.Vector((0, 0, 0.95)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    for o in scene.objects:
        if o.type == "MESH":
            o.hide_render = o not in objs
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


c.reset_scene()
os.makedirs(c.OUT_MODELS, exist_ok=True)
os.makedirs(PREVIEWS, exist_ok=True)
for kind in WANT:
    objs = BUILDERS[kind]()
    zs = [(o.matrix_world @ v.co).z for o in objs for v in o.data.vertices]
    print(f"PET {kind}: TRIANGLES {c.triangle_count(objs)}, parts {[o.name for o in objs]}, z {min(zs):.2f}..{max(zs):.2f}")
    c.export_glb(os.path.join(c.OUT_MODELS, f"Pet_{kind}.glb"), objs)
    look(objs, os.path.join(PREVIEWS, f"Pet_{kind}.png"))
    for o in objs:
        o.hide_render = True
        o.hide_set(True)
print("PETS DONE")
