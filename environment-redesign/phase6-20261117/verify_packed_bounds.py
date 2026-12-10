"""Read-only packed-GLB bounds verification, including every node transform."""
import json,math,struct
from itertools import product
from pathlib import Path
ROOT=Path(__file__).resolve().parent
data=(ROOT/"CanalTownAssetLibrary_r2.glb").read_bytes()
g=json.loads(data[20:20+struct.unpack_from("<I",data,12)[0]])
binary=data[28+struct.unpack_from("<I",data,12)[0]:]
manifest=json.loads((ROOT.parent/"phase5-20261117/asset-manifest.json").read_text())
defs={a["name"]:a for a in manifest["assets"]}
def ident():return [[1 if i==j else 0 for j in range(4)] for i in range(4)]
def mul(a,b):return [[sum(a[i][k]*b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]
def matrix(n):
 if "matrix" in n:return [[n["matrix"][j*4+i] for j in range(4)] for i in range(4)]
 x,y,z,w=n.get("rotation",[0,0,0,1]);s=n.get("scale",[1,1,1]);t=n.get("translation",[0,0,0])
 r=[[1-2*y*y-2*z*z,2*x*y-2*z*w,2*x*z+2*y*w,t[0]],[2*x*y+2*z*w,1-2*x*x-2*z*z,2*y*z-2*x*w,t[1]],[2*x*z-2*y*w,2*y*z+2*x*w,1-2*x*x-2*y*y,t[2]],[0,0,0,1]]
 for i in range(3):
  for j in range(3):r[i][j]*=s[j]
 return r
def walk(i,parent,points):
 n=g["nodes"][i];m=mul(parent,matrix(n))
 if "mesh" in n:
  for p in g["meshes"][n["mesh"]]["primitives"]:
   a=g["accessors"][p["attributes"]["POSITION"]]
   assert a["componentType"]==5126 and a["type"]=="VEC3"
   view=g["bufferViews"][a["bufferView"]]
   offset=view.get("byteOffset",0)+a.get("byteOffset",0)
   stride=view.get("byteStride",12)
   for vertex in range(a["count"]):
    v=struct.unpack_from("<fff",binary,offset+vertex*stride)+(1,)
    points.append([sum(m[k][j]*v[j] for j in range(4)) for k in range(3)])
 for c in n.get("children",[]):walk(c,m,points)
rows=[]
packed=g
packed_binary=binary
for i in g["scenes"][0]["nodes"]:
 name=g["nodes"][i]["name"];pts=[];walk(i,ident(),pts)
 actual=[max(p[j] for p in pts)-min(p[j] for p in pts) for j in range(3)]
 original=Path(defs[name]["exports"]["glb"]).read_bytes()
 g=json.loads(original[20:20+struct.unpack_from("<I",original,12)[0]])
 binary=original[28+struct.unpack_from("<I",original,12)[0]:]
 original_points=[]
 for root in g["scenes"][0]["nodes"]:walk(root,ident(),original_points)
 expected=[max(p[j] for p in original_points)-min(p[j] for p in original_points) for j in range(3)]
 g=packed
 binary=packed_binary
 errors=[abs(a-e) for a,e in zip(actual,expected)]
 assert max(errors)<.001,(name,actual,expected)
 rows.append({"asset":name,"expected":expected,"actual":actual,"maxError":max(errors)})
assert len(rows)==22
(ROOT/"packed-bounds-verification.json").write_text(json.dumps({"assets":rows,"verified":22},indent=2))
print("22/22 packed model bounds verified, including non-identity source rotations")

