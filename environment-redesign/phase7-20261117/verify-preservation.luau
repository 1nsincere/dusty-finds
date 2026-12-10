local H=game.HttpService local B=_G.DustyFinds_CanalTown_Phase3_20261117 local C=_G.DustyFinds_Phase7Before
local function included(i) if i==workspace.CurrentCamera or i:IsDescendantOf(workspace.CurrentCamera) then return false end for _,r in C.roots do if i==r or i:IsDescendantOf(r) then return true end end return false end
local function audit(records,allow)
 local a={instances=0,propertyComparisons=0,allowedChanges=0,unexpected={}}
 for n,r in records do local i=r.instance if included(i) then
 a.instances+=1 if i.Parent~=r.parent then table.insert(a.unexpected,r.path.." Parent") end
 for p,old in r.values do a.propertyComparisons+=1 local ok,v=pcall(function() return B.encode(i[p]) end)
 local cur=ok and H:JSONEncode({value=v}) or "unreadable"
 if cur~=old then
 if allow and C.allowed[i] and C.allowed[i][p]~=nil and (cur==H:JSONEncode({value=B.encode(C.allowed[i][p])}) or (typeof(i[p])=="number" and typeof(C.allowed[i][p])=="number" and math.abs(i[p]-C.allowed[i][p])<0.000001)) then a.allowedChanges+=1
 else table.insert(a.unexpected,r.path.." "..p) end end end
 local tags=i:GetTags() table.sort(tags)
 if B.attrs(i)~=r.attributes then table.insert(a.unexpected,r.path.." Attributes") end
 if H:JSONEncode(tags)~=r.tags then table.insert(a.unexpected,r.path.." Tags") end end
 if n%1000==0 then task.wait() end end return a
end
local result={checkedAt=DateTime.now():ToIsoDate(),original=audit(B.records,false),phase7=audit(C.records,true),newInstances={},draftVisibilityErrors={},safetyErrors={},completedPlacementErrors={},assembly={parts=0,models=0,scripts=0},workspaceParts=0}
local known={} for _,r in C.records do known[r.instance]=true end
for _,root in C.roots do for _,i in root:GetDescendants() do if included(i) and not known[i] then table.insert(result.newInstances,{path=i:GetFullName(),class=i.ClassName}) end end end
local old=_G.DustyFinds_Phase6FinalBefore
for _,v in old.visibility do local i=v.instance if i:GetFullName()~=v.path or i[v.property]~=v.after then table.insert(result.draftVisibilityErrors,v.path) end end
for _,p in old.placements do local m=p.instance if m:GetFullName()~=p.afterPath or m:GetPivot()~=CFrame.new(table.unpack(p.pivot)) or m:GetScale()~=p.scale then table.insert(result.completedPlacementErrors,p.afterPath) end end
result.clockCrownUnchanged=old.crown.Parent==old.crownParent and old.crown:GetPivot()==old.crownPivot
for _,i in workspace.CanalTownAssembly:GetDescendants() do
 if i:IsA("Model") then result.assembly.models+=1 end
 if i:IsA("LuaSourceContainer") then result.assembly.scripts+=1 end
 if i:IsA("BasePart") then result.assembly.parts+=1 if not i.Anchored or i.CanCollide or i.CanTouch or i.CanQuery then table.insert(result.safetyErrors,i:GetFullName()) end end
end
for _,i in workspace:GetDescendants() do if i:IsA("BasePart") then result.workspaceParts+=1 end end
return H:JSONEncode(result)
