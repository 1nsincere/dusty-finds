local lib=game.ServerStorage.CanalTownAssetLibrary
assert(lib:GetAttribute("VerifiedAssets")==22,"Template verification required")
assert(workspace:FindFirstChild("CanalTownAssembly")==nil,"Assembly already exists; inspect instead of duplicating")
local H=game:GetService("HttpService")
local root=Instance.new("Folder") root.Name="CanalTownAssembly"
root:SetAttribute("Phase",6) root:SetAttribute("CollisionEnabled",false)
local groups={}
for _,n in {"ShopDressing","FoodCarts","Transport","Planting","CanalRails"} do local f=Instance.new("Folder") f.Name=n f.Parent=root groups[n]=f end
local placed={}
local function add(asset,name,position,yaw,group)
 local source=lib.Templates:FindFirstChild(asset) assert(source,"Missing template "..asset)
 local m=source:Clone() m.Name=name
 local cf=CFrame.new(position)*CFrame.Angles(0,math.rad(yaw or 0),0)
 m:PivotTo(cf) m:SetAttribute("SourceAsset",asset)
 for _,p in m:GetDescendants() do if p:IsA("BasePart") then p.Anchored=true p.CanCollide=false p.CanTouch=false p.CanQuery=false end end
 m.Parent=groups[group]
 table.insert(placed,{name=name,asset=asset,position={position.X,position.Y,position.Z},yaw=yaw or 0,triangles=source:GetAttribute("TriangleCount") or 0})
 return m
end
local frames={{"Plot1",-163.8,48,-90},{"Plot2",-163.8,0,-90},{"Plot3",-163.8,-48,-90},{"Plot4",3.5,48,90},{"Plot5",3.5,0,90},{"Plot6",3.5,-48,90}}
for _,f in frames do add("ShopGardenFrame",f[1].."_GardenFrame",Vector3.new(f[2],.45,f[3]),f[4],"ShopDressing") end
add("PalmTree","BakeryPalm",Vector3.new(-171,.45,148),0,"Planting")
add("PalmTree","SariSariPalm",Vector3.new(0,.45,148),0,"Planting")
for i,p in {{-170,109},{-146,109},{-12,109},{8,109}} do add("BougainvilleaPlanter","Planter"..i,Vector3.new(p[1],.45,p[2]),0,"Planting") end
add("StaticJeepney","DepotJeepney",Vector3.new(18,.05,-204),0,"Transport")
add("StaticTricycle","DepotTricycle",Vector3.new(11,.05,-188),0,"Transport")
local carts={
 {"TahoCart",-160,137,"TahoPayload","TAHO"},
 {"PandesalCart",-152,137,"BreadTrayPayload","MALUNGGAY PANDESAL\nTURON"},
 {"HaloHaloCart",-10,137,"DessertPayload","HALO-HALO"},
 {"BananaCueCart",-2,137,"BananaCuePayload","BANANA CUE"},
 {"BarbecueCart",-158,186,"GrillPayload","IHAW-IHAW"},
 {"FishballCart",-7,166,"FishballPayload","FISHBALL"}}
for _,c in carts do
 local p=Vector3.new(c[2],.45,c[3])
 local cart=add("VendorCart",c[1],p,0,"FoodCarts")
 local payload=lib.Templates[c[4]] local b,s=payload:GetBoundingBox()
 local minY=b.Position.Y-s.Y/2
 local food=add(c[4],c[1].."_Food",p+Vector3.new(0,3.51-minY,0),0,"FoodCarts")
 local anchor=Instance.new("Part") anchor.Name="FoodSign" anchor.Size=Vector3.new(4.6,.8,.01)
 anchor.CFrame=CFrame.new(p+Vector3.new(0,2.3,2.0)) anchor.Transparency=1
 anchor.Anchored=true anchor.CanCollide=false anchor.CanTouch=false anchor.CanQuery=false anchor.Parent=cart
 local gui=Instance.new("SurfaceGui") gui.Name="FoodLabel" gui.Face=Enum.NormalId.Back gui.CanvasSize=Vector2.new(600,110) gui.LightInfluence=0 gui.Parent=anchor
 local text=Instance.new("TextLabel") text.Name="Text" text.Size=UDim2.fromScale(1,1) text.BackgroundTransparency=1 text.Text=c[5] text.TextColor3=Color3.fromRGB(39,63,59) text.TextScaled=true text.TextWrapped=true text.Font=Enum.Font.GothamBold text.Parent=gui
end
-- Short rail sections preserve bridge approaches and avoid a dense wall of repeated meshes.
for _,x in {-177,15} do
 for i,z in {-96,-48,0,48,96} do add("CanalEdge",(x<0 and "WestRail" or "EastRail")..i,Vector3.new(x,1.47,z),90,"CanalRails") end
end
local function bank(name,x)
 local p=Instance.new("Part") p.Name=name p.Size=Vector3.new(1.2,1.07,384)
 p.CFrame=CFrame.new(x,.935,52) p.Color=Color3.fromRGB(227,213,190) p.Material=Enum.Material.Concrete
 p.Anchored=true p.CanCollide=false p.CanTouch=false p.CanQuery=false p.Parent=groups.CanalRails
end
bank("WestBankRiser",-177) bank("EastBankRiser",15)
local unsafe={} local parts=0
for _,p in root:GetDescendants() do if p:IsA("BasePart") then parts+=1 if not p.Anchored or p.CanCollide or p.CanTouch or p.CanQuery then table.insert(unsafe,p:GetFullName()) end end end
assert(#unsafe==0,H:JSONEncode(unsafe))
root.Parent=workspace
_G.DustyFinds_Phase6Placed=placed
return H:JSONEncode({root=root:GetFullName(),instances=#placed,newParts=parts,unsafe=unsafe,placed=placed,note="Buildings, bridges and landmarks remain staged until draft replacement permission / fit checks."})
