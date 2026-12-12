-- BuildIntroSet.luau: builds the Studio objects for the new-player intro "The Last Lantern" (docs/24) under workspace.Intro.
-- HOW TO USE (Studio, EDIT mode): paste this whole file into the Command Bar and press Enter, then File > Save.
-- Safe to run again: it rebuilds only workspace.Intro (nothing else in the map is touched).
-- What it makes:
--   Intro.PierArrival  invisible spot at the sea end of the Lagoon pier by the Pantalan jeepney stop (the player lands here)
--   Intro.LolaSpot     invisible spot at the land end of that pier, facing the arrival (Lola Idang stands here)
--   Intro.Plaza.HeartPedestal  the "Puso ng Bayan" stone pedestal on the plaza ring path, in front of the seasonal tree,
--                     facing the south bridge. PrimaryPart = Column; attachment Top.LanternSocket = where the lantern sits;
--                     part HeartGlow = the brass ring that turns Neon when the lantern is placed (IntroController).
--   Intro.Plaza.LolaStall  Lola's workbench cart beside the pedestal; the intro restores the lantern here (a bench Part with
--                     ItemAnchor + CameraPoint children, light ItemAnchor.StallLight).
-- Positions: measured 2026-12-08 (pier top y 5.05 at x -10; plaza top y 18.45 at x -80). Owner: Dev 1 (Ace). Studio-only tool.

local PIER_X, PIER_TOP = -10, 5.05
local PIER_SEA_Z, PIER_LAND_Z = -384, -366 -- -384, not the pier's end: Sea.ViewSeat sits at z -389 and would seat the player
local PLAZA = Vector3.new(-80, 18.45, -18) -- ground point of the pedestal (the tree stands at -80, 0)

local old = workspace:FindFirstChild("Intro")
if old then
	old:Destroy()
end
local root = Instance.new("Folder")
root.Name = "Intro"

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

-- spots (invisible, no collision): the intro camera and Lola read their CFrames
part({
	Name = "PierArrival", Size = Vector3.new(2, 1, 2), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false,
	CFrame = CFrame.lookAt(Vector3.new(PIER_X, PIER_TOP + 3, PIER_SEA_Z), Vector3.new(PIER_X, PIER_TOP + 3, PIER_LAND_Z)),
	Parent = root,
})
part({
	Name = "LolaSpot", Size = Vector3.new(2, 1, 2), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false,
	CFrame = CFrame.lookAt(Vector3.new(PIER_X, PIER_TOP + 3, PIER_LAND_Z), Vector3.new(PIER_X, PIER_TOP + 3, PIER_SEA_Z)),
	Parent = root,
})

-- the Heart of the Town pedestal
local plaza = Instance.new("Folder")
plaza.Name = "Plaza"
plaza.Parent = root
local ped = Instance.new("Model")
ped.Name = "HeartPedestal"
ped.Parent = plaza

local STONE = Color3.fromRGB(214, 196, 168)
local DARK = Color3.fromRGB(150, 128, 104)
local BRASS = Color3.fromRGB(184, 137, 58)
local face = CFrame.lookAt(PLAZA, PLAZA + Vector3.new(0, 0, -1)) -- front faces the south bridge (-Z)
local up = CFrame.Angles(0, 0, math.rad(90)) -- a Cylinder's axis is X: turn it upright

local function disc(name: string, height: number, diameter: number, y: number, color: Color3, material: Enum.Material): Part
	return part({
		Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter),
		CFrame = face * CFrame.new(0, y + height / 2, 0) * up, Color = color, Material = material, Parent = ped,
	})
end

disc("Step", 0.5, 7, 0, DARK, Enum.Material.Cobblestone)
disc("Base", 0.9, 5.2, 0.5, STONE, Enum.Material.Limestone)
local column = disc("Column", 2.6, 2.6, 1.4, STONE, Enum.Material.Marble)
disc("Collar", 0.35, 3.2, 4.0, DARK, Enum.Material.Limestone)
local top = disc("Top", 0.35, 3.8, 4.35, STONE, Enum.Material.Marble)
local glow = disc("HeartGlow", 0.12, 3.9, 4.32, BRASS, Enum.Material.Metal) -- a brass ring just under the top's rim
glow.CanCollide = false
ped.PrimaryPart = column

local socket = Instance.new("Attachment")
socket.Name = "LanternSocket"
socket.Parent = top
socket.WorldCFrame = face * CFrame.new(0, 4.7, 0) -- on the flat top, upright

