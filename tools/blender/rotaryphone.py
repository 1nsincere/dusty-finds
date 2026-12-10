"""RotaryPhone: standalone Blender model for Dusty Finds. Owner: Dwayne (Dev 2).
Uses unchanged common.py; exports only this item's meshes. Studio wrapping/gameplay are separate.
"""
import os, sys, json, math
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Vector
from common import (reset_scene, lathe, tube, torus, sphere, box, join, finish,
                    metal_material, triangle_count, export_glb, OUT_MODELS, OUT_PREVIEWS)
REVISION = 2
ITEM_ID = "RotaryPhone"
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
    return add(tube(name,points,[1]*len(points),bevel=thickness,resolution=12),name,color)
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

block("Body",(1.23,1.75,0.45),(0,0,0.27),"teal",0.15)
handsetpieces=[box("grip",(0.28,1.00,0.19),location=(-0.35,0,0.83))]
for y in [-0.65,0.65]:
    handsetpieces.append(sphere("ear",0.25,location=(-0.35,y,0.74),scale=(0.9,1,0.8),segments=24,rings=12))
finish(handsetpieces[0],"grip","black",bevel=.06)
grouped("Handset",handsetpieces,"black")
dial=turned("Dial",[(0.17,-0.025),(0.43,-0.025),(0.46,0.02),(0.42,0.08),(0.17,0.08),(0.17,-0.025)],"mustard",steps=48)
dial.location=(0.23,0,0.53)
cord=[]
for i in range(12):
    a=i*math.pi/2
    cord.append((-.4+0.06*math.cos(a),-0.82-i*0.025,0.68-i*0.035+0.06*math.sin(a)))
pipe("Cord",cord,"black",0.025)

# Second pass: real dial finger holes, rather than first-pass surface marks.
for i in range(10):
    a=i*math.tau/10
    bpy.ops.mesh.primitive_cylinder_add(vertices=20,radius=.056,depth=.35,location=(.23+.32*math.cos(a),.32*math.sin(a),.55))
    cutter=bpy.context.object;bpy.context.view_layer.objects.active=dial
    mod=dial.modifiers.new("FingerHole","BOOLEAN");mod.operation="DIFFERENCE";mod.solver="EXACT";mod.object=cutter
    bpy.ops.object.modifier_apply(modifier=mod.name);bpy.data.objects.remove(cutter,do_unlink=True)
body=next(p for p in parts if p.name=="Body");parts.remove(body);teal=[body]
for y in [-.65,.65]:
    o=box("cradle",(.25,.28,.16),location=(-.35,y,.51));finish(o,"cradle","teal",bevel=.035);teal.append(o)
grouped("Body",teal,"teal")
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

