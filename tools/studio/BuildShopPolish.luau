-- BuildShopPolish.luau (2026-12-08): gives the shop's "floating" lamps real brackets, frames the ground-floor pedestal arches,
-- and moves the Beach main-shop lamps from the ceiling to the wall (there is no ceiling until the Showroom is built).
-- Studio EDIT mode, Command Bar, then File > Save. Re-running rebuilds ShopProps.LampBrackets / VaultDisplay.
-- Plot-local (Floor centre): left wall x -27.4; arches x -17.5..10.5, front z 24.1. VaultDisplay hides with the Back Room.
-- Owner: Dev 1 (Ace). Studio-only tool, never runs in the game.

local M = Enum.Material
local C = Color3.fromRGB
local V = Vector3.new
local CYL, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
local VERT = CFrame.Angles(0, 0, math.rad(90))
local FACE = CFrame.Angles(0, math.rad(90), 0)

local BRASS, WOOD, DARK = C(196, 156, 84), C(96, 52, 30), C(68, 36, 22)
local VELVET, CREAM, RATTAN, GLOW = C(34, 78, 74), C(244, 232, 204), C(190, 136, 74), C(255, 214, 150)

for _, plot in workspace.Plots:GetChildren() do
	local floor = plot.Floor.CFrame
	local function folder(parent, name)
		local old = parent:FindFirstChild(name)
		if old then
			old:Destroy() -- only ever our own previous build
		end
		local m = Instance.new("Model")
		m.Name = name
		m.Parent = parent
		return m
	end
	local function add(m, size, cf, color, mat, shape)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.Size, p.CFrame, p.Color, p.Material = size, floor * cf, color, mat or M.SmoothPlastic
		p.Parent = m
		return p
	end
	local function bar(m, a, b, thick, color, mat)
		return add(m, V(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, mat)
	end

	-- the four shelf lamps: backplate, swan-neck arm and a brass shade
	local brackets = folder(plot.ShopProps, "LampBrackets")
	for _, z in { -16.8, -4.2, 8.4, 21 } do
		add(brackets, V(0.25, 1.8, 1.1), CFrame.new(-27.25, 13.6, z), BRASS, M.Metal)
		bar(brackets, V(-27.2, 13.4, z), V(-25.6, 14.3, z), 0.22, BRASS, M.Metal)
		bar(brackets, V(-25.6, 14.3, z), V(-23.8, 13.8, z), 0.22, BRASS, M.Metal)
		add(brackets, V(0.3, 0.9, 0.9), CFrame.new(-23.8, 13.65, z) * VERT, BRASS, M.Metal, CYL)
		add(brackets, V(0.25, 1.4, 1.4), CFrame.new(-23.8, 13.35, z) * VERT, BRASS, M.Metal, CYL)
	end

	-- the pedestal arches: velvet niches, wooden pilasters, a cornice with a name board, arms for the little lamps
	local vault = folder(plot.ShopProps, "VaultDisplay")
	vault:SetAttribute("HideWithExpansion", "BackRoom")
	for _, x in { -14, -7, 0, 7 } do
		add(vault, V(6.6, 12, 0.2), CFrame.new(x, 6.7, 25.2), VELVET, M.Fabric)
		add(vault, V(0.25, 1.1, 1.1), CFrame.new(x, 12.75, 23.95) * FACE, BRASS, M.Metal, CYL)
		bar(vault, V(x, 11.55, 22.7), V(x, 12.4, 24.1), 0.16, BRASS, M.Metal)
	end
	for _, x in { -17.5, -10.5, -3.5, 3.5, 10.5 } do
		add(vault, V(1.1, 12.4, 0.6), CFrame.new(x, 6.9, 23.9), WOOD, M.Wood)
		add(vault, V(1.6, 1, 0.9), CFrame.new(x, 1.2, 23.85), DARK, M.Wood)
		add(vault, V(1.5, 0.5, 0.85), CFrame.new(x, 13, 23.85), BRASS, M.Metal)
	end
	add(vault, V(29.6, 1.8, 0.9), CFrame.new(-3.5, 14.1, 24.1), WOOD, M.Wood)
	add(vault, V(30.4, 0.45, 1.3), CFrame.new(-3.5, 15.2, 24.1), DARK, M.Wood)
	local board = add(vault, V(10, 1.3, 0.15), CFrame.new(-3.5, 14.1, 23.58), DARK, M.Wood)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundTransparency, label.Text = UDim2.fromScale(1, 1), 1, "THE COLLECTION"
	label.Font, label.TextScaled, label.TextColor3 = Enum.Font.Merriweather, true, CREAM
	label.Parent = gui
	gui.Parent = board

	-- Beach: rattan wall lanterns beside the door instead of ceiling pendants
	local beach = plot:FindFirstChild("ThemeInterior") and plot.ThemeInterior:FindFirstChild("Decor_Beach")
	local old = beach and beach:FindFirstChild("RattanLamps")
	if old then
		old:ClearAllChildren()
		for _, x in { -9, 9 } do
			add(old, V(1, 2, 0.2), CFrame.new(x, 11, -27.25), RATTAN, M.Wood)
			bar(old, V(x, 11.6, -27.2), V(x, 11.6, -25.9), 0.2, RATTAN, M.Wood)
			for i, d in { 0.7, 1.2, 1.6 } do
				add(old, V(0.25, d, d), CFrame.new(x, 11.5 - (i - 1) * 0.4, -25.9) * VERT, RATTAN, M.Wood, CYL)
			end
			local bulb = add(old, V(0.6, 0.6, 0.6), CFrame.new(x, 10.35, -25.9), GLOW, M.Neon, BALL)
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Shadows, light.Enabled = GLOW, 12, 0.6, false, false
			light.Parent = bulb
		end
		for _, p in old:GetChildren() do
			p:SetAttribute("SeasonShownTransparency", 0)
			p.Transparency = 1
		end
	end
end
return "shop polish built"
