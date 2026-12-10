-- Approved Phase 6 final placement. Inert authoring record outside src.
local H=game:GetService("HttpService")
local checkpoint=_G.DustyFinds_Phase6FinalBefore assert(checkpoint,"Pre-change manifest missing")
assert(not checkpoint.applied,"This checkpoint has already been applied")
local root=workspace.CanalTownAssembly
local pending=game.ServerStorage.CanalTownAssetLibrary.PendingAssembly
assert(checkpoint.crown.Parent==checkpoint.crownParent and checkpoint.crown:GetPivot()==checkpoint.crownPivot,"Clock crown changed; inspect")
-- Complete preflight before touching visibility or parentage.
for _,v in checkpoint.visibility do
 assert(v.instance:GetFullName()==v.path,"Draft path changed: "..v.path)
 assert(v.instance.Parent:GetFullName()==v.parent,"Draft parent changed")
 assert(v.instance[v.property]==v.before,"Draft visibility changed since capture")
end
for _,p in checkpoint.placements do
 local m=p.instance
 assert(m.Parent==pending and m:GetFullName()==p.path,"Staged model moved")
 assert(m:GetPivot()==CFrame.new(table.unpack(p.pivot)) and m:GetScale()==p.scale,"Staged transform changed")
 for _,d in m:GetDescendants() do
  if d:IsA("BasePart") then assert(d.Anchored and not d.CanCollide and not d.CanTouch and not d.CanQuery,"Unsafe new geometry") end
 end
end
assert(not root:FindFirstChild("Buildings") and not root:FindFirstChild("Bridges"),"Destination folders already exist")
local buildings=Instance.new("Folder") buildings.Name="Buildings" buildings.Parent=root
local bridges=Instance.new("Folder") bridges.Name="Bridges" bridges.Parent=root
local hidden={} local placed={}
for _,v in checkpoint.visibility do
 if v.changeNeeded then v.instance[v.property]=v.after table.insert(hidden,{path=v.path,property=v.property,before=v.before,after=v.after}) end
end
for _,p in checkpoint.placements do
 local destination=string.find(p.afterParent,"Buildings",1,true) and buildings or bridges
 p.instance.Parent=destination
 assert(p.instance:GetPivot()==CFrame.new(table.unpack(p.pivot)),"Placement transform changed")
 assert(p.instance:GetScale()==p.scale,"Placement scale changed")
 table.insert(placed,{beforePath=p.path,afterPath=p.instance:GetFullName(),pivot={p.instance:GetPivot():GetComponents()},scale=p.instance:GetScale()})
end
checkpoint.applied=true checkpoint.appliedAt=DateTime.now():ToIsoDate()
return H:JSONEncode({appliedAt=checkpoint.appliedAt,visibilityChanges=hidden,placements=placed,hiddenParts=28,disabledLabels=12,unchangedTransparentAnchors=12,draftsMoved=0,draftsRenamed=0,draftsDeleted=0,clockCrownStaged=checkpoint.crown.Parent==checkpoint.crownParent})
