"""Phase 5 asset authoring. Blender-only; never touches Studio or src.
Run: blender --background --python build_batch.py -- landmarks|neighborhoods|props|businesses
Each asset is exported separately. Existing output files are never overwritten.
"""
import bpy
import json
import math
import sys
from collections import defaultdict
from pathlib import Path
from mathutils import Vector

ROOT = Path(__file__).resolve().parent
PALETTE = {
 "Cream": ("FFF0D6","Concrete",1), "Plaster": ("F2D992","Plaster",1),
 "Rose": ("DEA6A4","Plaster",1), "Sage": ("9FC4B0","Plaster",1),
 "Lilac": ("B7ACCC","Plaster",1), "Terracotta": ("B9684C","ClayRoofTiles",1),
 "Teal": ("397D79","Wood",1), "Wood": ("8B6044","Wood",1),
 "Metal": ("35464A","Metal",1), "Glass": ("9FCBD0","Glass",.35),
 "Capiz": ("F6DFB3","SmoothPlastic",.72), "Leaf": ("50864F","SmoothPlastic",1),
 "Flower": ("CF5795","SmoothPlastic",1), "Bread": ("D39845","SmoothPlastic",1),
 "Orange": ("E7A44E","SmoothPlastic",1), "White": ("F5E7C9","Fabric",1),
 "Silver": ("A6B2B8","Metal",1), "Rubber": ("35414A","Rubber",1),
 "RestaurantRed": ("CA4945","Plaster",1), "MarketGreen": ("3C8D54","Plaster",1)
}
groups = None
mats = None

def reset():
 global groups, mats
 bpy.ops.wm.read_factory_settings(use_empty=True)
 groups=defaultdict(list); mats={}
 for name,(hx,roblox,alpha) in PALETTE.items():
  values=[int(hx[i:i+2],16)/255 for i in (0,2,4)]
  linear=lambda n:n/12.92 if n<=.04045 else ((n+.055)/1.055)**2.4
  rgba=tuple(linear(n) for n in values)+(alpha,)
  m=bpy.data.materials.new(name); m.diffuse_color=rgba; m.use_nodes=True
  p=m.node_tree.nodes.get("Principled BSDF")
  p.inputs["Base Color"].default_value=rgba; p.inputs["Alpha"].default_value=alpha
  p.inputs["Roughness"].default_value=.8
  if alpha<1:m.surface_render_method="DITHERED"
  mats[name]=m

def add(o,mat):
 o.data.materials.clear(); o.data.materials.append(mats[mat]); groups[mat].append(o)
 return o

def box(name,size,loc,mat,bevel=0):
 bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
 o=bpy.context.object; o.name=name; o.dimensions=size
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 if bevel:
  mod=o.modifiers.new("SoftEdges","BEVEL"); mod.width=bevel; mod.segments=1
  bpy.ops.object.modifier_apply(modifier=mod.name)
 return add(o,mat)

def cylinder(name,radius,depth,loc,mat,axis="Z",vertices=12):
 rotation=(0,math.pi/2,0) if axis=="X" else ((math.pi/2,0,0) if axis=="Y" else (0,0,0))
 bpy.ops.mesh.primitive_cylinder_add(vertices=vertices,radius=radius,depth=depth,location=loc,rotation=rotation)
 o=bpy.context.object; o.name=name; return add(o,mat)

def ellipsoid(name,scale,loc,mat,segments=10,rings=5):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=segments,ring_count=rings,radius=1,location=loc)
 o=bpy.context.object; o.name=name; o.scale=scale
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 return add(o,mat)

def mesh(name,verts,faces,mat):
 me=bpy.data.meshes.new(name); me.from_pydata(verts,[],faces); me.update()
 o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
 return add(o,mat)

def roof(width,depth,eave,rise,mat="Terracotta"):
 x=width/2;y=depth/2
 return mesh("GableRoof",[(-x,-y,eave),(x,-y,eave),(-x,y,eave),(x,y,eave),(-x,0,eave+rise),(x,0,eave+rise)],
 [(0,1,5,4),(4,5,3,2),(0,4,2),(1,3,5),(0,2,3,1)],mat)

def hip_roof(width,depth,eave,rise):
 x=width/2;y=depth/2
 return mesh("HipRoof",[(-x,-y,eave),(x,-y,eave),(x,y,eave),(-x,y,eave),(0,0,eave+rise)],
 [(0,1,4),(1,2,4),(2,3,4),(3,0,4),(3,2,1,0)],"Terracotta")

