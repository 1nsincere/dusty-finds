local H=game.HttpService local C=_G.DustyFinds_Phase7Before local B=_G.DustyFinds_CanalTown_Phase3_20261117
assert(C and C.plan and not C.applied,"Inspect checkpoint before applying")
local root=workspace.CanalTownAssembly assert(not root:FindFirstChild("PolishPhase7"),"Polish exists")
for i,props in C.allowed do
 assert(i:IsDescendantOf(root) or i.Parent==workspace.CanalTownRedesign.Canals,"Outside authorized scope")
 for p,v in props do assert(p=="Color" or (i.Parent==workspace.CanalTownRedesign.Canals and (p=="Transparency" or p=="Reflectance")),"Unexpected property") end
end
local f=Instance.new("Folder") f.Name="PolishPhase7" f.Parent=root
local added={}
for _,p in C.plan.newPlanters do
 local m=game.ServerStorage.CanalTownAssetLibrary.Templates[p.asset]:Clone() m.Name=p.name
 m:PivotTo(CFrame.new(table.unpack(p.pivot)))
 for _,d in m:GetDescendants() do if d:IsA("BasePart") then
 assert(d.Anchored and not d.CanCollide and not d.CanTouch and not d.CanQuery,"Unsafe template")
 if d.Name=="Cream" then d.Color=Color3.fromRGB(245,231,207) elseif d.Name=="Leaf" then d.Color=Color3.fromRGB(76,148,93) elseif d.Name=="Flower" then d.Color=Color3.fromRGB(222,101,158) end
 end end m.Parent=f table.insert(added,{path=m:GetFullName(),asset=p.asset,pivot={m:GetPivot():GetComponents()}})
end
for _,d in C.plan.newRipples do
 local p=Instance.new("Part") p.Name=d.name p.Size=Vector3.new(table.unpack(d.size)) p.Position=Vector3.new(table.unpack(d.position))
 p.Color=Color3.fromRGB(table.unpack(d.color)) p.Transparency=d.transparency p.Material=Enum.Material.SmoothPlastic
 p.Anchored=true p.CanCollide=false p.CanTouch=false p.CanQuery=false p.CastShadow=false p.Parent=f
 table.insert(added,{path=p:GetFullName(),size={p.Size.X,p.Size.Y,p.Size.Z},cframe={p.CFrame:GetComponents()}})
end
for i,props in C.allowed do for p,v in props do i[p]=v end end
C.applied=true C.appliedAt=DateTime.now():ToIsoDate() C.added=added
local actual={} for i,props in C.allowed do for p,v in props do table.insert(actual,{path=i:GetFullName(),property=p,after=B.encode(i[p])}) end end
return H:JSONEncode({appliedAt=C.appliedAt,changes=actual,added=added,originalsModified=0,existingTransformsChanged=0,existingCollisionChanged=0})
