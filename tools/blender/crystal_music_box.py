"""Build the Aurora Crystal Music Box pilot with Blender's bundled Python."""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy
from mathutils import Quaternion, Vector
from common import PALETTE, box, export_glb, finish, join, lathe, metal_material, reset_scene, triangle_count

PALETTE.update(aurora_walnut="57352B", aurora_lid="784B35", aurora_capiz="F1DFBA",
               aurora_brass="BA9356", aurora_steel="486576", aurora_key="CCAA6F",
               aurora_crystal="8B9CE9")


def bevel_box(name, dimensions, position, color, bevel):
    obj = finish(box(name, dimensions), name, color, bevel=bevel, smooth=False)
    obj.location = position
    return obj


def radial(name, rings, segments):
    vertices = [(radius * math.cos(2 * math.pi * i / segments),
                 radius * math.sin(2 * math.pi * i / segments), height)
                for height, radius in rings for i in range(segments)]
    faces = [tuple(reversed(range(segments)))]
    for row in range(len(rings) - 1):
        for i in range(segments):
            a, next_i = row * segments, (i + 1) % segments
            faces.append((a + i, a + next_i, a + next_i + segments, a + i + segments))
    top = (len(rings) - 1) * segments
    faces.append(tuple(top + i for i in range(segments)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def make_parts():
    case = bevel_box("Case", (1.90, 1.54, .35), (0, 0, .235), "aurora_walnut", .09)
    angle = math.radians(54)
    def lid_point(x, v, lift):
        return (x, -.65 - v * math.cos(angle) + lift * math.sin(angle),
                .46 + v * math.sin(angle) + lift * math.cos(angle))

    lid = bevel_box("OpenLid", (1.77, .72, .11), lid_point(0, .36, 0), "aurora_lid", .055)
    lid.rotation_euler.x = -angle
    petals = []
    for i in range(-3, 4):
        sweep = i * .19
        petal = bevel_box("Inlay slat", (.086, .43 - .035 * abs(i), .026),
                          lid_point(.15 * i, .36 - .018 * abs(i), .086), "aurora_capiz", .03)
        petal.rotation_mode = "QUATERNION"
        petal.rotation_quaternion = Quaternion((1, 0, 0), -angle) @ Quaternion((0, 0, 1), sweep)
        petals.append(petal)
    bpy.context.view_layer.update()
    capiz = join(petals, "CapizFan")
    trim_bits = [
        bevel_box("Foot band", (1.88, 1.52, .075), (0, 0, .105), "aurora_brass", .032),
        bevel_box("Deck rim", (1.85, 1.47, .064), (0, .015, .406), "aurora_brass", .03),
        bevel_box("Lock plate", (.31, .035, .13), (0, .774, .25), "aurora_brass", .018),
    ]
    trim = join(trim_bits, "BrassTrim")
    deck = bevel_box("Inset deck", (1.65, 1.26, .055), (0, .03, .445), "aurora_steel", .035)
    seat = lathe("Crystal seat", [(0, .46), (.30, .46), (.31, .51), (.26, .55),
                                 (.225, .55), (.20, .49), (0, .49)], steps=28)
    finish(seat, "Crystal seat", "aurora_steel")
    seat.location.y = .22
    comb = [bevel_box("Comb tine", (.034, .26, .035), (-.69 + i * .065, -.18, .49),
                      "aurora_steel", .01) for i in range(6)]
    mechanism = join([deck, seat, *comb], "Mechanism")
    key_bits = [
        bevel_box("Key spindle", (.075, .11, .072), (.59, .752, .31), "aurora_key", .025),
        bevel_box("Key bow", (.33, .05, .11), (.59, .815, .31), "aurora_key", .025),
    ]
    key = join(key_bits, "WindKey")
    crystal = radial("Crystal1", [(0, .16), (.11, .255), (.48, .24), (.72, .085), (.755, .025)], 8)
    crystal.location = (0, .22, .49)
    finish(crystal, "Crystal1", "aurora_crystal", smooth=False)
    metal_material(crystal, "aurora_crystal", .30, .25)
    metal_material(trim, "aurora_brass", .62, .31)
    metal_material(key, "aurora_key", .62, .31)
    return [case, lid, capiz, trim, mechanism, key, crystal]


def render_phone(path, width, crystal):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    shading = scene.display.shading
    shading.light = "STUDIO"
    shading.color_type = "MATERIAL"
    shading.show_cavity = True
    shading.cavity_type = "BOTH"
    shading.background_type = "WORLD"
    scene.world = bpy.data.worlds.new("Bench Preview")
    scene.world.color = (.16, .19, .22)
    camera_data = bpy.data.cameras.new("Bench1 front-above")
    camera = bpy.data.objects.new("Bench1 front-above", camera_data)
    scene.collection.objects.link(camera)
    camera.location = (0, 5.775, 4.62)
    camera.rotation_euler = (Vector((0, 0, .53)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera_data.lens = 62
    scene.camera = camera
    scene.render.resolution_x = width
    scene.render.resolution_y = 381
    scene.render.resolution_percentage = 100
    crystal.hide_render = width == 750
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    crystal.hide_render = False


def main():
    destination = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
    paths = [destination / name for name in (
        "CrystalMusicBox.glb", "CrystalMusicBox-Bench1-640x381.png",
        "CrystalMusicBox-Bench1-750x381-empty-socket.png")]
    if any(path.exists() for path in paths):
        raise FileExistsError("One or more pilot output files already exist")
    destination.mkdir(exist_ok=True)
    reset_scene()
    parts = make_parts()
    for part in parts:
        material = part.data.materials[0]
        part.data.materials.clear()
        part.data.materials.append(material)
        for polygon in part.data.polygons:
            polygon.material_index = 0
    bpy.context.view_layer.update()
    depths = [(part.matrix_world @ vertex.co).y for part in parts for vertex in part.data.vertices]
    depth_center = (min(depths) + max(depths)) / 2
    for part in parts:
        part.location.y -= depth_center
    bpy.context.view_layer.update()
    corners = [part.matrix_world @ vertex.co for part in parts for vertex in part.data.vertices]
    lower = tuple(min(point[i] for point in corners) for i in range(3))
    upper = tuple(max(point[i] for point in corners) for i in range(3))
    print("MESH_COUNTS", [(part.name, triangle_count([part])) for part in parts])
    print("BLENDER_EXTENTS_XYZ", lower, upper)
    export_glb(str(paths[0]), parts)
    render_phone(paths[1], 640, parts[-1])
    render_phone(paths[2], 750, parts[-1])


if __name__ == "__main__":
    main()