def arch(cx,y,bottom,radius,thickness,depth,mat="Cream",steps=16):
 # Semicircular ring with a true open middle.
 for i in range(steps):
  a=i*math.pi/steps;b=(i+1)*math.pi/steps
  verts=[]
  for yy in (y-depth/2,y+depth/2):
   for r,t in ((radius,a),(radius,b),(radius+thickness,b),(radius+thickness,a)):
    verts.append((cx+r*math.cos(t),yy,bottom+r*math.sin(t)))
  mesh("ArchBand",verts,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],mat)

def window(cx,y,z,w,h,arched=False):
 box("CapizPane",(w,.09,h),(cx,y,z),"Capiz")
 for dx in (-w/2,0,w/2):box("WindowStile",(.14,.22,h+.2),(cx+dx,y+.08,z),"Wood")
 for dz in (-h/2,0,h/2):box("WindowRail",(w+.2,.22,.14),(cx,y+.08,z+dz),"Wood")
 if arched:arch(cx,y+.1,z+h/2,w/2,.2,.22)

def letters(text,loc,size=1,mat="Cream"):
 bpy.ops.object.text_add(location=loc,rotation=(math.pi/2,0,math.pi))
 o=bpy.context.object;o.data.body=text;o.data.align_x="CENTER";o.data.size=size
 o.data.extrude=0
 bpy.ops.object.convert(target="MESH");add(bpy.context.object,mat)

def museum():
 # 48-wide portico. Central 12-wide corridor remains open to height 11.
 for x in (-22,-15,-8,8,15,22):
  box("ColumnBase",(1.7,2,.45),(x,0,.225),"Cream",.08)
  cylinder("Column",.52,16.6,(x,0,8.75),"Cream",vertices=12)
  box("ColumnCapital",(1.7,1.7,.5),(x,0,17.3),"Cream",.06)
 box("Entablature",(48,3,1.1),(0,0,18.1),"Cream",.08)
 box("Fascia",(42,.3,1.8),(0,1.7,19.3),"Teal")
 letters("MUSEO NG BAYAN",(0,1.9,18.8),1.25)
 roof(48,4,20.3,3.8)
 for x in (-18.5,-11.5,11.5,18.5):
  window(x,-.55,10.8,4.6,6.2,True)
 # A local craft motif, without a religious or official emblem.
 for x in (-5.5,5.5):
  box("Banner",(.8,.18,4.2),(x,.4,14.1),"Rose")
 arch(0,0,11,6,.35,.6)

def clock_crown():
 # Separate crown only. Existing clock faces and shaft remain in the game.
 for z in (0.3,3.7):box("CrownBand",(16,16,.6),(0,0,z),"Cream",.08)
 for x in (-6.6,6.6):
  for y in (-6.6,6.6):
   box("CornerPost",(.85,.85,6.7),(x,y,3.95),"Cream",.06)
 # Open lantern ring. No clocks or timing scripts duplicated.
 for x in (-6.6,6.6):box("SideLintel",(.85,13.2,.7),(x,0,7.2),"Cream")
 for y in (-6.6,6.6):box("FrontLintel",(13.2,.85,.7),(0,y,7.2),"Cream")
 hip_roof(16,16,7.8,5)
 cylinder("Finial",.16,1.4,(0,0,13.5),"Metal",vertices=8)
 ellipsoid("FinialTip",(.3,.3,.3),(0,0,14.35),"Bread")
 for y in (-6.65,6.65):
  for z in (4.3,6.5):box("LanternRail",(13.2,.15,.12),(0,y,z),"Wood")
  for x in (-4.4,0,4.4):
   box("LanternSlat",(.12,.15,2.1),(x,y,5.4),"Wood")

def depot_canopy():
 # Full-height open platform canopy, no body/floor or train system.
 for x in (-28,-14,14,28):
  for y in (-2.2,2.2):
   box("ColumnFoot",(1.4,1.4,.4),(x,y,.2),"Cream",.08)
   box("CanopyPost",(.65,.65,18.7),(x,y,9.75),"Wood",.05)
 box("CrossBeam",(60,6,1),(0,0,19.5),"Cream")
 roof(62,8,20.2,3.2)
 for x,r,z in ((-21,7,11),(0,14,4),(21,7,11)):
  arch(x,2.3,z,r,.2,.25,steps=16)
 box("DepotSign",(24,.25,2.2),(0,3.2,18.6),"Teal")
 letters("HIMPILAN",(0,3.4,18),1.45)

