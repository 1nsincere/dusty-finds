-- ChristmasUi.luau (ReplicatedStorage.Shared.ChristmasUi)
-- Purpose: the Pasko (Filipino Christmas) look for SCREENS: swaying parols hanging from the top edge, a light fall of snow-sparkles
-- and a warm vignette. One helper so the loading screen, the title menu and the HUD all decorate the same way, subtle on purpose
-- (free for everyone, never the "premium" pass look). Dec 1 - Jan 6 via Config.Seasons; Studio override Workspace.SeasonOverride.
-- Owner: Dev 1 (Ace) with Claude. Depends on: Config.Seasons. Pure client visuals, no saved data, no remotes.

local RunService = game:GetService("RunService")

local Seasons = require(script.Parent.Config.Seasons)

local ChristmasUi = {}

ChristmasUi.GOLD = Color3.fromRGB(255, 206, 110)
ChristmasUi.RED = Color3.fromRGB(214, 72, 64)
ChristmasUi.CREAM = Color3.fromRGB(255, 244, 214)
ChristmasUi.GREEN = Color3.fromRGB(86, 150, 98)

-- Is the Pasko season on? (UTC calendar like SeasonService, plus the Studio test override)
function ChristmasUi.IsActive(): boolean
	local override = if RunService:IsStudio() then workspace:GetAttribute("SeasonOverride") else nil
	if override == "Pasko" then
		return true
	elseif override == "None" then
		return false
	end
	local d = os.date("!*t", os.time())
	return Seasons.isActive("Pasko", d.month, d.day)
end

local PAROL_COLORS = {
	{ ChristmasUi.GOLD, ChristmasUi.RED },
	{ ChristmasUi.RED, ChristmasUi.GOLD },
	{ ChristmasUi.CREAM, ChristmasUi.GOLD },
	{ ChristmasUi.GREEN, ChristmasUi.GOLD },
}

local function frame(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end

-- One parol: a string, an eight-point star (two squares) with a glowing core, and three tails. Returns the wrapper (pivot = the top of the string).
local function parol(parent: Instance, x: number, stringLen: number, size: number, colors: { Color3 }, z: number): Frame
	local wrap = frame(parent, {
		Name = "Parol", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(x, 0, 0, -4),
		Size = UDim2.fromOffset(size, stringLen + size * 1.9), ZIndex = z,
	})
	frame(wrap, { Name = "String", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 1, 0, stringLen),
		BackgroundColor3 = Color3.fromRGB(235, 200, 130), BackgroundTransparency = 0.35, ZIndex = z })
	local cy = stringLen + size * 0.5
	local side = size * 0.66
	for i, rot in { 0, 45 } do
		local sq = frame(wrap, { Name = "Star" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, cy), Size = UDim2.fromOffset(side, side),
			Rotation = rot, BackgroundColor3 = colors[1], ZIndex = z + 1 })
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new(colors[1], colors[2])
		grad.Rotation = 90
		grad.Parent = sq
		local rim = Instance.new("UIStroke")
		rim.Color = Color3.fromRGB(255, 240, 200)
		rim.Transparency = 0.4
		rim.Thickness = 1
		rim.Parent = sq
	end
	local core = frame(wrap, { Name = "Core", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, cy), Size = UDim2.fromOffset(side * 0.42, side * 0.42),
		BackgroundColor3 = Color3.fromRGB(255, 250, 225), ZIndex = z + 2 })
	Instance.new("UICorner", core).CornerRadius = UDim.new(1, 0)
	for i, len in { 0.9, 1.25, 0.9 } do
		frame(wrap, { Name = "Tail" .. i, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, (i - 2) * size * 0.2, 0, cy + side * 0.7),
			Size = UDim2.fromOffset(math.max(2, size * 0.05), size * 0.6 * len), BackgroundColor3 = if i == 2 then colors[2] else colors[1], ZIndex = z })
	end
	return wrap
end

