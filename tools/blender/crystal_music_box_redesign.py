"""Static Aurora redesign review. Run with Blender's bundled Python."""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy
from mathutils import Vector
import crystal_music_box as original
from common import export_glb, finish, join, reset_scene, triangle_count

ANGLE = math.radians(54)


def lid_point(x, rise, depth):
    return (x, -.625 - rise * math.cos(ANGLE) + depth * math.sin(ANGLE),
            .46 + rise * math.sin(ANGLE) + depth * math.cos(ANGLE))


def relief(name, outline, back, front, color, bevel):
    count = len(outline)
    vertices = [lid_point(x, y, depth) for depth in (back, front) for x, y in outline]
    faces = [tuple(reversed(range(count))), tuple(range(count, 2 * count))]
    faces.extend((i, (i+1) % count, (i+1) % count + count, i+count) for i in range(count))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return finish(obj, name, color, bevel=bevel, smooth=False)


def fan_outline(start, end, inner, outer, steps):
    angles = [start + (end - start)*i/steps for i in range(steps+1)]
    outline = [(outer(a)*math.sin(a), .018 + outer(a)*math.cos(a)) for a in angles]
    outline.extend((inner*math.sin(a), .018 + inner*math.cos(a)) for a in reversed(angles))
    return outline


def fan(case):
    count = 7
    span = 1.22 if case == 1 else 1.18

    def edge(a):
        phase = (a + span) / (2 * span) * count
        return (.675 if case == 1 else .655) + (.035 if case == 1 else .054)*math.sin(math.pi*(phase % 1))

    steps = 21
    crest = fan_outline(-span, span, .035, edge, steps)
    outer = crest[:steps+1]
    # A recessed pearl field sits inside three raised walnut borders.
    panels = []
    frame = [
        relief("Walnut backing", crest, -.042,.015,"aurora_walnut",0),
        relief("Crest border", outer
               + [(x*.91, .018+(y-.018)*.91) for x,y in reversed(outer)],
               .012,.059,"aurora_walnut",.007),
    ]
    for i in range(count):
        a = -span + 2*span*i/count
        b = -span + 2*span*(i+1)/count
        panels.append(relief("Capiz panel",fan_outline(a+.02,b-.02,.155,lambda u:edge(u)*.89,3),
                             .016,.043,"aurora_capiz",0))
    for sign in (-1,1):
        start,end = sorted((sign*span, sign*(span-.038)))
        frame.append(relief("Walnut edge",fan_outline(start,end,.047,lambda a:.64,1),
                            .012,.057,"aurora_walnut",.004))
    frame.append(relief("Walnut hinge rail", [(-.24,0),(.24,0),(.24,.16),(-.24,.16)],
                        -.011,.058,"aurora_walnut",.009))
    lid = merge(frame,"OpenLid")
    return lid, merge(panels,"CapizFan")


def merge(parts,name):
    bpy.context.view_layer.update()
    return join(parts,name)


def clean_material_slots(obj):
    material = obj.data.materials[0]
    obj.data.materials.clear()
    obj.data.materials.append(material)
    for polygon in obj.data.polygons:
        polygon.material_index = 0


def make(variant):
    parts = original.make_parts()
    if variant:
        for old in parts[1:3]:
            bpy.data.objects.remove(old, do_unlink=True)
        parts[1:3] = fan(variant)
        claws = []
        for a in (math.pi/2, 3.62, 5.81):
            # Leave the front approach clear and keep the tips below the broadest facet.
            o = original.bevel_box("Brass claw",(.074,.084,.19),
                (.277*math.cos(a),.22+.277*math.sin(a),.578),"aurora_brass",.023)
            o.rotation_euler = (0,-.20, a)
            claws.append(o)
        parts.insert(-1,merge(claws,"CrystalClaws"))
    for part in parts:
        clean_material_slots(part)
    bpy.context.view_layer.update()
    # Use the original export's depth offset to keep the installed crystal seat fixed.
    for part in parts:
        part.location.y += .1276
    bpy.context.view_layer.update()
    return parts


def render(path,size,context):
    scene=bpy.context.scene
    scene.render.engine="BLENDER_WORKBENCH"
    shade=scene.display.shading
    shade.color_type="MATERIAL"
    shade.show_cavity=True
    shade.cavity_type="BOTH"
    shade.background_type="WORLD"
    scene.world=bpy.data.worlds.new("Static review")
    scene.world.color=(.19,.215,.24)
    cam=bpy.data.objects.new("Review camera", bpy.data.cameras.new("Review camera"))
    scene.collection.objects.link(cam)
    scene.camera=cam
    if context in ("shelf","pedestal"):
        original.bevel_box("2 stud pad", (2,2,.18), (0,0,-.033), "oak", .045)
        if context == "pedestal":
            original.bevel_box("Pedestal", (1.60,1.59,1.24), (0,0,-.69), "cream", .065)
        else:
            for x in (-2.5,2.5):
                original.bevel_box("Adjacent pad", (2,2,.18), (x,0,-.033), "oak", .045)
        cam.location=(2.4,8.1,3.25)
        aim=(0,0,.2 if context=="pedestal" else .6)
        cam.data.lens=51
    elif context=="thumbnail":
        cam.location=(1.4,5.78,3.1)
        aim=(0,0,.61)
        cam.data.lens=52
    else:
        cam.location=(0,5.78,4.62)
        aim=(0,0,.53)
        cam.data.lens=61
    cam.rotation_euler=(Vector(aim)-cam.location).to_track_quat("-Z","Y").to_euler()
    scene.render.resolution_x,scene.render.resolution_y=size
    scene.render.resolution_percentage=100
    scene.render.filepath=str(path)
    bpy.ops.render.render(write_still=True)


def main():
    dest=Path(sys.argv[sys.argv.index("--")+1]).resolve()
    dest.mkdir()
    for variant in range(3):
        label=("original","iteration-1","iteration-2")[variant]
        for context, size in (("bench-640",(640,381)),("bench-750-empty",(750,381)),
                              ("thumbnail",(96,96)),("shelf",(400,260)),("pedestal",(400,260))):
            reset_scene()
            parts=make(variant)
            if context=="bench-640":
                coords=[o.matrix_world @ v.co for o in parts for v in o.data.vertices]
                print("MODEL",label, [(o.name, triangle_count([o])) for o in parts],
                      [(round(min(v[i] for v in coords),4),round(max(v[i] for v in coords),4)) for i in range(3)])
                if variant:
                    export_glb(str(dest/f"CrystalMusicBox-{label}.glb"),parts)
            if context.endswith("empty"):
                parts[-1].hide_render=True
            render(dest/f"{label}-{context}.png",size,context)


if __name__ == "__main__":
    main()