-- a small plaque on the front: "PUSO NG BAYAN" (Heart of the Town)
local plaque = part({
	Name = "Plaque", Size = Vector3.new(2.6, 0.9, 0.15), Color = BRASS, Material = Enum.Material.Metal,
	CFrame = face * CFrame.new(0, 2.7, -1.36), CanCollide = false, Parent = ped,
})
local gui = Instance.new("SurfaceGui")
gui.Face = Enum.NormalId.Front
gui.CanvasSize = Vector2.new(260, 90)
gui.LightInfluence = 1
gui.Parent = plaque
local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(1, 1)
label.BackgroundTransparency = 1
label.Text = "PUSO NG BAYAN"
label.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
label.TextColor3 = Color3.fromRGB(60, 40, 20)
label.TextScaled = true
label.Parent = gui

-- Lola's stall (movie cut, 2026-12-12): her old workbench cart on the grass east of the bridge path, 6 studs from the
-- pedestal. The lantern is restored HERE (RestorationService accepts bench "IntroStall" for the Last Lantern only).
-- Built like a shop bench: the Part itself is the bench, children ItemAnchor + CameraPoint (RestorationView needs both),
-- the front faces west (the player stands on the path at about (-76, -23)). StallLight brightens as the restore goes on.
local function buildStall(parent: Instance)
	local WOOD = Color3.fromRGB(122, 84, 52)
	local CLOTH = Color3.fromRGB(176, 66, 56)
	local at = Vector3.new(-71, 18.35, -23) -- ground (grass island, y 18.35)
	local size = Vector3.new(6.3, 3.675, 3.15) -- the same as a shop bench, so the camera and item sit the same way
	local frame = CFrame.lookAt(at + Vector3.new(0, size.Y / 2, 0), at + Vector3.new(-1, size.Y / 2, 0))
	local stall = part({ Name = "LolaStall", Size = size, CFrame = frame, Color = WOOD, Material = Enum.Material.WoodPlanks, Parent = parent })
	part({ Name = "ItemAnchor", Size = Vector3.new(1.4, 0.28, 1.4), CFrame = frame * CFrame.new(0, 1.9425, 0), Transparency = 1,
		CanCollide = false, CanQuery = false, CanTouch = false, Parent = stall })
	part({ Name = "CameraPoint", Size = Vector3.new(1.4, 1.4, 1.4), CFrame = frame * CFrame.new(0, 6.5625, -5.775), Transparency = 1,
		CanCollide = false, CanQuery = false, CanTouch = false, Parent = stall })
	local dress = Instance.new("Model")
	dress.Name = "Dress"
	dress.Parent = stall
	-- cart wheels at the back corners, two canopy poles, a striped cloth roof
	for _, x in { -2.6, 2.6 } do
		part({ Name = "Wheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 2.6, 2.6), Color = Color3.fromRGB(60, 44, 30),
			Material = Enum.Material.Wood, CFrame = frame * CFrame.new(x * 1.24, -0.55, 1.2), -- a Cylinder's axis is X: the axle runs left-right already
			CanCollide = false, Parent = dress })
		part({ Name = "Pole", Size = Vector3.new(0.25, 5.2, 0.25), Color = WOOD, Material = Enum.Material.Wood,
			CFrame = frame * CFrame.new(x, size.Y / 2 + 2.6, 1.3), CanCollide = false, Parent = dress })
	end
	for i = 0, 5 do
		part({ Name = "Canopy", Size = Vector3.new(1.2, 0.15, 4.2), Color = if i % 2 == 0 then CLOTH else Color3.fromRGB(240, 228, 206),
			Material = Enum.Material.Fabric, CFrame = frame * CFrame.new(-3 + i * 1.2, size.Y / 2 + 5.3, 0.2) * CFrame.Angles(math.rad(-10), 0, 0),
			CanCollide = false, Parent = dress })
	end
	-- the light the restore wakes up (IntroController sets its Brightness step by step)
	local light = Instance.new("PointLight")
	light.Name = "StallLight"
	light.Color, light.Brightness, light.Range, light.Shadows = Color3.fromRGB(255, 196, 110), 0, 22, false
	light.Parent = stall:FindFirstChild("ItemAnchor") :: Instance
	return stall
end
buildStall(plaza)

root.Parent = workspace
print("[BuildIntroSet] built workspace.Intro: PierArrival, LolaSpot, Plaza.HeartPedestal (top at y", PLAZA.Y + 4.7, "), Plaza.LolaStall")
