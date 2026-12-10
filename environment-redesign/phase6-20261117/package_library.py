"""Package the approved asset set for a single Studio import.
Keeps 22 separate asset roots and 91 material meshes; no town layout is baked.
"""
import bpy
import json
from pathlib import Path
from mathutils import Matrix
ROOT=Path(__file__).resolve().parent
MANIFEST=ROOT.parent/"phase5-20261117/asset-manifest.json"
OUT=ROOT/"CanalTownAssetLibrary_r2.glb"
assert not OUT.exists(),"Preserve existing import file; use a new revision"
bpy.ops.wm.read_factory_settings(use_empty=True)
m=json.loads(MANIFEST.read_text(encoding="utf-8"))
pack=[]
for asset in m["assets"]:
 path=Path(asset["exports"]["blend"])
 with bpy.data.libraries.load(str(path),link=False) as (src,dst):
  dst.objects=[name for name in src.objects if name!="PreviewCamera"]
 parent=bpy.data.objects.new(asset["name"],None)
 bpy.context.collection.objects.link(parent)
 rows=[]
 for obj in dst.objects:
  if obj is None or obj.type!="MESH":continue
  key=obj.name.split(".")[0]
  expected={x["name"] for x in asset["materials"]}
  assert key in expected,(asset["name"],key)
  bpy.context.collection.objects.link(obj)
  bpy.context.view_layer.update()
  transform=obj.matrix_world.copy()
  obj.name=asset["name"]+"__"+key
  obj.data.name=obj.name+"_Mesh"
  obj.data=obj.data.copy()
  obj.data.transform(transform)
  obj.parent=parent;obj.matrix_parent_inverse=Matrix.Identity(4);obj.matrix_world=Matrix.Identity(4)
  rows.append(obj.name)
 assert len(rows)==asset["meshGroups"]
 pack.append({"asset":asset["name"],"meshes":rows,"pivot":[0,0,0]})
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=str(OUT),export_format="GLB",use_selection=True,export_apply=True,export_yup=True)
(ROOT/"import-library-r2.json").write_text(json.dumps({"sourceManifest":str(MANIFEST),"assetModels":len(pack),"meshParts":sum(len(a["meshes"]) for a in pack),"assets":pack,"output":str(OUT)},indent=2),encoding="utf-8")
print("IMPORT_LIBRARY",len(pack),"models",sum(len(a["meshes"]) for a in pack),"meshes")

