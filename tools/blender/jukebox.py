"""Jukebox: standalone Blender model for Dusty Finds. Owner: Dwayne (Dev 2).
Uses unchanged common.py; exports only this item's meshes. Studio wrapping/gameplay are separate.
"""
import os, sys, json, math
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Vector
from common import (reset_scene, lathe, tube, torus, sphere, box, join, finish,
                    metal_material, triangle_count, export_glb, OUT_MODELS, OUT_PREVIEWS)
REVISION = 3
ITEM_ID = "Jukebox"
reset_scene()
os.makedirs(OUT_MODELS, exist_ok=True)
os.makedirs(OUT_PREVIEWS, exist_ok=True)
parts = []
def add(obj, name, color, sub=0, bevel=0):
    finish(obj, name, color, bevel=bevel, subsurf=sub)
    parts.append(obj)
    return obj
def block(name, size, pos, color, bevel=0.04):
    obj=box(name,size)
    if bevel:
        mod=obj.modifiers.new("SoftEdges","BEVEL");mod.width=bevel;mod.segments=2 if REVISION==1 else 6
        bpy.context.view_layer.objects.active=obj;bpy.ops.object.modifier_apply(modifier=mod.name)
    obj=add(obj,name,color)
    obj.location=pos
    return obj
def ball(name, radius, pos, color, scale=(1,1,1), seg=24, rings=12):
    obj=add(sphere(name, radius, scale=scale, segments=seg, rings=rings),name,color)
    obj.location=pos
    return obj
def turned(name, profile, color, steps=32, sub=0):
    return add(lathe(name,profile,steps=steps),name,color,sub=sub)
def ring(name, radius, thickness, pos, color, rotation=(0,0,0), steps=32):
    return add(torus(name,radius,thickness,location=pos,rotation=rotation,major_seg=steps,minor_seg=8),name,color)
def pipe(name, points, color, thickness=0.045):
    return add(tube(name,points,[1]*len(points),bevel=thickness,resolution=20),name,color)
def grouped(name, objects, color):
    return add(join(objects,name),name,color)
def glass(obj, rough=0.12):
    material=obj.data.materials[0]
    bsdf=material.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Transmission Weight"].default_value=0.92
    bsdf.inputs["Roughness"].default_value=rough
    bsdf.inputs["IOR"].default_value=1.45
    return obj
def cylinder_face(name, radius, depth, pos, color, axis="X", steps=40):
    obj=turned(name,[(0,-depth/2),(radius,-depth/2),(radius,depth/2),(0,depth/2)],color,steps=steps)
    obj.location=pos
    if axis=="X": obj.rotation_euler[1]=math.pi/2
    elif axis=="Y": obj.rotation_euler[0]=math.pi/2
    return obj

block("Cabinet",(0.65,1.48,1.30),(0,0,0.68),"oak",0.15)
arch=lathe("arch",[(0.50,-0.03),(0.70,-0.03),(0.76,0.03),(0.74,0.14),(0.55,0.14),(0.50,-0.03)],steps=48)
arch.rotation_euler[1]=math.pi/2;arch.location=(0.12,0,1.28)
add(arch,"Arch top","mustard")
block("Glass",(0.03,1.04,0.75),(0.37,0,1.11),"navy",0.08)
record=turned("Record",[(.035,-.018),(.25,-.018),(.27,-.008),(.27,.008),(.25,.018),(.15,.018),(.14,.025),(.035,.025),(.035,-.018)],"black",steps=48);record.rotation_euler[1]=math.pi/2;record.location=(.41,0,1.14)
grill=[]
for y in [-0.48,-0.32,-0.16,0,0.16,0.32,0.48]:
    grill.append(box("grill",(0.055,0.035,0.48),location=(0.37,y,0.40)))
for obj in grill:finish(obj,obj.name,"black",bevel=.008)
grouped("Speaker",grill,"black")
pts=[(0.43,-0.62,0.26),(0.43,-0.62,1.22),(0.43,-0.43,1.66),(0.43,0,1.85),(0.43,0.43,1.66),(0.43,0.62,1.22),(0.43,0.62,0.26)]
pipe("Neon tubes",pts,"terracotta",0.035)

# Second pass: close the arch backing and shape the display to the cabinet.
cabinet=next(p for p in parts if p.name=="Cabinet");parts.remove(cabinet)
back=lathe("arch backing",[(0,-.30),(.68,-.30),(.68,.30),(0,.30)],steps=48)
back.rotation_euler[1]=math.pi/2;back.location=(0,0,1.28)
grouped("Cabinet",[cabinet,back],"oak")
panel=next(p for p in parts if p.name=="Glass");parts.remove(panel);bpy.data.objects.remove(panel,do_unlink=True)
outline=[(-.50,.74),(.50,.74)]+[(.50*math.cos(i*math.pi/24),1.34+.50*math.sin(i*math.pi/24)) for i in range(25)]
n=len(outline);verts=[(x,y,z) for x in [.36,.395] for y,z in outline]
faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
me=bpy.data.meshes.new("Glass");me.from_pydata(verts,[],faces);panel=bpy.data.objects.new("Glass",me);bpy.context.collection.objects.link(panel)
add(panel,"Glass","navy",bevel=.012)
for poly in panel.data.polygons:
    if abs(poly.normal.x)>.9:poly.use_smooth=False
neon=next(p for p in parts if p.name=="Neon tubes")
bsdf=neon.data.materials[0].node_tree.nodes.get("Principled BSDF")
bsdf.inputs["Emission Color"].default_value=bsdf.inputs["Base Color"].default_value
bsdf.inputs["Emission Strength"].default_value=2

