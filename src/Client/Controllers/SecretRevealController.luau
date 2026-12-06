-- SecretRevealController.luau (StarterPlayerScripts.Client.Controllers.SecretRevealController)
-- Purpose: the whole-server cinematic when a SECRET skin appears at the skins stall or someone buys one (Ace, 2026-12-04:
-- "make it worth the title secret"). Listens to Remotes.Announcement; the server adds a third argument
-- { secret = "stock" | "bought", skinId = <id>, name = <buyer display name> } for Secret skins only (SkinService).
-- ~6.5 s: the screen dims, a slow sunburst opens behind a turning set crest (Bakunawa: the blood-moon corona; Perlas: a
-- pearl in a ring of bubbles), S E C R E T drops in letter by letter with a gold light sweeping across it, the skin's name in
-- calligraphy, who claimed it; embers (Bakunawa) or bubbles (Perlas) rise and glints pop round it. Bought = a heavier hit
-- (shake, louder). Follows Settings "Show announcements"; Reduce effects = no shake, no particles.
-- Owner: Dev 1 (Ace). Depends on: Remotes.Announcement, Config.Skins, ClientState, SecretFx (texture ids), SoundController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Skins = require(Shared:WaitForChild("Config"):WaitForChild("Skins"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local SecretFx = require(script.Parent.Parent:WaitForChild("SecretFx"))

local SecretRevealController = {}
local DEBUG = RunService:IsStudio()
local player = Players.LocalPlayer
local others: { [string]: any } = {}

local TITLE_FONT = Font.new(Font.fromEnum(Enum.Font.Bodoni).Family, Enum.FontWeight.Bold)
local NAME_FONT = Font.fromEnum(Enum.Font:FromName("Fondamento") or Enum.Font.Garamond)
local SMALL_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)

local GOLD = Color3.fromRGB(246, 206, 110)
local GOLD_DEEP = Color3.fromRGB(150, 98, 24)
local PALETTE = {
	bakunawa = { main = Color3.fromRGB(255, 52, 36), soft = Color3.fromRGB(255, 150, 90), dark = Color3.fromRGB(28, 4, 8), particle = "ember" },
	perlas = { main = Color3.fromRGB(120, 230, 240), soft = Color3.fromRGB(255, 214, 232), dark = Color3.fromRGB(4, 22, 30), particle = "bubble" },
	kitsune = { main = Color3.fromRGB(110, 165, 255), soft = Color3.fromRGB(226, 238, 255), dark = Color3.fromRGB(8, 10, 24), particle = "ember" },
}

local queue: { { kind: string, mode: string, skinName: string, who: string? } } = {}
local playing = false

local function log(...)
	if DEBUG then
		print("[SecretRevealController]", ...)
	end
end

local function calm(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

local function tween(o: Instance, s: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(o, TweenInfo.new(s, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function sound(name: string)
	local s = others.SoundController
	if s and s.Play then
		pcall(s.Play, name)
	end
end

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

local function image(parent: Instance, id: string, size: UDim2, pos: UDim2, color: Color3, transparency: number, z: number): ImageLabel
	return make("ImageLabel", {
		BackgroundTransparency = 1, Image = id, ImageColor3 = color, ImageTransparency = transparency, AnchorPoint = Vector2.new(0.5, 0.5),
		Size = size, Position = pos, ZIndex = z, Active = false,
	}, parent)
end

local function show(entry: { kind: string, mode: string, skinName: string, who: string? })
	local pal = PALETTE[entry.kind] or PALETTE.bakunawa
	local bought = entry.mode == "bought"
	local still = calm()
	local gui = make("ScreenGui", { Name = "SecretReveal", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 60 }, player:WaitForChild("PlayerGui"))
	local alive = true

	-- 1. the dim + a coloured vignette
	local dim = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = pal.dark, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1 }, gui)
	local vig = make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 0) }) }, dim)
	_ = vig
	tween(dim, 0.5, { BackgroundTransparency = 0.12 })

	-- 2. the stage: a square box in the middle that everything scales with
	local stage = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.62, 0.62), BackgroundTransparency = 1, ZIndex = 2 }, gui)
	make("UIAspectRatioConstraint", { AspectRatio = 1 }, stage)
	local burst = image(stage, SecretFx.TEX.sunburst, UDim2.fromScale(0.2, 0.2), UDim2.fromScale(0.5, 0.42), pal.main, 1, 2)
	local burst2 = image(stage, SecretFx.TEX.sunburst, UDim2.fromScale(0.2, 0.2), UDim2.fromScale(0.5, 0.42), GOLD, 1, 2)
	tween(burst, 1.4, { Size = UDim2.fromScale(1.9, 1.9), ImageTransparency = 0.25 })
	tween(burst2, 1.6, { Size = UDim2.fromScale(1.3, 1.3), ImageTransparency = 0.45 })

	-- 3. the crest: corona (Bakunawa) or a glowing pearl in a ring of bubbles (Perlas)
	local crest = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromScale(0.26, 0.26), BackgroundTransparency = 1, ZIndex = 4 }, stage)
	local crestScale = make("UIScale", { Scale = 0 }, crest)
	local ringImg
	if entry.kind == "bakunawa" then
		ringImg = image(crest, SecretFx.TEX.corona, UDim2.fromScale(1.6, 1.6), UDim2.fromScale(0.5, 0.5), pal.main, 0, 4)
		local moon = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.74, 0.74), BackgroundColor3 = Color3.fromRGB(255, 232, 184), BorderSizePixel = 0, ZIndex = 5 }, crest)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, moon)
		local shadow = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1.2, 0.45), Size = UDim2.fromScale(0.74, 0.74), BackgroundColor3 = Color3.fromRGB(12, 6, 10), BorderSizePixel = 0, ZIndex = 6 }, crest)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, shadow)
		make("UIStroke", { Color = GOLD, Thickness = 3 }, moon)
		task.delay(0.9, function()
			if alive then
				tween(shadow, 2.4, { Position = UDim2.fromScale(0.62, 0.47) }, Enum.EasingStyle.Sine) -- the serpent swallows the moon
			end
		end)
	elseif entry.kind == "kitsune" then
		-- the white fox on a vermilion disc in a gold ring, nine blue fox fires round it
		ringImg = image(crest, SecretFx.TEX.sunburst, UDim2.fromScale(1.9, 1.9), UDim2.fromScale(0.5, 0.5), GOLD, 0.15, 4)
		local disc = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.74, 0.74), BackgroundColor3 = Color3.fromRGB(216, 64, 42), BorderSizePixel = 0, ZIndex = 5 }, crest)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, disc)
		make("UIStroke", { Color = GOLD, Thickness = 4 }, disc)
		make("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.8, 0.8), BackgroundTransparency = 1, Text = "🦊", TextScaled = true, ZIndex = 6 }, disc)
		for i = 0, 8 do
			local a = i * math.pi * 2 / 9
			image(crest, SecretFx.TEX.ember, UDim2.fromScale(0.13, 0.2), UDim2.fromScale(0.5 + math.cos(a) * 0.56, 0.5 + math.sin(a) * 0.56), pal.main:Lerp(GOLD, (i % 3) / 2), 0.1, 5)
		end
	else
		ringImg = image(crest, SecretFx.TEX.glint, UDim2.fromScale(2.0, 2.0), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(230, 252, 255), 0.1, 4)
		local pearl = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62), BackgroundColor3 = Color3.fromRGB(252, 248, 250), BorderSizePixel = 0, ZIndex = 5 }, crest)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, pearl)
		make("UIGradient", { Rotation = 135, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)), ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 220, 236)), ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 220, 232)) }) }, pearl)
		make("UIStroke", { Color = Color3.fromRGB(214, 140, 104), Thickness = 3 }, pearl)
		for i = 0, 11 do
			local a = i * math.pi / 6
			image(crest, SecretFx.TEX.bubble, UDim2.fromScale(0.16, 0.16), UDim2.fromScale(0.5 + math.cos(a) * 0.52, 0.5 + math.sin(a) * 0.52), Color3.fromRGB(230, 250, 255), 0.15, 5)
		end
	end
	task.delay(0.35, function()
		if alive then
			tween(crestScale, 0.55, { Scale = 1 }, Enum.EasingStyle.Back)
			sound("unboxShimmer")
		end
	end)

	-- 4. S E C R E T, letter by letter, then the gold sweep
	local letters = "SECRET"
	local titleRow = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(1.15, 0.2), BackgroundTransparency = 1, ZIndex = 6 }, stage)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0.012, 0), SortOrder = Enum.SortOrder.LayoutOrder }, titleRow)
	local sweeps = {}
	for i = 1, #letters do
		local cell = make("Frame", { Size = UDim2.fromScale(0.13, 1), BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 6 }, titleRow)
		local l = make("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0, -0.6), Text = letters:sub(i, i), FontFace = TITLE_FONT,
			TextScaled = true, TextColor3 = Color3.new(1, 1, 1), TextTransparency = 1, TextStrokeColor3 = GOLD_DEEP, TextStrokeTransparency = 1, ZIndex = 7,
		}, cell)
		local g = make("UIGradient", {
			Rotation = 20, Offset = Vector2.new(-1.2, 0),
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, GOLD), ColorSequenceKeypoint.new(0.45, GOLD), ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.55, GOLD), ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 160, 60)),
			}),
		}, l)
		table.insert(sweeps, g)
		task.delay(0.85 + i * 0.09, function()
			if alive then
				tween(l, 0.35, { Position = UDim2.fromScale(0, 0), TextTransparency = 0, TextStrokeTransparency = 0.2 }, Enum.EasingStyle.Back)
			end
		end)
	end
	task.delay(1.5, function()
		if not alive then
			return
		end
		sound(if bought then "unboxLand" else "unboxReveal")
		for _, g in sweeps do
			g.Offset = Vector2.new(-1.2, 0)
			tween(g, 1.1, { Offset = Vector2.new(1.2, 0) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		end
		-- a heavier hit when it was bought: a short screen shake
		if bought and not still then
			local cam = workspace.CurrentCamera
			local t0 = os.clock()
			local conn
			conn = RunService.RenderStepped:Connect(function()
				local k = 1 - (os.clock() - t0) / 0.45
				if k <= 0 or not cam then
					conn:Disconnect()
					return
				end
				cam.CFrame *= CFrame.new((math.random() - 0.5) * 0.3 * k, (math.random() - 0.5) * 0.3 * k, 0)
			end)
		end
	end)

	-- 5. the divider, the skin's name and who claimed it
	local line = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.67), Size = UDim2.new(0, 0, 0, 2), BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 6 }, stage)
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, line)
	local diamond = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.67), Size = UDim2.fromOffset(0, 0), Rotation = 45, BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 7 }, stage)
	local nameLabel = make("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.75), Size = UDim2.fromScale(1.1, 0.09),
		Text = entry.skinName, FontFace = NAME_FONT, TextScaled = true, TextColor3 = pal.soft, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 6,
	}, stage)
	local subText = if bought then `C L A I M E D   B Y   {string.upper(entry.who or "?")}` else "H A S   A P P E A R E D   A T   T H E   S K I N S   S T A L L"
	local sub = make("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.83), Size = UDim2.fromScale(1.2, 0.045),
		Text = subText, FontFace = SMALL_FONT, TextScaled = true, TextColor3 = Color3.fromRGB(236, 226, 206), TextTransparency = 1, ZIndex = 6,
	}, stage)
	task.delay(1.9, function()
		if alive then
			tween(line, 0.6, { Size = UDim2.new(0.8, 0, 0, 2) })
			tween(diamond, 0.4, { Size = UDim2.fromOffset(12, 12) }, Enum.EasingStyle.Back)
			tween(nameLabel, 0.6, { TextTransparency = 0, TextStrokeTransparency = 0.5 })
		end
	end)
	task.delay(2.3, function()
		if alive then
			tween(sub, 0.6, { TextTransparency = 0 })
		end
	end)

	-- 6. rising embers / bubbles and glints popping round the crest
	local particles = still and {} or nil
	if not still then
		task.spawn(function()
			local rng = Random.new()
			local t0 = os.clock()
			while alive and os.clock() - t0 < 5.2 do
				local x = rng:NextNumber(0.05, 0.95)
				local s = rng:NextNumber(0.012, 0.03)
				local p = image(gui, SecretFx.TEX[pal.particle], UDim2.fromScale(s, s * 1.6), UDim2.fromScale(x, 1.05),
					if entry.kind ~= "perlas" then pal.main:Lerp(GOLD, rng:NextNumber()) else Color3.fromRGB(240, 252, 255), 0.1, 3)
				make("UIAspectRatioConstraint", { AspectRatio = if entry.kind ~= "perlas" then 0.6 else 1 }, p)
				local life = rng:NextNumber(2.2, 3.6)
				tween(p, life, { Position = UDim2.fromScale(x + rng:NextNumber(-0.05, 0.05), rng:NextNumber(0.1, 0.5)), ImageTransparency = 1 }, Enum.EasingStyle.Linear)
				task.delay(life, function()
					p:Destroy()
				end)
				if rng:NextNumber() < 0.35 then
					local gx, gy = rng:NextNumber(0.25, 0.75), rng:NextNumber(0.15, 0.6)
					local g = image(gui, SecretFx.TEX.glint, UDim2.fromScale(0, 0), UDim2.fromScale(gx, gy), Color3.new(1, 1, 1), 0, 8)
					make("UIAspectRatioConstraint", { AspectRatio = 1 }, g)
					tween(g, 0.25, { Size = UDim2.fromScale(0.06, 0.06) }, Enum.EasingStyle.Back)
					task.delay(0.3, function()
						tween(g, 0.4, { Size = UDim2.fromScale(0, 0), ImageTransparency = 1 })
						task.delay(0.45, function()
							g:Destroy()
						end)
					end)
				end
				task.wait(0.06)
			end
		end)
	end
	_ = particles

	-- turning bursts / crest
	local spin = RunService.RenderStepped:Connect(function(dt)
		burst.Rotation += dt * 8
		burst2.Rotation -= dt * 5
		if ringImg then
			ringImg.Rotation += dt * (if entry.kind == "bakunawa" then 14 elseif entry.kind == "kitsune" then 10 else 22)
		end
	end)

	task.wait(5.6)
	for _, d in gui:GetDescendants() do
		if d:IsA("TextLabel") then
			tween(d, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
		elseif d:IsA("ImageLabel") then
			tween(d, 0.6, { ImageTransparency = 1 })
		elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
			tween(d, 0.6, { BackgroundTransparency = 1 })
		elseif d:IsA("UIStroke") then
			tween(d, 0.6, { Transparency = 1 })
		end
	end
	task.wait(0.7)
	alive = false
	spin:Disconnect()
	gui:Destroy()
end

local function pump()
	if playing then
		return
	end
	playing = true
	task.spawn(function()
		while #queue > 0 do
			local entry = table.remove(queue, 1)
			local ok, err = pcall(show, entry)
			if not ok then
				warn("[SecretRevealController] reveal failed:", err)
			end
		end
		playing = false
	end)
end

local function onAnnouncement(_text: any, rarity: any, info: any)
	if rarity ~= "Secret" or type(info) ~= "table" then
		return
	end
	if ClientState.Get("settings.announcements") == false then
		return
	end
	local skin = if type(info.skinId) == "string" then Skins.BY_ID[info.skinId] else nil
	if not (skin and skin.look and skin.look.secret) then
		return
	end
	local mode = if info.secret == "bought" then "bought" else "stock"
	local who = if type(info.name) == "string" then string.sub(info.name, 1, 30) else nil
	if #queue < 3 then
		table.insert(queue, { kind = skin.look.secret, mode = mode, skinName = skin.name, who = who })
	end
	log("reveal", skin.id, mode)
	pump()
end

-- Test hook: SecretRevealController.Preview("ShelfBakunawa", "bought")
function SecretRevealController.Preview(skinId: string?, mode: string?)
	local skin = Skins.BY_ID[skinId or "ShelfBakunawa"]
	if skin and skin.look.secret then
		table.insert(queue, { kind = skin.look.secret, mode = mode or "bought", skinName = skin.name, who = player.DisplayName })
		pump()
	end
end

function SecretRevealController.Init(controllers)
	others = controllers
end

function SecretRevealController.Start()
	Remotes.Announcement.OnClientEvent:Connect(onAnnouncement)
end

return SecretRevealController
