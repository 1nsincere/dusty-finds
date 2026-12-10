"""Build the three remaining Mythic and Secret model candidates for review."""
import math
import runpy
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


def sculpt(name, outline, depth, color, bevel=.015):
    """Extrude a front silhouette. Coordinates are (x, z), front is +Y."""
    depth_back, depth_front = depth
    vertices = [(x,y,z) for y in depth for x,z in outline]
    n = len(outline)
    faces = [tuple(range(n)), tuple(reversed(range(n,2*n)))]
    faces += [(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)]
    return mesh_object(name, vertices, faces, color, bevel)


def mesh_object(name, vertices, faces, color, bevel=0, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    # Recalculate outward normals on closed meshes before the bevel.
    import bmesh
    topology = bmesh.new()
    topology.from_mesh(data)
    bmesh.ops.recalc_face_normals(topology, faces=list(topology.faces))
    topology.to_mesh(data)
    topology.free()
    return finish(obj, name, color, bevel=bevel, smooth=smooth)


def arc(name, center, radius, width, height, start, end, color, steps=24, notch=0):
    """Beveled-section arc, with an optional radial indexing tab."""
    points = []
    for i in range(steps+1):
        t = i/steps
        a = math.radians(start+(end-start)*t)
        tab = notch*max(0,1-abs(t-.72)*17)
        for j in range(8):
            p = math.tau*j/8
            r = radius + width*math.cos(p) + tab
            points.append((r*math.cos(a), height*math.sin(p), r*math.sin(a)))
    faces = [tuple(reversed(range(8)))]
    for i in range(steps):
        for j in range(8):
            b = 8*i
            k = (j+1)%8
            faces.append((b+j,b+k,b+8+k,b+8+j))
    faces.append(tuple(range(8*steps,8*steps+8)))
    obj = mesh_object(name,points,faces,color,smooth=True)
    obj.location = center
    return obj


def curve(name, points, radii, thickness, color):
    return finish(tube(name, points, radii, bevel=thickness, resolution=9),
                  name, color)


def dial_marks(center, radius):
    x,y,z = center
    marks = []
    for i in range(12):
        a = i*math.tau/12
        reach = .095 if i%3==0 else .06
        shape = [(-.025,0),(.025,0),(.015,reach),(-.015,reach)]
        outline = [(x+u*math.cos(a)+(radius+v)*math.sin(a),
                    z-u*math.sin(a)+(radius+v)*math.cos(a)) for u,v in shape]
        marks.append(sculpt("Dial index",outline,(y,y+.018),"bronze",0))
    return grouped(marks,"DialMarks")


def tray_hand(name, kind, p, color):
    outlines = {
        "spear":[(-.048,-.12),(.048,-.12),(.027,-.025),(.067,.06),(0,.20),(-.067,.06),(-.027,-.025)],
        "fork":[(-.046,-.12),(.046,-.12),(.047,.015),(.106,.115),(.067,.147),(0,.075),
                (-.067,.147),(-.106,.115),(-.047,.015)],
        "spade":[(-.071,-.13),(.071,-.13),(.03,-.045),(.057,.024),(.056,.145),
                 (-.056,.145),(-.057,.024),(-.03,-.045)],
    }
    part = sculpt(name,outlines[kind],(-.026,.026),color,.009)
    part.location = p
    return part


def clock(revision):
    foot = block("Foot",(1.82,.95,.20),(0,0,.125),"dark",.065)
    case = disk("ClockCase",.568,.21,(-.12,-.09,.90),"bronze",36)
    dial = disk("Dial",.507,.045,(-.12,.030,.90),"ivory",36)
    bezel = arc("BrassBezel",(-.12,.059,.90),.535,.038,.038,0,360,"brass",32)
    markers = dial_marks((-.12,.059,.90),.407)
    tip = (.32,-.030,.24)
    neck = (.58,.003,1.57)
    body = curve("Dragon spine",[tip,(.64,-.038,.32),(.81,-.045,.65),(.76,-.03,1.02),
                                 (.55,-.005,1.31),neck,(.36,.022,1.72)],
                 [.22,.48,.77,.94,.89,1.13,1.23],.122,"jade")
    head_profile = [(.25,1.70),(.35,1.83),(.51,1.87),(.64,1.80),(.69,1.67),
                    (.64,1.58),(.48,1.51),(.39,1.54),(.31,1.53),(.17,1.59),
                    (.17,1.65),(.27,1.64)]
    if revision==2:
        head_profile[8:]=[(.27,1.52),(.11,1.59),(.12,1.655),(.25,1.652)]
    head = sculpt("Dragon head",head_profile,(-.105,.13),"jade",.037)
    crest = sculpt("SweptCrest",[(.43,1.80),(.54,1.91),(.77,1.98),(.66,1.85),
                                 (.80,1.862),(.64,1.74),(.56,1.74)],(-.044,.049),"patina",.018)
    vein = curve("MineralVein",[(.67,.025,.39),(.77,.053,.64),(.746,.08,.88),(.63,.072,1.12),
                                (.55,.085,1.313),(.58,.105,1.50)],
                 [.34,.72,.70,.58,.50,.20],.023 if revision==1 else .030,"patina")
    eye = sculpt("InsetEye",[(.36,1.716),(.43,1.765),(.49,1.72),(.42,1.69)],
                 (.129,.153),"brass",.009)
    mouth = sculpt("JawCut",[(.16,1.621),(.29,1.596),(.40,1.626),(.29,1.613)],
                  (.130,.143),"dark",0)
    key = grouped([disk("Key base",.078,.078,(-.70,.17,.38),"brass",16),
                   block("Key tabs",(.21,.048,.065),(-.70,.225,.38),"brass",.016)],"WindKey")
    fixed = tray_hand("FixedHand","spade",(-.008,.089,.90),"bronze")
    fixed.rotation_euler.y=math.pi/2
    piece = tray_hand("Hand1","spear",(-.12,.12,1.015),"brass")
    feet = grouped([block("Corner shoe",(.23,.32,.084),(x,.31,.192),"brass",.027)
                    for x in (-.75,.74)],"BrassFittings")
    saddle = [block("Clock saddle",(.18,.225,.25),(x,-.065,.302),"bronze",.034)
              for x in (-.37,.12)] if revision==2 else []
    if saddle:
        saddle = [grouped(saddle,"ClockSaddle")]
    return [foot,case,dial,bezel,markers,body,head,crest,vein,eye,mouth,key,fixed,piece,feet,*saddle], [
        tray_hand("DecoyA","fork",(-.42,.67,.31),"brass"),
        tray_hand("DecoyB","spade",(.42,.67,.31),"brass")]


def idol(revision):
    foot=block("StonePlinth",(1.89,1.08,.28),(0,0,.165),"stone",.074)
    if revision==2:
        foot.scale.y=.92
    outer=arc("BrokenBronzeArc",(-.12,0,.99),.69,.122,.098,126,344,"bronze",43)
    shard=arc("DetachedArc",(.026,-.012,1.035),.712,.080,.074,5,65,"brass",14)
    bridge=sculpt("CorrodedSpur",[(-.46,.28),(-.27,.243),(.34,.264),(.25,.41),
                                  (.22,.75),(.07,1.10),(-.088,1.07),(-.11,.66),(-.38,.54)],
                   (-.12,.125),"bronze",.023)
    seam=arc("VerdigrisSeam",(-.12,.090,.99),.688,.021 if revision==1 else .034,.024,153,307,"patina",29)
    marks=[]
    for i in range(6):
        angle=math.radians(139+25*i)
        u=math.cos(angle)
        v=math.sin(angle)
        x,z=-.12+.74*u,.99+.74*v
        marks.append(sculpt("Inset mark",[(x-.06*u,z-.06*v),(x-.042*v,z+.042*u),
                                          (x+.043*u,z+.043*v),(x+.042*v,z-.042*u)],
                            (.091,.105),"patina",.006))
    glyphs=grouped(marks,"RecessMarks")
    mount=arc("GemBezel",(.144,.156,.991),.234,.041,.042,0,360,"bronze",26)
    claws=grouped([bead("Bezel stop",.063,(.144+.251*math.cos(a),.168,.991+.251*math.sin(a)),
                         (1,.7,1),"brass",8,4) for a in (.34,2.43,4.46)],"GemStops")
    gem=bead("Gem1",.229,(.144,.22,.991),(1,.65,1),"coral",10,6)
    fragments=grouped([sculpt("Fracture plane",poly,(-.060,.061),"brass",.012) for poly in (
        [(-.48,1.49),(-.59,1.666),(-.70,1.53),(-.66,1.385)],
        [(.477,.60),(.621,.654),(.633,.754),(.499,.753)],
        [(.342,1.57),(.421,1.676),(.537,1.559),(.463,1.493)])],"FracturePlanes")
    backing = [sculpt("CorrodedBacking",[(.44,.62),(.55,.68),(.68,1.086),
                                          (.755,1.14),(.66,.91),(.59,.62)],
                      (-.110,-.060),"patina",.014)] if revision==2 else []
    return [foot,outer,shard,bridge,seam,glyphs,mount,claws,fragments,*backing,gem], []


def astrolabe(revision):
    stand=block("Stand",(1.91,1.04,.213),(0,0,.132),"bronze",.058)
    disk_center=(-.245,.034,.968)
    rim=arc("OuterGimbal",(.055,-.035,1.045),.792,.055,.052,0,360,"brass",36)
    rim.rotation_euler.z=-.42 if revision==2 else -.30
    yoke=arc("RearOffsetYoke",(-.031,-.14,1.044),.708,.061,.054,198,497,"bronze",33)
    yoke.rotation_euler.z=.62
    plate=disk("IndigoStarPlate",.454,.082,disk_center,"indigo",34)
    plate_rim=arc("PlateBinding",(-.245,.061,.968),.458,.027,.021,0,360,"bronze",28)
    stars=dial_marks((-.245,.082,.968),.287)
    stars.name="StarInlay"
    focal=sculpt("NorthStar",[(-.267,1.14),(-.223,1.14),(-.216,1.004),(-.088,.975),
                              (-.215,.95),(-.246,.81),(-.278,.951),(-.397,.975),(-.272,1.006)],
                  (.084,.097),"ivory",.003)
    stanchions=grouped([sculpt("Yoke supports",poly,(-.112,.134),"bronze",.023) for poly in (
          [(-.77,.23),(-.55,.23),(-.471,.482),(-.65,.522)],
          [(.41,.23),(.63,.23),(.698,.507),(.568,.543)])],"YokeSupports")
    spindles=grouped([disk("Pivot cap",.111,.101,p,"brass",16) for p in (
        (-.675,.037,1.003),(.709,.065,1.081))],"PivotCaps")
    key=grouped([disk("Winding boss",.088,.099,(.741,.185,.37),"brass",18),
                 block("Wind grip",(.24,.048,.065),(.741,.233,.37),"brass",.016)],"WindKey")
    fixed=arc("FixedOuterRim",(-.225,.097,1.033),.543,.028,.023,120,266,"bronze",17)
    sleeve=block("IndexSeat",(.113,.095,.15),(.295,.113,1.127),"brass",.024)
    ring_part=arc("Ring1",(-.180,.140,1.037),.52,.032,.032,21,335,"brass",29,notch=.116)
    decoys=[arc("DecoyA",(-.57,.67,.62),.435,.042,.034,18,282,"brass",23),
            arc("DecoyB",(.56,.67,.62),.410,.054,.041,0,360,"brass",24)]
    return [stand,rim,yoke,plate,plate_rim,stars,focal,stanchions,spindles,key,fixed,sleeve,ring_part],decoys


VIEWS = {
    "thumbnail": (96,96,(1.8,8.1,3.7),.98,42),
    "tight-thumbnail": (96,96,(1.8,8.1,3.7),.98,105),
    "shelf": (400,260,(2.6,8.6,3.5),.93,58),
    "pedestal": (400,260,(2.6,8.6,3.5),.38,54),
    "close": (640,381,(0,5.78,4.62),1.00,53),
    "bench-empty": (750,381,(0,5.78,4.62),1.00,53),
    "tray-grayscale": (600,250,(0,5.78,2.1),.95,60),
}


def render(path, view):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    shade = scene.display.shading
    shade.color_type = "SINGLE" if view=="tray-grayscale" else "MATERIAL"
    shade.single_color = (.69,.69,.69)
    shade.show_cavity = True
    shade.cavity_type = "BOTH"
    scene.world = bpy.data.worlds.new("Backdrop")
    scene.world.color = (.17,.20,.23)
    shade.background_type = "WORLD"
    camera_data = bpy.data.cameras.new("Bench preview")
    camera = bpy.data.objects.new("Bench preview", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    width,height,eye,target,lens=VIEWS[view]
    camera.location = eye
    camera.rotation_euler = (Vector((0,0,target)) - camera.location).to_track_quat("-Z","Y").to_euler()
    camera_data.lens = lens
    if view in {"shelf","pedestal"}:
        block("Display pad",(2,2,.13),(0,0,-.065),"oak")
        if view=="shelf":
            for x in (-2.5,2.5):
                block("Neighbor pad",(2,2,.13),(x,0,-.065),"oak")
        else:
            block("Pedestal",(1.62,1.6,1.31),(0,0,-.78),"cream")
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def render_candidate(output, name, build, repair, baseline=False):
    for view in VIEWS:
        if view=="tray-grayscale" and name=="SunIdol":
            continue
        reset_scene()
        parts, decoys = build()
        bpy.context.view_layer.update()
        if view=="close":
            vertices = [p.matrix_world @ v.co for p in parts for v in p.data.vertices]
            low, high = ([f(v[i] for v in vertices) for i in range(3)] for f in (min,max))
            extent = [round(b-a,4) for a,b in zip(low,high)]
            assert extent[0] <= 2.2 and extent[1] <= 2.2
            counts = [(p.name,triangle_count([p])) for p in parts+decoys]
            print("CHECK",name,"XYZ",extent,"GROUND",round(low[2],4),
                  "TRIANGLES",sum(n for _,n in counts),counts)
            if not baseline:
                export_glb(str(output/(name+".glb")),parts+decoys)
        replace_part=next(part for part in parts if part.name==repair)
        for prop in decoys:
            prop.hide_render = True
        if view=="bench-empty":
            replace_part.hide_render=True
        if view=="tray-grayscale":
            for part in parts:
                part.hide_render=True
            for part,x in zip([decoys[0],replace_part,decoys[1]],(-1.40,0,1.40)):
                part.hide_render=False
                part.rotation_euler=(0,0,0)
                part.location=(x,0,.95)
        render(output/f"{view}.png",view)


def main():
    output, name, mode = sys.argv[sys.argv.index("--")+1:]
    output=Path(output)
    output.mkdir()
    builders = {"JadeDragonClock":(clock,"Hand1"),"SunIdol":(idol,"Gem1"),
                "Astrolabe":(astrolabe,"Ring1")}
    builder, repair = builders[name]
    if mode=="baseline":
        archive=output.parents[1]/"baseline"/"mythic_secret_pilots.py"
        baseline_builder=runpy.run_path(str(archive))[builder.__name__]
        render_candidate(output,name,baseline_builder,repair,baseline=True)
    else:
        revision=int(mode)
        render_candidate(output,name,lambda:builder(revision),repair)


if __name__ == "__main__":
    main()