def warehouse_portal():
 # Wide open loading-front trim. Keep a 7-wide supply approach at local X -21.
 for x in (-25,-16.5,-5.5,5.5,16.5,25):
  box("SteelUpright",(.32,.6,10),(x,0,5),"Metal")
 box("LoadingBeam",(50,1.6,.7),(0,0,10.4),"Metal")
 box("WarehouseFascia",(48,.3,2),(0,.4,12),"Teal")
 letters("BODEGA / SUPPLY",(0,.65,11.4),1.6)
 roof(51,4,13.2,1.4,"Metal")
 for x in (-14,0,14):
  box("BayHood",(10.2,2,.18),(x,.6,9.8),"Cream")
  for dx in (-4.5,4.5):
   box("BayStripe",(.12,.18,6.5),(x+dx,.4,4.5),"Orange")

def house():
 box("Plinth",(15.6,11.6,.4),(0,0,.2),"Cream",.08)
 box("HouseBody",(15,11,15.8),(0,0,8.3),"Rose",.08)
 for z in (1.1,8.2,15.9):box("StoreyBand",(15.5,11.5,.2),(0,0,z),"Cream")
 for x in (-7.3,7.3):box("CornerTrim",(.4,.3,15.8),(x,5.65,8.3),"Cream")
 for z in (4.6,11.6):
  for x in (-4.4,4.4):window(x,5.64,z,4.0,4.6)
 box("HouseDoor",(2.6,.15,5.8),(0,5.64,3.3),"Wood")
 for x in (-1.45,1.45):box("DoorTrim",(.15,.22,6.0),(x,5.78,3.4),"Cream")
 box("DoorLintel",(3.1,.22,.16),(0,5.78,6.45),"Cream")
 box("DoorKnob",(.12,.15,.12),(-.8,5.82,3.2),"Bread")
 box("BalconyFloor",(12,1.9,.25),(0,5.0,9),"Cream")
 box("BalconyRail",(12,.12,.14),(0,5.95,10.8),"Wood")
 for x in range(-6,7):box("Baluster",(.09,.09,1.7),(x,5.95,9.95),"Wood")
 roof(16,12,16.4,3.8)

def sari():
 box("Plinth",(23,19,.4),(0,0,.2),"Cream")
 box("BackWall",(22,.4,9),(0,-8.8,4.9),"Sage")
 for x in (-10.8,10.8):box("SideWall",(.4,17.5,9),(x,0,4.9),"Sage")
 # Open counter front to read as a neighborhood store.
 box("Counter",(18,1.7,3.3),(0,7.8,2.05),"Wood",.05)
 box("Fascia",(22,.3,1.8),(0,9.1,8.5),"Teal")
 letters("TINDAHAN",(0,9.3,7.9),1.4)
 for x in (-10,10):box("FrontPost",(.5,.5,8.5),(x,9,4.65),"Cream")
 roof(24,20,9.4,3.8)
 for x in (-7,-2,3,8):
  for z in (4.4,6.2):
   box("Shelf",(3.2,.6,.15),(x,8.3,z),"Cream")
   for dx in (-.9,0,.9):box("Goods",(.45,.4,.8),(x+dx,8.25,z+.5),"Orange" if int(x)%2 else "Teal")

def fast_food():
 # Approved red-and-cream brand-inspired direction; generic signage, no logo/mascot.
 box("Plinth",(19.6,23.6,.4),(0,0,.2),"Cream",.08)
 box("BackWall",(18.8,.4,8.7),(0,-10.9,4.75),"Cream")
 for x in (-9.2,9.2):box("SideWall",(.4,21.8,8.7),(x,0,4.75),"Cream")
 for x in (-8.7,-2.4,2.4,8.7):box("RedPier",(.6,.65,8.3),(x,11,4.55),"RestaurantRed",.08)
 for x in (-5.6,5.6):
  box("LowerPanel",(5.6,.4,1.7),(x,10.95,1.25),"RestaurantRed")
  box("DiningGlass",(5.6,.08,4.7),(x,11.05,4.5),"Glass")
  for dx in (-2.8,0,2.8):box("WindowStile",(.12,.22,4.9),(x+dx,11.16,4.5),"Metal")
  for z in (2.05,6.95):box("WindowRail",(5.7,.22,.12),(x,11.16,z),"Metal")
  box("MenuPanel",(2.8,.12,1.25),(x,11.27,3.9),"Cream",.04)
  for j in range(3):box("MenuLine",(1.9,.04,.07),(x,11.35,3.6+j*.28),"RestaurantRed")
  cylinder("DiningTable",1.3,.15,(x,8.6,2.8),"Cream",vertices=12)
  cylinder("TablePedestal",.12,2.2,(x,8.6,1.6),"Metal",vertices=8)
 box("EntryGlass",(4.1,.08,6.5),(0,11.03,3.65),"Glass")
 for x in (-2.12,0,2.12):box("EntryFrame",(.13,.23,6.6),(x,11.17,3.7),"Metal")
 box("EntryLintel",(4.4,.23,.16),(0,11.17,7.08),"Metal")
 box("EntryCanopy",(5.6,1.4,.45),(0,11.1,7.5),"RestaurantRed",.16)
 box("Fascia",(19.4,.4,1.7),(0,11.3,8.8),"RestaurantRed",.13)
 box("CreamBand",(19.5,.5,.17),(0,11.28,9.72),"Cream",.05)
 letters("KAINAN",(0,11.57,8.31),1.35)
 roof(20,24,9.85,2.6)
 # Rounded red corner accent gives a quick-service silhouette without a brand mark.
 box("CornerBlade",(1.1,1.0,8.8),(-8.7,9.9,4.8),"RestaurantRed",.15)