# Replace the full-ring trim with a capped semicircular arch.
arch=next(p for p in parts if p.name=="Arch top");parts.remove(arch);bpy.data.objects.remove(arch,do_unlink=True)
profile=[(.32,.55),(.32,.73),(.335,.76),(.37,.76),(.39,.73),(.39,.55),(.37,.53),(.335,.53)]
steps=36;n=len(profile);verts=[]
for i in range(steps+1):
    a=i*math.pi/steps
    verts.extend((x,r*math.cos(a),1.28+r*math.sin(a)) for x,r in profile)
faces=[]
for i in range(steps):
    for j in range(n):faces.append((i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j))
faces.extend([tuple(range(n-1,-1,-1)),tuple(steps*n+j for j in range(n))])
me=bpy.data.meshes.new("Arch top");me.from_pydata(verts,[],faces);arch=bpy.data.objects.new("Arch top",me);bpy.context.collection.objects.link(arch)
add(arch,"Arch top","mustard")
for poly in arch.data.polygons:
    if len(poly.vertices)>4:poly.use_smooth=False

# Explicit mesh list excludes all preview scenery. Report counts after modifiers, exactly as exported.
assert len(parts) <= 60
assert len({p.name for p in parts}) == len(parts)
counts={p.name:triangle_count([p]) for p in parts}
total=sum(counts.values())
assert all(n<=20000 for n in counts.values()), "20k per-mesh hard limit exceeded"
if total>5000:
    # Preserve curved silhouettes with a bounded reduction; final preview must still be inspected.
    ratio=4700/total
    for obj in parts:
        bpy.context.view_layer.objects.active=obj
        obj.select_set(True)
        mod=obj.modifiers.new("Budget","DECIMATE");mod.ratio=ratio
        bpy.ops.object.modifier_apply(modifier=mod.name)
        obj.select_set(False)
    counts={p.name:triangle_count([p]) for p in parts};total=sum(counts.values())
bpy.context.view_layer.update()
verts=[p.matrix_world @ v.co for p in parts for v in p.data.vertices]
lower=[min(v[i] for v in verts) for i in range(3)]
upper=[max(v[i] for v in verts) for i in range(3)]
dims=[upper[i]-lower[i] for i in range(3)]
# Normalize only uniformly, including transforms, to fit the shelf footprint without flattening the model.
width=max(dims[0],dims[1])
factor=1.9/width
for obj in parts:
    obj.location*=factor;obj.scale*=factor
    bpy.context.view_layer.objects.active=obj;obj.select_set(True)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);obj.select_set(False)
bpy.context.view_layer.update()
verts=[p.matrix_world @ v.co for p in parts for v in p.data.vertices]
lower=[min(v[i] for v in verts) for i in range(3)]
upper=[max(v[i] for v in verts) for i in range(3)]
dims=[upper[i]-lower[i] for i in range(3)]
assert 1.6<=max(dims[0],dims[1])<=2.2
suffix="_v1" if REVISION==1 else ""
basename=ITEM_ID+suffix
export_glb(os.path.join(OUT_MODELS,basename+".glb"),parts)
# Kettle-style soft studio lighting, smaller first-pass render for efficient silhouette review.
scene=bpy.context.scene
scene.render.engine="CYCLES";scene.cycles.device="CPU"
scene.cycles.samples=12 if REVISION==1 else 16
scene.cycles.use_denoising=True
scene.render.resolution_x=640 if REVISION==1 else 640
scene.render.resolution_y=640 if REVISION==1 else 640
world=bpy.data.worlds.new("PreviewWorld");world.use_nodes=True
world.node_tree.nodes["Background"].inputs["Color"].default_value=(0.55,0.65,0.80,1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value=0.45
scene.world=world
floor=box("PreviewFloor",(200,200,0.02),location=(0,0,lower[2]-0.02))
finish(floor,"PreviewFloor","cream")
for loc,energy,size in [((3,-4,5),350,4),((-3,2,4),200,3)]:
    data=bpy.data.lights.new("PreviewLight","AREA");data.energy=energy;data.size=size
    obj=bpy.data.objects.new("PreviewLight",data);scene.collection.objects.link(obj);obj.location=loc
    obj.rotation_euler=(Vector((0,0,dims[2]/2))-obj.location).to_track_quat("-Z","Y").to_euler()
data=bpy.data.cameras.new("PreviewCamera");camera=bpy.data.objects.new("PreviewCamera",data)
scene.collection.objects.link(camera);scene.camera=camera
target=Vector(((lower[0]+upper[0])/2,(lower[1]+upper[1])/2,(lower[2]+upper[2])/2))
data.type="ORTHO";data.ortho_scale=max(2.7,dims[2]*1.4)
for view,offset in [("",Vector((4,-6,3.5))),("_side",Vector((5,-1,1.8)))]:
    camera.location=target+offset
    camera.rotation_euler=(target-camera.location).to_track_quat("-Z","Y").to_euler()
    scene.render.filepath=os.path.join(OUT_PREVIEWS,basename+view+".png")
    bpy.ops.render.render(write_still=True)
result={"item":ITEM_ID,"revision":REVISION,"triangles":total,"per_object":counts,
        "dimensions_xyz":dims,"objects":[p.name for p in parts],"glb":os.path.join(OUT_MODELS,basename+".glb")}
with open(os.path.join(OUT_MODELS,basename+"_verification.json"),"w",encoding="utf-8") as f:json.dump(result,f,indent=2)
print("VERIFIED",json.dumps(result),flush=True)

