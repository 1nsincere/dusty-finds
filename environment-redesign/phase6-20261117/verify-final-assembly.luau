local H=game:GetService("HttpService")
local B=_G.DustyFinds_CanalTown_Phase3_20261117
local C=_G.DustyFinds_Phase6FinalBefore
local roots={workspace,game.Lighting,game.StarterGui,game.StarterPlayer,game.ReplicatedStorage,game.ServerScriptService,game.ServerStorage,game.MaterialService,game.SoundService}
local function included(i)
 if i==workspace.CurrentCamera or i:IsDescendantOf(workspace.CurrentCamera) then return false end
 for _,r in roots do if i==r or i:IsDescendantOf(r) then return true end end return false
end
local function tags(i) local t=i:GetTags() table.sort(t) return H:JSONEncode(t) end
local function audit(records,allow)
 local result={instances=0,propertyComparisons=0,allowedVisibilityChanges=0,allowedReparents=0,unexpected={}}
 for n,r in records do
  local i=r.instance
  if included(i) then
   result.instances+=1
   if i.Parent~=r.parent then
    if allow and C.moves[i]==i:GetFullName() then result.allowedReparents+=1 else table.insert(result.unexpected,r.path.." Parent") end
   end
   for p,old in r.values do
    result.propertyComparisons+=1
    local ok,v=pcall(function() return B.encode(i[p]) end)
    local current=ok and H:JSONEncode({value=v}) or "unreadable"
    if current~=old and allow then
     local rawOk,raw=pcall(function() return i[p] end)
     if rawOk and typeof(raw)=="Instance" then
      for _,move in C.placements do
       if raw==move.instance or raw:IsDescendantOf(move.instance) then
        local encoded=B.encode(raw)
        encoded.path=move.path..string.sub(raw:GetFullName(),#move.afterPath+1)
        if H:JSONEncode({value=encoded})==old then current=old end
       end
      end
     end
    end
    if current~=old then
     if allow and C.allowed[i] and C.allowed[i][p]==current then result.allowedVisibilityChanges+=1
     else table.insert(result.unexpected,r.path.." "..p) end
    end
   end
   if B.attrs(i)~=r.attributes then table.insert(result.unexpected,r.path.." Attributes") end
   if tags(i)~=r.tags then table.insert(result.unexpected,r.path.." Tags") end
  end
  if n%1000==0 then task.wait() end
 end return result
end
local result={checkedAt=DateTime.now():ToIsoDate(),original=audit(B.records,false),checkpoint=audit(C.records,true),placements={},visibilityErrors={},safetyErrors={},newInstances={}}
local known={} for _,r in C.records do known[r.instance]=true end
for _,root in roots do
 local list={root} for _,i in root:GetDescendants() do table.insert(list,i) end
 for _,i in list do if included(i) and not known[i] then table.insert(result.newInstances,i:GetFullName().." ["..i.ClassName.."]") end end
end
for _,v in C.visibility do
 local i=v.instance
 if i:GetFullName()~=v.path or i.Parent:GetFullName()~=v.parent or i[v.property]~=v.after then table.insert(result.visibilityErrors,v.path) end
 if v.cframe and i.CFrame~=CFrame.new(table.unpack(v.cframe)) then table.insert(result.visibilityErrors,v.path.." CFrame") end
 if v.size and i.Size~=Vector3.new(table.unpack(v.size)) then table.insert(result.visibilityErrors,v.path.." Size") end
end
local footprints={
 WestHomeSouth={-160,-144,82,94},WestHomeNorth={-160,-144,94,106},
 EastHomeSouth={-18,2,82,94},EastHomeNorth={-18,2,94,106},
 PandesalBakery={-172,-148,112,132},SariSariStore={-14,10,112,132},
 Kainan={-18,2,-106,-82},Supermart={-160,-144,-106,-82},
 WestGardenBridge={-194,-172,114,122},EastNeighborhoodBridge={10,32,114,122},
 WestArrivalBridge={-194,-172,-126,-118},EastArrivalBridge={10,32,-126,-118}}
for _,p in C.placements do
 local m=p.instance local cf,size=m:GetBoundingBox() local f=footprints[m.Name] local e=.02
 local fit=cf.X-size.X/2>=f[1]-e and cf.X+size.X/2<=f[2]+e and cf.Z-size.Z/2>=f[3]-e and cf.Z+size.Z/2<=f[4]+e
 table.insert(result.placements,{path=m:GetFullName(),pivot={m:GetPivot():GetComponents()},size={size.X,size.Y,size.Z},pathCorrect=m:GetFullName()==p.afterPath,pivotUnchanged=m:GetPivot()==CFrame.new(table.unpack(p.pivot)),scaleUnchanged=m:GetScale()==p.scale,approvedFootprintFit=fit})
end
result.assemblyParts=0 result.assemblyModels=0 result.assemblyScripts=0
for _,i in workspace.CanalTownAssembly:GetDescendants() do
 if i:IsA("Model") then result.assemblyModels+=1 end
 if i:IsA("LuaSourceContainer") then result.assemblyScripts+=1 end
 if i:IsA("BasePart") then
  result.assemblyParts+=1
  if not i.Anchored or i.CanCollide or i.CanTouch or i.CanQuery then table.insert(result.safetyErrors,i:GetFullName()) end
 end
end
result.workspaceParts=0 for _,i in workspace:GetDescendants() do if i:IsA("BasePart") then result.workspaceParts+=1 end end
result.clockCrownUnchanged=C.crown.Parent==C.crownParent and C.crown:GetPivot()==C.crownPivot
result.clockCrownPath=C.crown:GetFullName()
return H:JSONEncode(result)
