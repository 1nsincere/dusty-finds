local lib=game.ServerStorage.CanalTownAssetLibrary local H=game:GetService("HttpService")
assert(lib:GetAttribute("VerifiedAssets")==22)
assert(lib:FindFirstChild("PendingAssembly")==nil,"Pending placement set already exists")
local pending=Instance.new("Folder") pending.Name="PendingAssembly" pending.Parent=lib
local rows={}
local function stage(asset,name,x,y,z,yaw,scale,target)
 local m=lib.Templates[asset]:Clone() m.Name=name
 if scale then m:ScaleTo(m:GetScale()*scale) end
 m:PivotTo(CFrame.new(x,y,z)*CFrame.Angles(0,math.rad(yaw or 0),0))
 m:SetAttribute("SourceAsset",asset) m:SetAttribute("IntendedParent",target)
 m:SetAttribute("PendingReason","Draft visibility approval and additive fit review")
 m.Parent=pending
 table.insert(rows,{name=name,asset=asset,position={x,y,z},yaw=yaw or 0,scale=scale or 1,target=target})
 return m
end
local h1=stage("ResidentialHome","WestHomeSouth",-152,.45,88,0,.998,"Buildings")
local h2=stage("ResidentialHome","WestHomeNorth",-152,.45,100,0,.998,"Buildings")
local h3=stage("ResidentialHome","EastHomeSouth",-8,.45,88,0,.998,"Buildings")
local h4=stage("ResidentialHome","EastHomeNorth",-8,.45,100,0,.998,"Buildings")
h2.Rose.Color=Color3.fromRGB(159,196,176) h3.Rose.Color=Color3.fromRGB(242,217,146) h4.Rose.Color=Color3.fromRGB(183,172,204)
stage("PandesalBakery","PandesalBakery",-160,.45,122,0,nil,"Buildings")
stage("SariSariStore","SariSariStore",-2,.45,122,0,nil,"Buildings")
stage("FastFoodBrandInspired","Kainan",-8,.45,-94,0,nil,"Buildings")
stage("SupermarketBrandInspired","Supermart",-152,.45,-94,0,nil,"Buildings")
for _,b in {{"WestGardenBridge",-183,118},{"EastNeighborhoodBridge",21,118},{"WestArrivalBridge",-183,-122},{"EastArrivalBridge",21,-122}} do stage("CanalBridge",b[1],b[2],1.47,b[3],0,22/22.28,"Bridges") end
stage("MuseumPorticoKit","MuseumPortico",-39.8,1.05,205,-90,nil,"Landmarks")
stage("ClockTowerCrownKit","ClockCrown",-80,44.8,232,0,nil,"Landmarks")
stage("DepotCanopyKit","DepotCanopy",-96,1,-205,-90,nil,"Landmarks")
stage("WarehouseLoadingTrim","WarehouseTrim",-30.4,2.65,-200,-90,nil,"Landmarks")
_G.DustyFinds_Phase6Pending=rows
return H:JSONEncode({pendingRoot=pending:GetFullName(),models=#rows,placements=rows,notes={"House scale 0.998 keeps paired roof/balcony bounds within the 24-stud residential envelope.","Bridge scale 22/22.28 keeps railing endposts within the approved 22-stud span.","No pending model is in Workspace; no draft visibility was changed."}})
