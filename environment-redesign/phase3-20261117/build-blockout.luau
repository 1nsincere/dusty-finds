-- Phase 3 visual blockout only. Inert authoring source, never synced as game code.
-- Creates only Workspace.CanalTownRedesign; all new parts are non-colliding.
local KEY="DustyFinds_CanalTown_Phase3_20261117"
assert(_G[KEY],"Capture the preservation baseline before building")
assert(game.PlaceId==113871213495650,"Wrong place")
assert(workspace:FindFirstChild("CanalTownRedesign")==nil,"Blockout already exists; do not duplicate")
local root=Instance.new("Folder")
root.Name="CanalTownRedesign"
root:SetAttribute("Phase","3 - visual blockout")
root:SetAttribute("GameplayEnabled",false)
root:SetAttribute("ApprovalRequired","Phase 4 export test; walkable collision not approved")
local function group(n) local f=Instance.new("Folder") f.Name=n f.Parent=root return f end
local canals=group("Canals") local bridges=group("Bridges") local buildings=group("Neighborhoods") local routes=group("RouteMarkers") local annotations=group("Annotations")
local colors={water=Color3.fromRGB(42,160,173),stone=Color3.fromRGB(227,213,190),cream=Color3.fromRGB(247,232,201),rose=Color3.fromRGB(222,166,164),mint=Color3.fromRGB(159,196,176),yellow=Color3.fromRGB(233,202,134),lilac=Color3.fromRGB(183,172,204),roof=Color3.fromRGB(180,103,75),route=Color3.fromRGB(239,212,149)}
local function rect(parent,name,x1,x2,z1,z2,bottom,height,color,transparency)
 local p=Instance.new("Part") p.Name=name p.Size=Vector3.new(x2-x1,height,z2-z1)
 p.CFrame=CFrame.new((x1+x2)/2,bottom+height/2,(z1+z2)/2)
 p.Color=color p.Material=Enum.Material.SmoothPlastic p.Transparency=transparency or 0
 p.Anchored=true p.CanCollide=false p.CanTouch=false p.CanQuery=false p.CastShadow=false
 p.TopSurface=Enum.SurfaceType.Smooth p.BottomSurface=Enum.SurfaceType.Smooth
 p:SetAttribute("Phase3Blockout",true) p.Parent=parent return p
end
local function label(parent,name,text,x,y,z,width)
 local p=rect(parent,name.."_Anchor",x-.05,x+.05,z-.05,z+.05,y,.1,colors.cream,1)
 local g=Instance.new("BillboardGui") g.Name="BlockoutLabel" g.Size=UDim2.fromOffset(width or 210,42) g.MaxDistance=85 g.AlwaysOnTop=false g.StudsOffset=Vector3.new(0,1,0) g.Parent=p
 local t=Instance.new("TextLabel") t.Name="Text" t.Size=UDim2.fromScale(1,1) t.BackgroundColor3=Color3.fromRGB(37,52,56) t.BackgroundTransparency=.15 t.BorderSizePixel=0 t.Text=text t.TextColor3=Color3.fromRGB(255,245,220) t.TextSize=14 t.TextWrapped=true t.Font=Enum.Font.GothamMedium t.Parent=g
 return p
end
local waterSegments={
 {"WestCanal",-188,-178,-140,244},{"EastCanal",16,26,-140,244},
 {"NorthwestBend",-188,-160,238,246},{"NorthwestRiser",-170,-160,238,274},
 {"NortheastBend",0,26,238,246},{"NortheastRiser",0,10,238,274},
 {"NorthernConnection",-170,10,268,274}}
for _,d in waterSegments do local p=rect(canals,d[1],d[2],d[3],d[4],d[5],1.43,.04,colors.water,.08) p:SetAttribute("OrnamentalOnly",true) end
label(annotations,"WestWaterLabel","WEST CANAL / 10 studs",-183,4,166)
label(annotations,"EastWaterLabel","EAST CANAL / 10 studs",21,4,166)
local bridgeDefs={
 {"WestGardenBridge",-194,-172,114,122},{"EastNeighborhoodBridge",10,32,114,122},
 {"WestArrivalBridge",-194,-172,-126,-118},{"EastArrivalBridge",10,32,-126,-118}}
