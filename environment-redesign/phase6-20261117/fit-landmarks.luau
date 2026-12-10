local root=workspace.CanalTownAssembly local lib=game.ServerStorage.CanalTownAssetLibrary
assert(root:FindFirstChild("Landmarks")==nil,"Landmark fit set already exists")
local folder=Instance.new("Folder") folder.Name="Landmarks" folder.Parent=root
local rows={}
for _,name in {"MuseumPortico","ClockCrown","DepotCanopy","WarehouseTrim"} do
 local m=lib.PendingAssembly:FindFirstChild(name) assert(m,"Pending kit missing: "..name)
 for _,p in m:GetDescendants() do if p:IsA("BasePart") then assert(p.Anchored and not p.CanCollide and not p.CanTouch and not p.CanQuery) end end
 m:SetAttribute("PendingReason",nil) m:SetAttribute("FitReview","Visual review in progress; original landmark untouched")
 m.Parent=folder
 table.insert(rows,{name=name,pivot=tostring(m:GetPivot())})
end
return game:GetService("HttpService"):JSONEncode({placedForVisualReview=rows,originalObjectsChanged=0})
