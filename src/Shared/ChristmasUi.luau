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

-- A little snow cap on top of a HUD button (soft white drift with two bumps) and a tiny twinkling gold bulb in the corner.
-- Safe to call twice on the same button. Subtle: it never blocks input and never changes the button's own look.
function ChristmasUi.SnowCap(button: GuiObject)
	if button:FindFirstChild("PaskoCap") or not ChristmasUi.IsActive() then
		return
	end
	local cap = frame(button, { Name = "PaskoCap", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 5),
		Size = UDim2.new(0.86, 0, 0, 10), ZIndex = button.ZIndex + 5, Active = false })
	local drift = frame(cap, { Name = "Drift", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 0.62),
		BackgroundColor3 = Color3.fromRGB(250, 252, 255), ZIndex = cap.ZIndex })
	Instance.new("UICorner", drift).CornerRadius = UDim.new(0.5, 0)
	for i, xs in { 0.3, 0.64 } do
		local bump = frame(cap, { Name = "Bump" .. i, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(xs, 0.8), Size = UDim2.fromOffset(12 - i * 2, 8),
			BackgroundColor3 = Color3.fromRGB(250, 252, 255), ZIndex = cap.ZIndex })
		Instance.new("UICorner", bump).CornerRadius = UDim.new(0.5, 0)
	end
	local bulb = frame(button, { Name = "PaskoBulb", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(7, 7),
		BackgroundColor3 = Color3.fromRGB(255, 214, 120), ZIndex = button.ZIndex + 6, Active = false })
	Instance.new("UICorner", bulb).CornerRadius = UDim.new(0.5, 0)
	local phase = (#button.Name % 7) * 0.9
	task.spawn(function()
		while bulb.Parent do
			bulb.BackgroundTransparency = 0.1 + 0.55 * (0.5 + 0.5 * math.sin(os.clock() * 2.4 + phase))
			task.wait(0.15)
		end
	end)
end

return ChristmasUi