-- opts: count (parols, default 5), size (px, default 54), flakes (default 26), zIndex (default 20), vignette (default true).
-- Returns a function that removes everything. Does nothing (returns a no-op) outside the season.
function ChristmasUi.Decorate(parent: GuiObject, opts: { [string]: any }?): () -> ()
	local o = opts or {}
	if not ChristmasUi.IsActive() then
		return function() end
	end
	local z = o.zIndex or 20
	local root = frame(parent, { Name = "PaskoFx", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = z, Active = false })
	if o.vignette ~= false then
		-- a warm glow from the top corners
		local glow = frame(root, { Name = "Glow", Size = UDim2.fromScale(1, 0.35), BackgroundColor3 = Color3.fromRGB(255, 190, 90), BackgroundTransparency = 0.9, ZIndex = z })
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Transparency = NumberSequence.new(0, 1)
		g.Parent = glow
	end
	local count = o.count or 5
	local size = o.size or 54
	local parols: { { wrap: Frame, phase: number, core: Frame } } = {}
	for i = 1, count do
		local x = (i - 0.5) / count
		local stringLen = 14 + ((i * 37) % 5) * 12
		local wrap = parol(root, x, stringLen, size * (0.8 + ((i * 17) % 4) * 0.1), PAROL_COLORS[(i - 1) % #PAROL_COLORS + 1], z + 1)
		table.insert(parols, { wrap = wrap, phase = i * 1.7, core = wrap:FindFirstChild("Core") :: Frame })
	end
	local flakes: { { f: Frame, x: number, y: number, vy: number, vx: number, phase: number } } = {}
	for i = 1, (o.flakes or 26) do
		local s = 2 + (i % 3)
		local f = frame(root, { Name = "Flake", Size = UDim2.fromOffset(s, s), BackgroundColor3 = Color3.fromRGB(255, 252, 240), BackgroundTransparency = 0.2 + (i % 4) * 0.1, ZIndex = z })
		Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
		table.insert(flakes, { f = f, x = (i * 0.6180339) % 1, y = (i * 0.37) % 1, vy = 0.035 + (i % 5) * 0.012, vx = ((i % 3) - 1) * 0.01, phase = i })
	end
	local t0 = os.clock()
	local conn = RunService.Heartbeat:Connect(function(dt)
		local t = os.clock() - t0
		for _, p in parols do
			p.wrap.Rotation = math.sin(t * 1.2 + p.phase) * 5
			p.core.BackgroundTransparency = 0.05 + 0.3 * (0.5 + 0.5 * math.sin(t * 3 + p.phase * 2))
		end
		for _, fl in flakes do
			fl.y += fl.vy * dt
			fl.x += (fl.vx + math.sin(t + fl.phase) * 0.006) * dt
			if fl.y > 1.02 then
				fl.y = -0.02
				fl.x = (fl.x + 0.37) % 1
			end
			fl.f.Position = UDim2.fromScale(fl.x % 1, fl.y)
		end
	end)
	return function()
		conn:Disconnect()
		root:Destroy()
	end
end

-- A string of twinkling bulbs along the top edge of a screen (the in-game HUD). Subtle: small bulbs, gentle twinkle, no input.
-- Returns a cleanup function; a no-op outside the season.
function ChristmasUi.Garland(parent: GuiObject, opts: { [string]: any }?): (() -> ())
	local o = opts or {}
	if not ChristmasUi.IsActive() then
		return function() end
	end
	local z = o.zIndex or 2
	local root = frame(parent, { Name = "PaskoGarland", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), ZIndex = z, Active = false })
	local colors = { Color3.fromRGB(255, 120, 90), Color3.fromRGB(255, 214, 120), Color3.fromRGB(255, 244, 214), Color3.fromRGB(120, 210, 140) }
	local count = o.count or 46
	local bulbs: { { f: Frame, i: number } } = {}
	for i = 0, count - 1 do
		local x = (i + 0.5) / count
		local sag = math.sin(((i % 6) + 0.5) / 6 * math.pi) -- swags of six bulbs
		local b = frame(root, { Name = "Bulb", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(x, 0, 0, 1 + sag * 7), Size = UDim2.fromOffset(6, 8),
			BackgroundColor3 = colors[i % #colors + 1], ZIndex = z })
		Instance.new("UICorner", b).CornerRadius = UDim.new(0.5, 0)
		table.insert(bulbs, { f = b, i = i })
	end
	local t0 = os.clock()
	local acc = 0
	local conn = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.12 then
			return
		end
		acc = 0
		local t = os.clock() - t0
		for _, b in bulbs do
			b.f.BackgroundTransparency = 0.12 + 0.5 * (0.5 + 0.5 * math.sin(t * 3 + b.i * 0.9))
		end
	end)
	return function()
		conn:Disconnect()
		root:Destroy()
	end
end

-- ===== Snow caps on HUD buttons (restyled by Sean + Claude, 2026-12-05) =====
-- Cartoon snow in the HUD's own style: an ink outline around one soft silhouette (a drift, three lumps, two drips), an icy
-- shade underneath, a holly sprig on the left and one gold glint that twinkles. It sits on the tile's face (DfFace) so it
-- moves with the face on hover / press. All glints share ONE throttled loop (was one loop per button).

local SNOW = Color3.fromRGB(252, 253, 255)
local SNOW_SHADE = Color3.fromRGB(196, 222, 252)
local INK = Color3.fromRGB(43, 27, 20) -- same as UiSkin.COLORS.ink (Shared can't read the client's look modules)
local HOLLY = Color3.fromRGB(62, 150, 80)
local BERRY = Color3.fromRGB(226, 52, 52)

local function round(f: Frame, radius: UDim?)
	Instance.new("UICorner", f).CornerRadius = radius or UDim.new(0.5, 0)
end

-- One snow shape, bottom-anchored. Its ink copy (2 px bigger all round) goes one ZIndex below the fill, so where shapes
-- overlap the white fills hide each other's outlines and only the outer edge of the whole cap is drawn.
local function snowBlob(parent: Instance, name: string, position: UDim2, size: UDim2, z: number)
	local ink = frame(parent, {
		Name = name .. "Ink", AnchorPoint = Vector2.new(0.5, 1), Position = position + UDim2.fromOffset(0, 2), Size = size + UDim2.fromOffset(4, 4),
		BackgroundColor3 = INK, ZIndex = z, Active = false,
	})
	round(ink)
	local fill = frame(parent, { Name = name, AnchorPoint = Vector2.new(0.5, 1), Position = position, Size = size, BackgroundColor3 = SNOW, ZIndex = z + 1, Active = false })
	round(fill)
end

local glints: { { f: Frame, phase: number } } = {}
local glintLoop: RBXScriptConnection? = nil

local function startGlintLoop()
	if glintLoop then
		return
	end
	local acc = 0
	glintLoop = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.08 then
			return
		end
		acc = 0
		local t = os.clock()
		for i = #glints, 1, -1 do
			local g = glints[i]
			if g.f.Parent == nil then
				table.remove(glints, i)
			else
				local s = math.max(0, math.sin(t * 1.6 + g.phase)) -- off half the time, then a soft flash
				g.f.Size = UDim2.fromOffset(3 + 6 * s, 3 + 6 * s)
				g.f.Rotation = 45 * s
				for _, bar in g.f:GetChildren() do
					if bar:IsA("Frame") then
						bar.BackgroundTransparency = 1 - s
					end
				end
			end
		end
	end)
end

-- A holly sprig: two outlined leaves and two berries. `at` = its centre inside the cap.
local function holly(parent: Instance, at: UDim2, z: number)
	local sprig = frame(parent, { Name = "Holly", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(18, 12), ZIndex = z, Active = false })
	for i, rot in { -28, 28 } do
		local leaf = frame(sprig, {
			Name = "Leaf" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (i - 1.5) * 9, 0.5, 0), Size = UDim2.fromOffset(10, 6),
			Rotation = rot, BackgroundColor3 = HOLLY, ZIndex = z, Active = false,
		})
		round(leaf)
		local s = Instance.new("UIStroke")
		s.Color = INK
		s.Thickness = 1.5
		s.Parent = leaf
	end
	for i, offset in { Vector2.new(-2, 1), Vector2.new(2, -1) } do
		local berry = frame(sprig, {
			Name = "Berry" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, offset.X, 0.5, offset.Y), Size = UDim2.fromOffset(5, 5),
			BackgroundColor3 = BERRY, ZIndex = z + 1, Active = false,
		})
		round(berry)
		local s = Instance.new("UIStroke")
		s.Color = INK
		s.Thickness = 1.2
		s.Parent = berry
	end
