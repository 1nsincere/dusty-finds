"""Verify selected final GLBs and write the Phase-5 manifest/gallery. No dependencies."""
import ast
import hashlib
import json
import struct
from pathlib import Path
from html import escape

ROOT=Path(__file__).resolve().parent
ast.parse((ROOT/"build_batch.py").read_text(encoding="utf-8"))
expected={"MuseumPorticoKit","ClockTowerCrownKit","DepotCanopyKit","WarehouseLoadingTrim","ResidentialHome","SariSariStore","ShopGardenFrame","VendorCart","TahoPayload","GrillPayload","DessertPayload","BreadTrayPayload","BananaCuePayload","FishballPayload","CanalBridge","CanalEdge","PalmTree","BougainvilleaPlanter","StaticJeepney","StaticTricycle"}
expected.update({"FastFoodBrandInspired","SupermarketBrandInspired"})
rows=[]
for assetdir in sorted((ROOT/"assets").iterdir()):
 if not assetdir.is_dir():continue
 revisions=sorted((p for p in assetdir.iterdir() if (p/"report.json").exists()),key=lambda p:int(p.name[1:]))
 folder=revisions[-1]
 r=json.loads((folder/"report.json").read_text(encoding="utf-8"))
 glb=folder/(r["name"]+".glb");data=glb.read_bytes()
 magic,version,length=struct.unpack_from("<4sII",data)
 assert magic==b"glTF" and version==2 and length==len(data),glb
 n,kind=struct.unpack_from("<II",data,12)
 assert kind==0x4E4F534A
 g=json.loads(data[20:20+n]);accessors=g["accessors"]
 meshrows=[]
 for mesh in g["meshes"]:
  triangles=0
  for p in mesh["primitives"]:
   assert p.get("mode",4)==4
   a=accessors[p["indices"]];assert a["count"]%3==0
   triangles+=a["count"]//3
  assert triangles<20000
  meshrows.append({"name":mesh["name"],"triangles":triangles})
 assert sum(m["triangles"] for m in meshrows)==r["triangles"]
 assert len(meshrows)==r["meshGroups"]
 assert {m["name"] for m in meshrows}=={m["name"]+"_Mesh" for m in r["materials"]}
 assert r["triangles"]<=r["budget"]
 assert not g.get("images")
 for p in (glb,folder/(r["name"]+".blend"),folder/"preview.png"):
  assert p.exists() and p.stat().st_size>0,p
 assert (folder/"preview.png").read_bytes().startswith(b"\x89PNG\r\n\x1a\n")
 r.update({"selectedRevision":folder.name,"status":"Blender export verified and preview visually inspected; Studio import/fit pending","source":str(ROOT/"build_batch.py"),"visualReview":True,"binaryGlbVerification":{"bytes":len(data),"sha256":hashlib.sha256(data).hexdigest(),"triangles":r["triangles"],"meshes":meshrows,"imageTextures":0},"revisionHistory":[p.name for p in revisions]})
 rows.append(r)
assert {r["name"] for r in rows}==expected
before=json.loads((ROOT/"asset-manifest.before-businesses.json").read_text(encoding="utf-8"))
before_hashes={r["name"]:r["binaryGlbVerification"]["sha256"] for r in before["assets"]}
assert all(r["binaryGlbVerification"]["sha256"]==before_hashes[r["name"]] for r in rows if r["name"] in before_hashes)
manifest={"phase":5,"status":"22 assets exported and visually reviewed; awaiting Phase 6 assembly approval; not installed","assets":rows,"reuseExisting":[{"name":"PandesalBakery_Phase4Pilot","source":str(ROOT.parent/"phase4-20261117/r2/PandesalBakery_Pilot.blend"),"export":str(ROOT.parent/"phase4-20261117/r2/PandesalBakery_Pilot.glb"),"studioRoot":"Workspace.CanalTownPipelineTest.PandesalBakery_Phase4Pilot","triangles":1900}],"selectedBusinessConcepts":{"fastFood":"brand-inspired red-and-cream without official names, logo or mascot","supermarket":"brand-inspired value-store without official names or logo; creative green/orange palette"},"safety":{"newStudioObjects":0,"existingStudioObjectsModified":0,"productionImports":0,"scriptsOrGuiChanged":False,"assemblyRequiresApproval":True,"walkableCollisionRequiresApproval":True},"notes":["Existing landmarks remain; exterior kits are candidates, not guaranteed replacements or automatic-fit skins.","No mobile or runtime performance claim for this batch: these 22 files have not been imported.","Material group colors/alpha must be applied after import as learned in Phase 4.","Full-size houses have decorative closed bodies; do not imply traversable interiors.","Existing roofs and roof-hiding controller remain protected; do not mount new upper-floor parts without compatibility review."]}
(ROOT/"asset-manifest.json").write_text(json.dumps(manifest,indent=2),encoding="utf-8")
table=["# Phase 5 asset review","", "Blender-only previews. No Phase 5 assets installed in Studio. See asset-manifest.json for import colors, dimensions, candidate placements and limitations.","", "| Asset | Revision | Triangles | Mesh groups | Preview | GLB |","|---|---|---:|---:|---|---|"]
cards=[]
for r in rows:
 rel=f"assets/{r['name']}/{r['selectedRevision']}"
 table.append(f"| {r['name']} | {r['selectedRevision']} | {r['triangles']:,} | {r['meshGroups']} | [Preview]({rel}/preview.png) | [GLB]({rel}/{r['name']}.glb) |")
 cards.append(f'<article><a href="{rel}/preview.png"><img loading="lazy" src="{rel}/preview.png" alt="{escape(r["name"])}"></a><h2>{escape(r["name"])}</h2><p>{r["triangles"]:,} triangles · {r["meshGroups"]} meshes · {r["selectedRevision"]}</p><a href="{rel}/{r["name"]}.glb">GLB</a> · <a href="{rel}/{r["name"]}.blend">Blender</a></article>')
(ROOT/"GALLERY.md").write_text("\n".join(table)+"\n",encoding="utf-8")
html='<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Dusty Finds — Phase 5 asset review</title><style>body{margin:0;padding:32px;background:#f5efdf;color:#253438;font:16px system-ui}h1{margin:0 0 8px}main{display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));gap:20px;margin-top:24px}article{background:#fffaf0;border:1px solid #ddd2bc;border-radius:12px;overflow:hidden;padding-bottom:18px}img{width:100%;aspect-ratio:1.294;object-fit:contain;display:block}h2{font-size:18px;margin:16px 16px 8px}p{line-height:1.5}article p,article>a{margin-left:16px}a{color:#206f6b}</style><h1>Dusty Finds · Phase 5</h1><p>22 reusable assets · Blender previews · Studio import and fit pending<br>Existing gameplay, GUI, buildings and map dimensions preserved.</p><main>'+''.join(cards)+'</main></html>'
(ROOT/"gallery.html").write_text(html,encoding="utf-8")
print(json.dumps({"verifiedAssets":len(rows),"totalUniqueAssetTriangles":sum(r["triangles"] for r in rows),"maxAssetTriangles":max(r["triangles"] for r in rows),"totalMeshGroups":sum(r["meshGroups"] for r in rows),"assets":[{"name":r["name"],"triangles":r["triangles"],"revision":r["selectedRevision"]} for r in rows]},indent=2))