def supermarket():
 # Compact value-store concept: green band, orange offer panels, produce frontage.
 box("Plinth",(15.6,23.6,.4),(0,0,.2),"Cream",.08)
 box("BackWall",(14.7,.4,8.6),(0,-10.9,4.7),"Cream")
 for x in (-7.2,7.2):box("SideWall",(.4,21.8,8.6),(x,0,4.7),"Cream")
 for x in (-7.1,-2,2,7.1):box("ShopPier",(.35,.6,8.3),(x,10.8,4.55),"MarketGreen")
 for x in (-4.5,4.5):
  box("ShopGlass",(4.5,.08,5.8),(x,10.85,3.9),"Glass")
  for dx in (-2.25,0,2.25):box("WindowStile",(.1,.2,6),(x+dx,10.96,3.9),"Metal")
  box("ProduceBin",(4.4,1.5,1.35),(x,10.5,1.12),"Wood",.05)
  for dx in (-1.4,-.45,.5,1.4):
   for yy in (10.1,10.7):ellipsoid("Produce",(.3,.28,.26),(x+dx,yy,1.94),"Orange" if dx<0 else "Leaf",8,4)
  box("OfferPanel",(3.2,.14,1.1),(x,11.08,5.3),"Orange",.04)
  letters("SULIT",(x,11.2,4.98),.72)
 box("EntryGlass",(3.6,.08,6.4),(0,10.9,3.6),"Glass")
 for x in (-1.85,0,1.85):box("EntryStile",(.13,.24,6.5),(x,11.05,3.65),"Metal")
 box("EntryLintel",(3.9,.24,.15),(0,11.05,6.95),"Metal")
 box("Fascia",(15.4,.4,1.8),(0,11.2,8.65),"MarketGreen",.1)
 box("ValueBand",(15.5,.5,.22),(0,11.15,7.57),"Orange")
 letters("SUPERMART",(0,11.47,8.13),1.0)
 roof(16,24,9.75,2.3)

def garden_frame():
 for x in (-1.5,1.5):
  box("FramePost",(.2,.2,7),(x,0,3.5),"Wood")
 box("FrameTop",(3.4,.35,.25),(0,0,7.1),"Cream",.05)
 for x in (-.8,0,.8):box("CapizStile",(.08,.12,2.4),(x,0,5.6),"Wood")
 for z in (4.4,5.6,6.8):box("CapizRail",(3,.12,.08),(0,0,z),"Wood")
 box("Planter",(3.3,1.2,.9),(0,0,.6),"Cream",.08)
 for i in range(7):
  x=-1.2+i*.4
  ellipsoid("Leaves",(.42,.42,.45),(x,0,1.3),"Leaf",8,4)
  ellipsoid("Flowers",(.23,.22,.25),(x,.08,1.65),"Flower",8,4)
 for i in range(6):
  z=2+i*.8;x=-1.45+.16*math.sin(i*1.7)
  ellipsoid("ClimbingLeaves",(.28,.25,.42),(x,.08,z),"Leaf",8,4)
  if i%2:ellipsoid("ClimbingFlowers",(.23,.23,.26),(x+.2,.13,z+.16),"Flower",8,4)

def vendor_cart():
 box("CartBody",(5.5,3.6,2.5),(0,0,2),"Teal",.08)
 box("CounterTop",(6,4,.22),(0,0,3.4),"Cream",.05)
 for x in (-2.5,2.5):
  box("CanopyPost",(.13,.13,3),(x,1.5,4.95),"Metal")
 for i in range(8):
  box("AwningStrip",(.75,4,.16),(-2.625+i*.75,0,6.55),"White" if i%2 else "Teal")
 for x in (-2,2):
  for y in (-1.8,1.8):cylinder("Wheel",.65,.2,(x,y,.65),"Rubber",axis="Y")
 box("SignBlank",(4.8,.16,.9),(0,1.9,2.3),"Cream")