for _,d in bridgeDefs do
 local m=Instance.new("Model") m.Name=d[1] m.Parent=bridges
 rect(m,"Deck_VisualOnly",d[2],d[3],d[4],d[5],2.1,.5,colors.stone)
 rect(m,"RailNorth",d[2],d[3],d[5]-.25,d[5],2.6,2,colors.stone)
 rect(m,"RailSouth",d[2],d[3],d[4],d[4]+.25,2.6,2,colors.stone)
 label(m,"BridgeLabel","BRIDGE / COLLISION OFF",(d[2]+d[3])/2,5,(d[4]+d[5])/2,190)
end
local function mass(name,text,x1,x2,z1,z2,height,color)
 local m=Instance.new("Model") m.Name=name m.Parent=buildings
 rect(m,"BuildingMass",x1,x2,z1,z2,.5,height,color)
 rect(m,"RoofMass",x1,x2,z1,z2,.5+height,.7,colors.roof)
 label(m,"Label",text,(x1+x2)/2,height+2,(z1+z2)/2)
 return m
end
mass("WestHomes_South","WEST HOMES",-160,-144,82,94,18,colors.rose)
mass("WestHomes_North","WEST HOMES",-160,-144,94,106,21,colors.yellow)
mass("EastHomes_South","EAST HOMES",-18,2,82,94,18,colors.mint)
mass("EastHomes_North","EAST HOMES",-18,2,94,106,21,colors.lilac)
mass("PandesalBakery","PANDESAL BAKERY",-172,-148,112,132,13,colors.yellow)
mass("SariSariStore","SARI-SARI STORE",-14,10,112,132,12,colors.mint)
mass("SupermarketConcept","SMALL MART / CONCEPT PENDING",-160,-144,-106,-82,14,colors.lilac)
mass("FastFoodConcept","FAST FOOD / CONCEPT PENDING",-18,2,-106,-82,14,colors.rose)
local court=rect(buildings,"HalfCourt_VisualOnly",-172,-144,-144,-108,1.48,.04,colors.mint,.18)
court:SetAttribute("DesignCorrection","Moved south to avoid future plot expansions")
label(buildings,"CourtLabel","DECORATIVE HALF-COURT",-158,3,-126)
local routeDefs={
 {"WestCanalWalk",-176,-166,-140,140},{"EastCanalWalk",6,14,-140,160},
 {"NorthwestConnection",-176,-94,174,182},{"NortheastConnection",-66,14,170,178},
 {"SouthwestConnection",-176,-94,-167,-159},{"SoutheastConnection",-66,14,-167,-159}}
for _,d in routeDefs do rect(routes,d[1],d[2],d[3],d[4],d[5],1.49,.025,colors.route,.45) end
local identities={
 {"P1_BougainvilleaCourt","P1: BOUGAINVILLEA COURT",-171,48,colors.rose},
 {"P2_BarangayWalk","P2: BARANGAY WALK",-171,0,colors.mint},
 {"P3_WorkshopCorner","P3: WORKSHOP CORNER",-171,-48,colors.yellow},
 {"P4_CanalGarden","P4: CANAL GARDEN",10,48,colors.mint},
 {"P5_FiestaWalk","P5: FIESTA WALK",10,0,colors.lilac},
 {"P6_SouthGateCorner","P6: SOUTH GATE CORNER",10,-48,colors.rose}}
for _,d in identities do label(annotations,d[1],d[2],d[3],4,d[4]) end
label(annotations,"ApprovalNotice","PHASE 3 VISUAL BLOCKOUT / NO NEW COLLISION",-80,5,-161,330)
root.Parent=workspace
local parts=0 for _,p in root:GetDescendants() do if p:IsA("BasePart") then parts+=1 end end
return game:GetService("HttpService"):JSONEncode({root=root:GetFullName(),parts=parts,descendants=#root:GetDescendants(),existingObjectsModified=0})
