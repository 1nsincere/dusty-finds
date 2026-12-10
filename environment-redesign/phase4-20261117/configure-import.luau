local H=game:GetService("HttpService")
local m=workspace:FindFirstChild("PandesalBakery_Phase4Pilot") assert(m and m:IsA("Model"),"Pilot missing")
local before=_G.DustyFinds_Phase4ImportBefore assert(before and not before[m],"Must only configure the newly imported model")
assert(workspace:FindFirstChild("CanalTownPipelineTest")==nil,"Test folder already exists")
local raw={pivot=tostring(m:GetPivot()),bounds={},parts={}}
local bc,bs=m:GetBoundingBox() raw.bounds={cframe=tostring(bc),size={bs.X,bs.Y,bs.Z}}
local palette={
Plaster={"F2D992",Enum.Material.Plaster,0},CreamTrim={"FFF0D6",Enum.Material.Concrete,0},
WoodFrames={"8B6044",Enum.Material.Wood,0},RoofTiles={"B9684C",Enum.Material.ClayRoofTiles,0},
AwningSage={"739B83",Enum.Material.Fabric,0},AwningCream={"F5E7C9",Enum.Material.Fabric,0},
CapizPanels={"F6DFB3",Enum.Material.SmoothPlastic,.28},DoorGlass={"9FCBD0",Enum.Material.Glass,.65},
DarkMetal={"35464A",Enum.Material.Metal,0},SignBoard={"35584E",Enum.Material.Wood,0},
SignLetters={"FFF2CE",Enum.Material.SmoothPlastic,0},BreadEmblem={"D39845",Enum.Material.SmoothPlastic,0}}
local configured={}
for _,o in m:GetDescendants() do
 assert(not before[o],"Unexpected pre-existing instance inside imported model")
 if o:IsA("MeshPart") then
 local key=o.Parent.Name local style=palette[key] assert(style,"Unknown material group "..key)
 table.insert(raw.parts,{group=key,name=o.Name,meshId=o.MeshId,color=tostring(o.Color),material=o.Material.Name,transparency=o.Transparency,canCollide=o.CanCollide,collisionFidelity=o.CollisionFidelity.Name,anchored=o.Anchored})
 o.Anchored=true o.CanCollide=false o.CanTouch=false o.CanQuery=false
 o.Color=Color3.fromHex(style[1]) o.Material=style[2] o.Transparency=style[3]
 o:SetAttribute("PilotGroup",key)
 table.insert(configured,{group=key,meshId=o.MeshId,material=o.Material.Name,color=style[1],transparency=o.Transparency})
 end
end
local folder=Instance.new("Folder") folder.Name="CanalTownPipelineTest"
folder:SetAttribute("Phase","4 - one-building import test")
folder:SetAttribute("UploadStatus","Initial upload failed; local-only import used")
folder.Parent=workspace
m.Parent=folder
m:PivotTo(CFrame.new(80,.05,122))
m:SetAttribute("SourceRevision","phase4-20261117/r2")
m:SetAttribute("FrontDirection","+Z in Studio; measured from DoorGlass and SignLetters")
local c,s=m:GetBoundingBox()
return H:JSONEncode({rawImport=raw,configured=configured,root=m:GetFullName(),pivot=tostring(m:GetPivot()),size={s.X,s.Y,s.Z},boundsCenter=tostring(c.Position),groundY=c.Position.Y-s.Y/2,parts=#configured,collision="disabled on every mesh",publishedClientVerified=false})