def taho_payload():
 for x,r in ((-.8,.6),(.8,.45)):
  cylinder("TahoPot",r,1.3,(x,0,.65),"Silver",vertices=16)
  cylinder("Lid",r+.06,.1,(x,0,1.35),"Cream",vertices=16)
  cylinder("Knob",.1,.14,(x,0,1.47),"Wood",vertices=8)

def grill_payload():
 box("GrillBox",(3,1.8,.6),(0,0,.4),"Metal",.04)
 for i in range(10):box("GrillBar",(.08,1.7,.06),(-1.35+i*.3,0,.75),"Silver")
 for i in range(5):
  x=-1+i*.5
  box("Skewer",(.04,1.3,.04),(x,.05,.86),"Wood")
  for y in (-.4,0,.4):ellipsoid("Barbecue",(.13,.15,.12),(x,y,.9),"Bread",8,4)

def dessert_payload():
 for x in (-1,0,1):
  cylinder("Cup",.3,.65,(x,0,.325),"Cream",vertices=10)
  ellipsoid("HaloHalo",(.32,.32,.26),(x,0,.75),"Lilac",10,5)
  box("Spoon",(.05,.05,.6),(x+.16,0,1.03),"Silver")
 box("Tray",(3.4,1.3,.1),(0,0,.05),"Cream")

def bread_payload():
 box("BreadTray",(4.4,2.7,.12),(0,0,.06),"Cream",.04)
 for x in (-1.5,-.8,-.1):
  for y in (-.7,0,.7):ellipsoid("Pandesal",(.3,.28,.22),(x,y,.35),"Bread",10,5)
 for x in (.6,1.4):
  for y in (-.6,.1,.8):box("Turon",(.45,.55,.25),(x,y,.28),"Orange",.06)

def banana_payload():
 box("Tray",(3.8,2.5,.1),(0,0,.05),"Cream")
 for x in (-1.15,0,1.15):
  box("Stick",(.045,2.1,.045),(x,0,.3),"Wood")
  for y in (-.5,.45):
   o=ellipsoid("BananaCue",(.22,.42,.18),(x,y,.4),"Orange",10,5)
   o.rotation_euler.z=.16 if y>0 else -.16

def fishball_payload():
 box("FryerPan",(3.5,2,.3),(0,0,.2),"Metal",.05)
 for x in (-1.1,-.4,.3,1):
  for y in (-.55,.1,.7):ellipsoid("Fishball",(.22,.22,.2),(x,y,.55),"Bread",8,4)
 for x in (-1,0,1):
  cylinder("SauceCup",.22,.45,(x,-1.25,.225),"Cream",vertices=8)

def bridge():
 # 22 x 8 arched visual bridge. Collision is a separate, unapproved assembly concern.
 segments=12
 for i in range(segments):
  x1=-11+22*i/segments;x2=-11+22*(i+1)/segments
  z1=.3+2.6*math.sin(math.pi*i/segments);z2=.3+2.6*math.sin(math.pi*(i+1)/segments)
  verts=[(x1,-4,z1),(x2,-4,z2),(x2,4,z2),(x1,4,z1),
         (x1,-4,z1-.3),(x2,-4,z2-.3),(x2,4,z2-.3),(x1,4,z1-.3)]
  mesh("Deck",verts,[(0,1,2,3),(4,7,6,5),(0,4,5,1),(3,2,6,7),(0,3,7,4),(1,5,6,2)],"Cream")
 for y in (-3.7,3.7):
  for i in range(13):
   x=-11+22*i/12;z=.3+2.6*math.sin(math.pi*i/12)
   box("Post",(.28,.28,2.5),(x,y,z+1.25),"Cream",.04)
  for i in range(12):
   x1=-11+22*i/12;x2=-11+22*(i+1)/12
   z1=2.8+2.6*math.sin(math.pi*i/12);z2=2.8+2.6*math.sin(math.pi*(i+1)/12)
   p=box("TopRail",(math.hypot(x2-x1,z2-z1)+.1,.32,.22),((x1+x2)/2,y,(z1+z2)/2),"Cream")
   p.rotation_euler.y=-math.atan2(z2-z1,x2-x1)

def canal_edge():
 box("Coping",(8,1.2,.35),(0,0,.175),"Cream",.06)
 for x in (-3.7,3.7):box("RailPost",(.24,.24,2.2),(x,0,1.45),"Metal")
 box("TopRail",(7.4,.15,.15),(0,0,2.55),"Metal")
 for x in (-2.5,-1.25,0,1.25,2.5):box("RailBar",(.07,.07,2.2),(x,0,1.45),"Metal")

