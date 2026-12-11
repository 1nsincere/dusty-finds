-- BuildIntroSet.luau: builds the Studio objects for the new-player intro "The Last Lantern" (docs/24) under workspace.Intro.
-- HOW TO USE (Studio, EDIT mode): paste this whole file into the Command Bar and press Enter, then File > Save.
-- Safe to run again: it rebuilds only workspace.Intro (nothing else in the map is touched).
-- What it makes:
--   Intro.PierArrival  invisible spot at the sea end of the Lagoon pier by the Pantalan jeepney stop (the player lands here)
--   Intro.LolaSpot     invisible spot at the land end of that pier, facing the arrival (Lola Idang stands here)
--   Intro.Plaza.HeartPedestal  the "Puso ng Bayan" stone pedestal on the plaza ring path, in front of the seasonal tree,
--                     facing the south bridge. PrimaryPart = Column; attachment Top.LanternSocket = where the lantern sits;
--                     part HeartGlow = the brass ring that turns Neon when the lantern is placed (IntroController).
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

root.Parent = workspace
print("[BuildIntroSet] built workspace.Intro: PierArrival, LolaSpot, Plaza.HeartPedestal (top at y", PLAZA.Y + 4.7, ")")