end

-- Snow on top of a HUD button. Safe to call twice on the same button. It never blocks input and never changes the button's look.
function ChristmasUi.SnowCap(button: GuiObject)
	if not ChristmasUi.IsActive() then
		return
	end
	local face = button:FindFirstChild("DfFace") -- HudKit tiles: ride on the face so the snow moves with it
	local host: GuiObject = if face and face:IsA("GuiObject") then face else button
	if host:FindFirstChild("PaskoCap") then
		return
	end
	local z = 8 -- above the tile's label (7) and sparkle (6); the HUD uses Sibling ZIndex
	local cap = frame(host, {
		Name = "PaskoCap", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -9),
		Size = UDim2.new(1, -2, 0, 18), ZIndex = z, Active = false,
	})
	-- one silhouette: the drift along the edge, three lumps of different sizes, two drips over the face
	snowBlob(cap, "Drift", UDim2.new(0.5, 0, 0, 17), UDim2.new(1, -6, 0, 9), z)
	snowBlob(cap, "LumpL", UDim2.new(0.27, 0, 0, 13), UDim2.fromOffset(16, 11), z)
	snowBlob(cap, "LumpM", UDim2.new(0.54, 0, 0, 12), UDim2.fromOffset(20, 13), z)
	snowBlob(cap, "LumpR", UDim2.new(0.8, 0, 0, 14), UDim2.fromOffset(13, 9), z)
	snowBlob(cap, "DripA", UDim2.new(0.38, 0, 0, 22), UDim2.fromOffset(5, 10), z)
	snowBlob(cap, "DripB", UDim2.new(0.7, 0, 0, 20), UDim2.fromOffset(4, 7), z)
	-- an icy shade along the bottom of the drift gives it depth
	local shade = frame(cap, {
		Name = "Shade", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.new(1, -14, 0, 3),
		BackgroundColor3 = SNOW_SHADE, BackgroundTransparency = 0.25, ZIndex = z + 2, Active = false,
	})
	round(shade)
	holly(cap, UDim2.new(0.16, 0, 0, 7), z + 3)
	-- the glint: a small four-point star above the middle lump
	local glint = frame(cap, {
		Name = "Glint", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Position = UDim2.new(0.66, 0, 0, 0), Size = UDim2.fromOffset(3, 3),
		ZIndex = z + 3, Active = false,
	})
	for _, rot in { 0, 90 } do
		local bar = frame(glint, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 2), Rotation = rot,
			BackgroundColor3 = Color3.fromRGB(255, 236, 160), BackgroundTransparency = 1, ZIndex = z + 3, Active = false,
		})
		round(bar, UDim.new(0, 1))
	end
	table.insert(glints, { f = glint, phase = (#glints * 1.37) % (2 * math.pi) })
	startGlintLoop()
end

return ChristmasUi