def palm():
 cylinder("Trunk",.3,10,(0,0,5),"Wood",vertices=10)
 ellipsoid("Crown",(.7,.7,.45),(0,0,10),"Leaf",8,4)
 for i in range(8):
  a=i*math.pi/4
  def p(r,side,z):return (math.cos(a)*r-math.sin(a)*side,math.sin(a)*r+math.cos(a)*side,z)
  top=[p(0,0,10.2),p(2.2,-.5,10.4),p(4.2,0,8.7),p(2.2,.5,10.4)]
  vertices=top+[(x,y,z-.06) for x,y,z in top]
  mesh("Frond",vertices,[(0,1,2,3),(4,7,6,5),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],"Leaf")

def planter():
 box("PlanterBox",(3,1.4,1),(0,0,.5),"Cream",.09)
 for i in range(9):
  x=-1.2+i*.3;y=.16*math.sin(i*2.1);z=1.23+.12*math.cos(i*1.8)
  ellipsoid("Leaves",(.34,.43,.36),(x,y,z),"Leaf",8,4)
  for j in range(3):
   a=i+j*2.1
   ellipsoid("Blossoms",(.12,.13,.13),(x+.13*math.cos(a),y+.16*math.sin(a),z+.31+.04*j),"Flower",8,4)

def jeepney():
 box("Chassis",(8,21,1.2),(0,0,1.8),"Metal",.12)
 box("Cabin",(7.7,15,4.7),(0,-2.2,4.75),"Teal",.15)
 box("Hood",(7.7,4.6,1.6),(0,7.6,3.2),"Orange",.18)
 box("Roof",(8.4,16.6,.45),(0,-2.2,7.4),"Cream",.16)
 for x in (-3.9,3.9):
  for y in (-7,-3,1):
   box("SideWindow",(.08,2.7,2),(x,y,5.25),"Glass")
 box("Windscreen",(6.8,.12,2),(0,5.35,5.3),"Glass")
 box("Grille",(5.5,.3,1.2),(0,10.05,2.8),"Silver")
 for x in (-2.9,2.9):
  cylinder("Headlight",.55,.18,(x,10.3,3.7),"Cream",axis="Y",vertices=12)
  for y in (-6.4,6.4):
   cylinder("Tyre",1.25,.6,(x/2.9*3.8,y,1.4),"Rubber",axis="X",vertices=16)
   cylinder("Hub",.6,.64,(x/2.9*3.8,y,1.4),"Silver",axis="X",vertices=12)
 box("Bumper",(8.5,.65,.4),(0,10.4,1.8),"Silver",.08)
 box("RouteBoard",(5.8,.3,.8),(0,5.5,8.2),"Teal")
 letters("BAYAN",(0,5.7,7.9),.65)
 for x in (-3.94,3.94):box("SideBelt",(.1,15,.22),(x,-2.2,3.2),"Silver")
 # Static decoration: solid body, no seats, scripts or vehicle controls.

def tricycle():
 box("Sidecar",(3,4.8,2.4),(1.8,0,2.5),"Rose",.12)
 box("SidecarRoof",(3.4,5.2,.3),(1.8,0,5.5),"Cream",.1)
 for y in (-2,2):box("SidecarPost",(.14,.14,2.6),(3.1,y,4.1),"Metal")
 box("BikeFrame",(.4,5.4,.4),(-1.6,0,2.3),"Metal")
 box("Seat",(1.6,2,.35),(-1.6,-.2,3),"Rubber",.1)
 box("Handlebar",(2,.18,.16),(-1.6,1.5,3.8),"Metal")
 for x,y in ((-1.6,-2),(-1.6,2.1),(3.3,-.3)):
  cylinder("Tyre",.95,.3,(x,y,1),"Rubber",axis="X",vertices=16)
 cylinder("Headlight",.35,.2,(-1.6,2.6,2.8),"Cream",axis="Y",vertices=10)

