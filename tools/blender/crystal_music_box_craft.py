"""Aurora static craftsmanship revision. Earlier Blender sources stay intact."""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy
import crystal_music_box_redesign as baseline
from crystal_music_box import bevel_box
from common import PALETTE, export_glb, finish, material, reset_scene, triangle_count

PALETTE.update(aurora_indigo="454D96", aurora_violet="8170B7", aurora_ice="9DB7E3",
               aurora_seam="D8E1F1", aurora_pearl="E9D4AD", aurora_ivory="F4E9CE",
               aurora_mist="BACBD0")


def mesh(name, vertices, faces, color, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    return finish(obj, name, color, smooth=smooth)


def crystal(pass_number, center):
    count = 7
    vertices = []
    # Fixed seating datum, with deliberately skewed crown and alternating tall facets.
    for layer, (height, radius) in enumerate(((0, .151), (.15, .24), (.48,.225), (.64,.12))):
        for i in range(count):
            a = math.tau*i/count + (.13 if layer == 3 else .05)
            radial = radius * (1 + .11 * math.sin(3*a))
            z = height + (0 if layer == 0 else math.sin(a+.4)*(.025 if layer<3 else .072))
            vertices.append((radial*math.cos(a)+(layer*.015 if pass_number==2 else 0),
                             radial*math.sin(a)-layer*.009,z))
    vertices.append((.11 if pass_number==2 else .064, -.06, .755))
    faces = [tuple(reversed(range(count)))]
    for row in range(3):
        for i in range(count):
            a, b = row*count+i, row*count+(i+1)%count
            if row == 1 and i in (1,2,3):
                faces.extend(((a,b,a+count),(b,b+count,a+count)))
            else:
                faces.append((a,b,b+count,a+count))
    faces.extend((3*count+i,3*count+(i+1)%count,4*count) for i in range(count))
    # These narrow, opaque insets sit in the forward facets and travel with the repair mesh.
    accents = []
    for indices in ((9,10,16),(10,17,16)):
        a,b,c = [vertices[i] for i in indices]
        midpoint = tuple((b[j]+c[j])*.5 for j in range(3))
        start=len(vertices)
        vertices.extend([(a[0]*.78+midpoint[0]*.22,a[1]*.78+midpoint[1]*.22+.002,a[2]*.78+midpoint[2]*.22),
                         (a[0]*.18+midpoint[0]*.82,a[1]*.18+midpoint[1]*.82+.002,a[2]*.18+midpoint[2]*.82),
                         (a[0]*.39+b[0]*.15+midpoint[0]*.46,a[1]*.39+b[1]*.15+midpoint[1]*.46+.002,a[2]*.39+b[2]*.15+midpoint[2]*.46)])
        accents.append((start,start+1,start+2))
    obj=mesh("Crystal1",vertices,faces+accents,"aurora_crystal")
    for color in ("aurora_violet","aurora_indigo","aurora_ice","aurora_seam"):
        obj.data.materials.append(material(color,color))
    for i,p in enumerate(obj.data.polygons):
        p.material_index = (4 if i>=len(faces) else (0,1,2,0,3,1,2)[i%7])
    obj.location=center
    return obj


def cradle(pass_number):
    claws=[]
    for angle in (.58,2.57,4.71):
        vertices=[]
        profiles=[(.33,.471,.053),(.314,.515,.049),(.283,.58,.037),(.267,.66,.025),(.247,.73,.010)]
        if pass_number==2:
            profiles[-1]=(.242,.699,.009)
        for radius,height,width in profiles:
            for i in range(6):
                a=math.tau*i/6
                cross=width*math.cos(a)
                r=radius+width*.63*math.sin(a)
                vertices.append((r*math.cos(angle)-cross*math.sin(angle),
                                 .3476+r*math.sin(angle)+cross*math.cos(angle),height))
        faces=[tuple(reversed(range(6)))]
        faces.extend((row*6+i,row*6+(i+1)%6,(row+1)*6+(i+1)%6,(row+1)*6+i)
                     for row in range(4) for i in range(6))
        faces.append(tuple(range(24,30)))
        claws.append(mesh("Curved brass support",vertices,faces,"aurora_brass",True))
    result=baseline.merge(claws,"CrystalClaws")
    baseline.clean_material_slots(result)
    return result


def fitted_capiz():
    panels=[]
    for i in range(7):
        a=-1.18+2.36*i/7
        b=-1.18+2.36*(i+1)/7
        def edge(angle):
            phase=(angle+1.18)*7/2.36
            return (.655+.054*math.sin(math.pi*(phase%1)))*.90
        outline=baseline.fan_outline(a+.008,b+.009,.155,edge,3)
        shade=("aurora_pearl","aurora_capiz","aurora_ivory")[i%3]
        panel=baseline.relief("Fitted capiz",outline,.016,.037+.004*(i%2),shade,0)
        panel.location.y += .1276
        panels.append(panel)
    return baseline.merge(panels,"CapizFan")


def celestial_inlay():
    points=[]
    for i in range(8):
        a=math.tau*i/8
        inside=.393
        outside=.535 if i%2==0 else .477
        radial_y=math.sin(a)
        if radial_y > 0:
            outside=min(outside,.420/radial_y)
        radial=(math.cos(a),math.sin(a))
        across=(-radial[1],radial[0])
        points.extend([(r*radial[0]+w*across[0],.3476+r*radial[1]+w*across[1],.476)
                       for r,w in ((inside,-.022),(outside,0),(inside,.022))])
    rays=mesh("CelestialInlay",points,[(i,i+1,i+2) for i in range(0,len(points),3)],"aurora_mist")
    return rays


def make_revision(pass_number):
    parts=baseline.make(2)
    # Keep the assembled seating datum and the case envelope from the checkpoint.
    center=parts[-1].location.copy()
    keep=[]
    for obj in parts:
        if obj.name in {"CapizFan","CrystalClaws","Crystal1"}:
            bpy.data.objects.remove(obj,do_unlink=True)
        else:
            keep.append(obj)
    if pass_number==2:
        # A wider outline leaves more pearl visible around the crown.
        lid=next(obj for obj in keep if obj.name=="OpenLid")
        lid.scale.x=1.065
    capiz=fitted_capiz()
    if pass_number==2:
        capiz.scale.x=1.065
    fittings=[]
    for side in (-1,1):
        fitting=bevel_box("Corner shoe",(.185,.20,.086),(side*.844,.835,.40),"aurora_brass",.028)
        fittings.append(fitting)
    edge=baseline.merge(fittings,"CornerFittings")
    baseline.clean_material_slots(edge)
    return keep+[capiz,cradle(pass_number),celestial_inlay(),edge,crystal(pass_number,center)]


def main():
    output=Path(sys.argv[sys.argv.index("--")+1]).resolve()
    output.mkdir()
    versions=(("original",lambda:baseline.make(0)),("first-redesign",lambda:baseline.make(2)),
              ("revision-1",lambda:make_revision(1)),("revision-2",lambda:make_revision(2)))
    views=(("thumbnail",(96,96)),("shelf",(400,260)),("pedestal",(400,260)),("close",(640,381)),
           ("bench-empty",(750,381)))
    for label, builder in versions:
        for view,size in views:
            reset_scene()
            parts=builder()
            bpy.context.view_layer.update()
            if view=="close" and label.startswith("revision"):
                vertices=[p.matrix_world@v.co for p in parts for v in p.data.vertices]
                extents=[(round(min(v[i] for v in vertices),4),round(max(v[i] for v in vertices),4)) for i in range(3)]
                print("REVIEW",label,extents,[(p.name,triangle_count([p])) for p in parts])
                export_glb(str(output/f"CrystalMusicBox-{label}.glb"),parts)
            if view=="bench-empty":
                parts[-1].hide_render=True
            baseline.render(output/f"{label}-{view}.png",size,view)


if __name__=="__main__":
    main()
