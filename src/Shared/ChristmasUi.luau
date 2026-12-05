-- ChristmasUi.luau (ReplicatedStorage.Shared.ChristmasUi)
-- Purpose: the Pasko (Filipino Christmas) look for SCREENS: swaying parols hanging from the top edge, a light fall of snow-sparkles
-- and a warm vignette, a garland of bulbs, and little light strings on the HUD buttons (ButtonLights). One helper so the loading screen, the title menu and the HUD all decorate the same way, subtle on purpose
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

-- ===== Christmas lights on HUD buttons (Sean + Claude, 2026-12-05; replaced the snow caps) =====
-- A little string of bulbs along the top edge of a HUD button: a dark wire hanging in two soft swags, 4-7 round bulbs in the
-- Pasko colours under it, each with a soft halo. They twinkle out of step (one shared, throttled loop for every button), or
-- stay lit and still with ChristmasUi.SetCalm(true) (Reduce effects). Rides on the tile's face (DfFace), so it moves with the
-- face on hover / press. Never blocks a tap (Active = false everywhere) and never changes the button itself.

local WIRE = Color3.fromRGB(34, 52, 38) -- dark green-black, like real light-string wire
local CAP = Color3.fromRGB(70, 74, 70)
local BULB_COLORS = {
	Color3.fromRGB(255, 82, 74), -- red
	Color3.fromRGB(255, 206, 84), -- gold
	Color3.fromRGB(96, 214, 120), -- green
	Color3.fromRGB(255, 244, 214), -- warm white
	Color3.fromRGB(96, 168, 255), -- blue
}

local bulbs: { { bulb: Frame, halo: Frame, phase: number } } = {}
local lightLoop: RBXScriptConnection? = nil
local calm = false

local function round(f: Frame, radius: UDim?)
	Instance.new("UICorner", f).CornerRadius = radius or UDim.new(0.5, 0)
end

local function paint(entry, s: number)
	entry.bulb.BackgroundTransparency = 0.35 * (1 - s)
	entry.halo.BackgroundTransparency = 0.92 - 0.42 * s
end

-- Reduce effects: bulbs stay fully lit and stop twinkling.
function ChristmasUi.SetCalm(on: boolean)
	calm = on
	for _, entry in bulbs do
		paint(entry, 1)
	end
end

local function startLightLoop()
	if lightLoop then
		return
	end
	local acc = 0
	lightLoop = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 or calm then
			return
		end
		acc = 0
		local t = os.clock()
		for i = #bulbs, 1, -1 do
			local entry = bulbs[i]
			if entry.bulb.Parent == nil then
				table.remove(bulbs, i)
			else
				-- slow breathing, now and then a brighter flash
				paint(entry, 0.55 + 0.45 * math.sin(t * 2.2 + entry.phase))
			end
		end
	end)
end

-- The wire's height (px from the top of the string) at x (0..1): two swags hanging between three hooks.
local function wireY(x: number): number
	return 2 + 4 * math.sin(math.pi * ((x * 2) % 1))
end

-- Lights along the top of a HUD button. Safe to call twice on the same button.
function ChristmasUi.ButtonLights(button: GuiObject)
	if not ChristmasUi.IsActive() then
		return
	end
	local face = button:FindFirstChild("DfFace") -- HudKit tiles: ride on the face so the lights move with it
	local host: GuiObject = if face and face:IsA("GuiObject") then face else button
	if host:FindFirstChild("PaskoLights") then
		return
	end
	local z = 8 -- above the tile's label (7) and sparkle (6); the HUD uses Sibling ZIndex
	local strand = frame(host, {
		Name = "PaskoLights", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -5),
		Size = UDim2.new(1, -6, 0, 16), ZIndex = z, Active = false,
	})
	local built = 0
	local function build()
		local width = math.floor(strand.AbsoluteSize.X)
		if width < 20 or width == built then
			return
		end
		built = width
		for _, child in strand:GetChildren() do
			child:Destroy()
		end
		-- the wire: short straight pieces along the swags
		local pieces = 12
		for k = 0, pieces - 1 do
			local x1, x2 = k / pieces, (k + 1) / pieces
			local p1 = Vector2.new(x1 * width, wireY(x1))
			local p2 = Vector2.new(x2 * width, wireY(x2 - 1e-4))
			local d = p2 - p1
			frame(strand, {
				Name = "Wire", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((p1.X + p2.X) / 2, (p1.Y + p2.Y) / 2),
				Size = UDim2.fromOffset(d.Magnitude + 1, 1.5), Rotation = math.deg(math.atan2(d.Y, d.X)), BackgroundColor3 = WIRE,
				ZIndex = z, Active = false,
			})
		end
		-- the bulbs, hanging from the wire, never right on a hook
		local count = math.clamp(math.floor(width / 15), 4, 7)
		for i = 1, count do
			local x = (i - 0.5) / count
			local y = wireY(x)
			local color = BULB_COLORS[(i + math.floor(width)) % #BULB_COLORS + 1]
			frame(strand, {
				Name = "Cap", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x * width, y), Size = UDim2.fromOffset(4, 3),
				BackgroundColor3 = CAP, ZIndex = z + 1, Active = false,
			})
			local halo = frame(strand, {
				Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x * width, y + 7), Size = UDim2.fromOffset(13, 13),
				BackgroundColor3 = color, BackgroundTransparency = 0.6, ZIndex = z, Active = false,
			})
			round(halo)
			local bulb = frame(strand, {
				Name = "Bulb", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x * width, y + 2), Size = UDim2.fromOffset(6, 8),
				BackgroundColor3 = color, ZIndex = z + 2, Active = false,
			})
			round(bulb)
			local rim = Instance.new("UIStroke")
			rim.Color = color:Lerp(Color3.new(0, 0, 0), 0.45)
			rim.Thickness = 1
			rim.Parent = bulb
			-- a tiny white shine on each bulb
			local shine = frame(bulb, {
				Name = "Shine", Position = UDim2.fromOffset(1, 1), Size = UDim2.fromOffset(2, 3), BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.25, ZIndex = z + 3, Active = false,
			})
			round(shine)
			local entry = { bulb = bulb, halo = halo, phase = (#bulbs * 1.93 + i * 2.4) % (2 * math.pi) }
			table.insert(bulbs, entry)
			paint(entry, 1)
		end
	end
	strand:GetPropertyChangedSignal("AbsoluteSize"):Connect(build)
	build()
	startLightLoop()
end

return ChristmasUi