SPECS={
 "FastFoodBrandInspired":(fast_food,"businesses",4500,{"candidateAnchor":[-8,.5,-94],"candidateYaw":0,"approvedEnvelope":{"x":[-18,2],"z":[-106,-82]},"placement":"20 x 24 red-and-cream concept in approved fast-food envelope. Generic KAINAN lettering; no official name, logo or mascot. Decorative only; no food purchases or prompts."}),
 "SupermarketBrandInspired":(supermarket,"businesses",4500,{"candidateAnchor":[-152,.5,-94],"candidateYaw":0,"approvedEnvelope":{"x":[-160,-144],"z":[-106,-82]},"placement":"16 x 24 value-store concept in approved small-mart envelope. Generic SUPERMART/SULIT signage; no official name or logo. Green/orange palette is a creative interpretation, not a verified reproduction of Go Save branding."}),
 "MuseumPorticoKit":(museum,"landmarks",6500,{"existingTarget":"Workspace.Environment.Districts.Museum","candidateAnchor":[-39.8,1.05,205],"candidateYaw":-90,"placement":"Separate exterior kit; central 12-stud corridor stays open. Pedestal approach and old columns require Phase 6 fit review."}),
 "ClockTowerCrownKit":(clock_crown,"landmarks",3500,{"existingTarget":"Workspace.Environment.Landmarks.ClockTower","candidateAnchor":[-80,44.8,232],"candidateYaw":0,"placement":"Crown candidate only; existing roof/finial remain protected. Check visual overlap before installation."}),
 "DepotCanopyKit":(depot_canopy,"landmarks",5000,{"existingTarget":"Workspace.Environment.Landmarks.Depot","candidateAnchor":[-96,1,-205],"candidateYaw":-90,"placement":"Open canopy candidate; preserve existing depot/truck and forecourt access."}),
 "WarehouseLoadingTrim":(warehouse_portal,"landmarks",4500,{"existingTarget":"Workspace.Environment.Districts.Warehouse","candidateAnchor":[-30.4,2.65,-200],"candidateYaw":-90,"placement":"Loading-front trim; leave SupplyCounter at (-33,6,-221) and its full approach unobstructed."}),
 "ResidentialHome":(house,"neighborhoods",4500,{"intendedCenters":[[-152,.5,88],[-152,.5,100],[-8,.5,88],[-8,.5,100]],"placement":"Shared 16 x 12 home; four instances in the approved home envelopes, no extra footprint."}),
 "SariSariStore":(sari,"neighborhoods",4500,{"candidateAnchor":[-2,.5,122],"candidateYaw":0,"placement":"Approved 24 x 20 envelope; front toward +Z forecourt."}),
 "ShopGardenFrame":(garden_frame,"neighborhoods",3000,{"placement":"One reusable frame for six plot identities. Exact positions deferred; never inside plot expansion space, doors, deliveries, customer paths or roof-camera sightlines.","instanceLabels":["Bougainvillea Court","Barangay Walk","Workshop Corner","Canal Garden","Fiesta Walk","South Gate Corner"]}),
 "VendorCart":(vendor_cart,"props",3500,{"placement":"Shared cart chassis for all food stalls. Use separate payload meshes and signs instead of duplicate full carts.","foods":["taho","halo-halo","fishball","barbecue","banana cue / turon","malunggay pandesal"]}),
 "TahoPayload":(taho_payload,"props",1800,{"placement":"Cart-top payload at local cart countertop height 3.51."}),
 "GrillPayload":(grill_payload,"props",2200,{"placement":"Shared fishball/barbecue grill payload; no fire particles or cooking gameplay."}),
 "DessertPayload":(dessert_payload,"props",1800,{"placement":"Shared halo-halo/merienda display payload; add original world signs later."}),
 "BreadTrayPayload":(bread_payload,"props",2200,{"placement":"Shared pandesal/turon tray; use BananaCuePayload for banana cue."}),
 "BananaCuePayload":(banana_payload,"props",1800,{"placement":"Distinct banana-cue skewers and tray for shared cart."}),
 "FishballPayload":(fishball_payload,"props",1800,{"placement":"Distinct fishball pan and sauce cups for shared cart."}),
 "CanalBridge":(bridge,"props",3500,{"intendedCenters":[[-183,1.47,118],[21,1.47,118],[-183,1.47,-122],[21,1.47,-122]],"placement":"22 x 8 visual bridge; collision/ramp implementation is NOT approved. Keep existing ground unchanged."}),
 "CanalEdge":(canal_edge,"props",1200,{"placement":"Repeat only after bank clearances; never seal existing access routes."}),
 "PalmTree":(palm,"props",1500,{"placement":"Add tropical accent trees only where approved footprint/sightlines allow; no existing tree removal."}),
 "BougainvilleaPlanter":(planter,"props",2000,{"placement":"Small accent for approved bakery/store forecourts; preserve route widths."}),
 "StaticJeepney":(jeepney,"props",5000,{"candidateAnchor":[18,0,-204],"placement":"Static decoration east of warehouse, outside the approved canal ends. Exact clearance review required; no vehicle system."}),
 "StaticTricycle":(tricycle,"props",3500,{"candidateAnchor":[11,0,-188],"placement":"Static depot/warehouse decoration candidate; no controls or physics."})
}

