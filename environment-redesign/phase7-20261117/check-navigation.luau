local H=game.HttpService local parts={}
for _,r in {workspace.CanalTownAssembly,workspace.CanalTownRedesign.Canals} do for _,p in r:GetDescendants() do if p:IsA("BasePart") and p.Transparency<.95 then table.insert(parts,p) end end end
local function corners(cf,size,reference)
 local low=Vector3.new(math.huge,math.huge,math.huge) local high=-low
 for _,x in {-1,1} do for _,y in {-1,1} do for _,z in {-1,1} do
 local v=reference:PointToObjectSpace(cf:PointToWorldSpace(size*Vector3.new(x,y,z)/2))
 low=Vector3.new(math.min(low.X,v.X),math.min(low.Y,v.Y),math.min(low.Z,v.Z))
 high=Vector3.new(math.max(high.X,v.X),math.max(high.Y,v.Y),math.max(high.Z,v.Z))
 end end end return low,high end
local function boxCandidates(cf,size)
 local hit={} for _,p in parts do local lo,hi=corners(p.CFrame,p.Size,cf) local half=size/2
 if lo.X<half.X and hi.X>-half.X and lo.Y<half.Y and hi.Y>-half.Y and lo.Z<half.Z and hi.Z>-half.Z then table.insert(hit,p:GetFullName()) end end return hit end
local function segment(a,b,radius)
 local hit={} local seen={} local steps=math.max(1,math.ceil((b-a).Magnitude/.5))
 for n=0,steps do local pos=a:Lerp(b,n/steps) for _,p in parts do if not seen[p] then
 local q=p.CFrame:PointToObjectSpace(pos) local s=p.Size/2+Vector3.new(radius,2,radius)
 if math.abs(q.X)<s.X and math.abs(q.Y)<s.Y and math.abs(q.Z)<s.Z then seen[p]=true table.insert(hit,p:GetFullName()) end
 end end end return hit end
local out={method="Conservative visual bounding-box checks, not collision/pathfinding or NPC traversal tests",plots={},interactions={},proposedPlanters={}}
for _,plot in workspace.Plots:GetChildren() do
 local path=plot.CustomerPath local floor=plot.Floor local row={plot=plot.Name,routes={},benches={},expansions={}}
 local ordered={path.Exit,path.Door,path.Browse1,path.Browse2,path.Browse3,path.CounterSpot,path.Exit}
 for n=1,#ordered-1 do local a,b=ordered[n],ordered[n+1] table.insert(row.routes,{from=a.Name,to=b.Name,candidates=segment(a.Position+Vector3.new(0,2.5,0),b.Position+Vector3.new(0,2.5,0),1.5)}) end
 row.doorSightline=segment(path.Exit.Position+Vector3.new(0,3,0),path.Door.Position+Vector3.new(0,3,0),0)
 for _,bench in plot.Benches:GetChildren() do if bench:IsA("BasePart") then table.insert(row.benches,{path=bench:GetFullName(),candidates=boxCandidates(bench.CFrame,bench.Size+Vector3.new(4,4,4))}) end end
 for _,template in game.ServerStorage.Expansions:GetChildren() do if template:IsA("Model") then
 local b,s=template:GetBoundingBox() local cf=floor.CFrame*template:GetPivot():ToObjectSpace(b)
 table.insert(row.expansions,{template=template.Name,worldCenter={cf.Position.X,cf.Position.Y,cf.Position.Z},size={s.X,s.Y,s.Z},candidates=boxCandidates(cf,s)})
 end end table.insert(out.plots,row)
end
for _,d in {{workspace.Environment.Districts.Museum.CollectionPedestal.PromptAnchor,Vector3.new(0,0,-12)},{workspace.Environment.Districts.Warehouse.SupplyCounter,Vector3.new(0,0,12)}} do
 table.insert(out.interactions,{anchor=d[1]:GetFullName(),from=tostring(d[1].Position+d[2]),to=tostring(d[1].Position),candidates=segment(d[1].Position+d[2],d[1].Position,1.5)})
end
for _,p in _G.DustyFinds_Phase7Before.plan.newPlanters do table.insert(out.proposedPlanters,{name=p.name,candidates=boxCandidates(CFrame.new(table.unpack(p.pivot))*CFrame.new(0,1,0),Vector3.new(3.08,1.87,1.4))}) end
return H:JSONEncode(out)
