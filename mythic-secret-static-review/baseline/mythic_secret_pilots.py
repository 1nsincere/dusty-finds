"""Build the three remaining Mythic and Secret model candidates for review."""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import PALETTE, box, export_glb, finish, join, reset_scene, sphere, torus, triangle_count, tube

PALETTE.update(jade="378969", ivory="F6E7C9", bronze="A47442", brass="BD9756",
               stone="353B46", coral="CF6259", indigo="303F78", patina="428580",
               copper="AA654E", dark="292929")


def position(obj, name, color, center, bevel=0, smooth=True):
    finish(obj, name, color, bevel=bevel, smooth=smooth)
    obj.location = center
    return obj


def block(n, dimensions, p, color, bevel=.035):
    return position(box(n, dimensions), n, color, p, bevel, False)


def disk(n, radius, thickness, p, color, sides=48):
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=thickness, rotation=(math.pi/2, 0, 0))
    return position(bpy.context.object, n, color, p, .012)


def ring(n, r, thickness, p, color):
    o = torus(n, r, thickness, rotation=(math.pi/2, 0, 0), major_seg=32, minor_seg=6)
    return position(o, n, color, p)


def bead(n, r, p, scale, color, segments=12, rings=6):
    return position(sphere(n, r, scale=scale, segments=segments, rings=rings), n, color, p, smooth=False)


def grouped(parts, n):
    bpy.context.view_layer.update()
    o = join(parts, n)
    mat = o.data.materials[0]
    o.data.materials.clear()
    o.data.materials.append(mat)
    for polygon in o.data.polygons:
        polygon.material_index = 0
    return o


def rays(n, p, r, count, color, length, width):
    marks = []
    for i in range(count):
        angle = i * math.tau / count
        mark = block(n, (width, .035, length if i % 2 == 0 else length*.72),
                     (p[0] + r*math.sin(angle), p[1], p[2] + r*math.cos(angle)), color, .01)
        mark.rotation_euler.y = angle
        marks.append(mark)
    return grouped(marks, n)


def hand(n, p, length, width, color, angle):
    o = block(n, (width, .047, length), p, color, .017)
    o.rotation_euler.y = angle
    return o


def clock():
    foot = block("Foot", (1.78, .99, .21), (0, 0, .15), "dark", .065)
    case = disk("ClockCase", .69, .32, (0, -.05, .91), "jade")
    dial = disk("Dial", .58, .055, (0, .142, .91), "ivory")
    bezel = ring("BrassBezel", .62, .055, (0, .167, .91), "brass")
    rim_marks = rays("DialMarks", (0, .18, .91), .48, 12, "bronze", .11, .042)
    body = tube("Dragon body", [(-.28,-.01,.29),(-.65,.003,.35),(-.83,.014,.65),(-.78,.01,1.09),(-.48,.01,1.53),(-.20,.02,1.62)], [.48,.8,1,1.12,1.3,1.22], bevel=.12)
    finish(body,"Dragon body","jade")
    head = bead("Head", .23, (-.20,.025,1.65), (1.32,1,.74), "jade")
    snout = bead("Snout", .16, (.045,.066,1.59), (1.15,1,.58), "jade")
    dragon = grouped([body,head,snout],"JadeDragon")
    details = grouped([bead("Eye",.045,(-.115,.213,1.687),(1,.55,1),"brass"),
                       bead("Crest",.080,(-.37,.02,1.805),(1.0,.82,1),"brass")],"DragonAccents")
    fixed = hand("FixedHand", (.118,.205,.91), .24,.061,"bronze",math.pi/2)
    piece = hand("Hand1", (0,.24,1.09), .37,.078,"brass",0)
    key = block("WindKey",(.20,.23,.12),(.74,.036,.44),"brass")
    return [foot,case,dial,bezel,rim_marks,dragon,details,fixed,piece,key], [
        hand("DecoyA",(-.42,.65,.33),.27,.13,"brass",.3),
        hand("DecoyB",(.42,.65,.33),.44,.11,"copper",-.3)]


def idol():
    foot = block("StonePlinth",(1.83,1.07,.30),(0,0,.20),"stone",.075)
    sun = disk("BronzeSun",.57,.22,(0,.02,.94),"bronze")
    crown = rays("RaisedRays",(0,.03,.94),.68,12,"brass",.36,.13)
    patina = ring("PatinaInlay",.45,.038,(0,.158,.94),"patina")
    bezel = ring("GemBezel",.244,.048,(0,.197,.94),"bronze")
    gem = bead("Gem1",.232,(0,.242,.94),(1,.62,1),"coral",10,5)
    return [foot,sun,crown,patina,bezel,gem], []


def astrolabe():
    stand = block("Stand",(1.86,1.09,.23),(0,0,.165),"bronze",.064)
    bronze = disk("Backplate",.81,.19,(0,0,1.05),"bronze")
    plate = disk("IndigoStarPlate",.66,.054,(0,.11,1.05),"indigo")
    stars = rays("StarInlay",(0,.151,1.05),.17,8,"brass",.23,.044)
    outer = ring("FixedOuterRim",.775,.05,(0,.105,1.05),"brass")
    rule = hand("SightRule",(0,.17,1.05),.95,.058,"copper",.68)
    key = block("WindKey",(.23,.21,.12),(.78,.035,.307),"brass")
    piece = ring("Ring1",.572,.034,(0,.182,1.05),"brass")
    return [stand,bronze,plate,stars,outer,rule,key,piece], [
        ring("DecoyA",.44,.055,(-.55,.70,.56),"copper"),
        ring("DecoyB",.50,.08,(.55,.70,.58),"brass")]


def render(path, width):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    shade = scene.display.shading
    shade.color_type = "MATERIAL"
    shade.show_cavity = True
    shade.cavity_type = "BOTH"
    scene.world = bpy.data.worlds.new("Backdrop")
    scene.world.color = (.17,.20,.23)
    shade.background_type = "WORLD"
    camera_data = bpy.data.cameras.new("Bench preview")
    camera = bpy.data.objects.new("Bench preview", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.location = (0,5.78,4.62)
    camera.rotation_euler = (Vector((0,0,.90)) - camera.location).to_track_quat("-Z","Y").to_euler()
    camera_data.lens = 57
    scene.render.resolution_x = width
    scene.render.resolution_y = 381
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def main():
    output = Path(sys.argv[sys.argv.index("--")+1])
    output.mkdir()
    for name, build, repair in (("JadeDragonClock",clock,"Hand1"),
                                ("SunIdol",idol,"Gem1"),("Astrolabe",astrolabe,"Ring1")):
        reset_scene()
        parts, decoys = build()
        bpy.context.view_layer.update()
        vertices = [p.matrix_world @ v.co for p in parts for v in p.data.vertices]
        low, high = ([f(v[i] for v in vertices) for i in range(3)] for f in (min,max))
        extent = [round(b-a,4) for a,b in zip(low,high)]
        assert extent[0] <= 2.2 and extent[1] <= 2.2
        print("CHECK", name, "XYZ",extent,"TRIS",[(p.name,triangle_count([p])) for p in parts+decoys])
        export_glb(str(output/(name+".glb")), parts+decoys)
        for prop in decoys:
            prop.hide_render = True
        render(output/(name+"-640x381.png"),640)
        next(part for part in parts if part.name == repair).hide_render = True
        render(output/(name+"-750x381-empty.png"),750)


if __name__ == "__main__":
    main()