def export_asset(name):
 fn,batch,budget,placement=SPECS[name]
 dest=ROOT/"assets"/name/REVISION; dest.mkdir(parents=True,exist_ok=True)
 for ext in (".glb",".blend"):
  if (dest/(name+ext)).exists():raise RuntimeError("Refusing to overwrite "+name+ext)
 reset();fn()
 parts=[]
 for mat,objects in groups.items():
  bpy.ops.object.select_all(action="DESELECT")
  for o in objects:o.select_set(True)
  bpy.context.view_layer.objects.active=objects[0]
  if len(objects)>1:bpy.ops.object.join()
  o=bpy.context.object;o.name=mat;o.data.name=mat+"_Mesh"
  bpy.context.scene.cursor.location=(0,0,0)
  bpy.ops.object.origin_set(type="ORIGIN_CURSOR");parts.append(o)
 points=[o.matrix_world@Vector(v) for o in parts for v in o.bound_box]
 lo=[min(v[i] for v in points) for i in range(3)]
 hi=[max(v[i] for v in points) for i in range(3)]
 rows=[]
 for o in parts:
  o.data.calc_loop_triangles()
  hx,rm,alpha=PALETTE[o.name]
  rows.append({"name":o.name,"triangles":len(o.data.loop_triangles),"hex":hx,"robloxMaterial":rm,"transparency":1-alpha})
 total=sum(r["triangles"] for r in rows)
 assert total<=budget,(name,total,budget)
 assert all(r["triangles"]<20000 for r in rows)
 bpy.ops.object.select_all(action="DESELECT")
 for o in parts:o.select_set(True)
 bpy.ops.export_scene.gltf(filepath=str(dest/(name+".glb")),export_format="GLB",use_selection=True,export_apply=True,export_yup=True)
 scene=bpy.context.scene;scene.render.engine="BLENDER_WORKBENCH"
 scene.display.shading.light="STUDIO";scene.display.shading.color_type="MATERIAL"
 scene.display.shading.show_shadows=True;scene.display.shading.show_cavity=True
 scene.display.shading.studiolight_rotate_z=.6
 scene.world=bpy.data.worlds.new("PreviewWorld");scene.world.color=(.24,.28,.30)
 scene.display.shading.background_type="WORLD"
 scene.render.resolution_x=1100;scene.render.resolution_y=850;scene.render.resolution_percentage=100
 dims=[hi[i]-lo[i] for i in range(3)];center=Vector(((lo[0]+hi[0])/2,(lo[1]+hi[1])/2,(lo[2]+hi[2])/2))
 span=max(dims[0],dims[1],dims[2]*1.25)
 camd=bpy.data.cameras.new("PreviewCamera");cam=bpy.data.objects.new("PreviewCamera",camd);scene.collection.objects.link(cam)
 cam.location=center+Vector((span*.7,span*.95,span*.55))
 cam.rotation_euler=(center-cam.location).to_track_quat("-Z","Y").to_euler()
 camd.type="ORTHO"
 rotation=cam.rotation_euler.to_quaternion()
 right=rotation@Vector((1,0,0));up=rotation@Vector((0,1,0))
 px=[(p-center).dot(right) for p in points];py=[(p-center).dot(up) for p in points]
 cam.location+=right*((min(px)+max(px))/2)+up*((min(py)+max(py))/2)
 aspect=scene.render.resolution_x/scene.render.resolution_y
 camd.ortho_scale=max(max(px)-min(px),(max(py)-min(py))*aspect)*1.12
 scene.camera=cam
 scene.render.filepath=str(dest/"preview.png")
 bpy.ops.wm.save_as_mainfile(filepath=str(dest/(name+".blend")))
 bpy.ops.render.render(write_still=True)
 report={"name":name,"batch":batch,"status":"Exported; visual review pending","triangles":total,"budget":budget,"meshGroups":len(rows),"materials":rows,"boundsMin":lo,"boundsMax":hi,"dimensionsBlenderXYZ":dims,"origin":[0,0,0],"sourceFront":"Blender +Y; tested importer pilot maps to Studio +Z","placement":placement,"exports":{"glb":str(dest/(name+".glb")),"blend":str(dest/(name+".blend")),"preview":str(dest/"preview.png")},"collision":"Must be anchored and non-colliding on future import; no scripts","studioImported":False}
 (dest/"report.json").write_text(json.dumps(report,indent=2),encoding="utf-8")
 print("ASSET_DONE",name,"TRIANGLES",total,flush=True)

args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
batch=args[0] if args else "landmarks"
REVISION=args[1] if len(args)>1 else "r1"
assert REVISION.isalnum(),"Revision must be a simple folder name"
names=[n for n,s in SPECS.items() if s[1]==batch]
if len(args)>2:names=[n for n in names if n in args[2:]]
if not names:raise RuntimeError("Unknown batch "+batch)
for name in names:export_asset(name)
print("BATCH_DONE",batch,flush=True)

