-- CriticController.luau (StarterPlayerScripts.Client.Controllers.CriticController)
-- Purpose: what players see of Don Kritiko's visit (Sean, 2026-11-29; the server runs it: CriticService + EventService).
--   1. The VERDICT card when he judged MY shop (CriticVerdict): his stars filling in one by one, his review, the score
--      and what it was made of, and the mutations my pedestal items got. Close button; closes itself after a while.
--   2. MUTATION effects on every shop's slots (slot attribute Mutation, DisplayService): a glint, a warm glow, sparkles or a gold
--      aura on the item (Config/Mutations effect), seen by everyone. Reduce effects keeps only a soft light.
-- Owner: Dev 3 (Sean). Depends on: Shared.Remotes (CriticVerdict), Shared.Config (Critic, Mutations), ClientState (settings),
-- SoundController (Play), Workspace.Plots (DisplaySlots / ExhibitSlots).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Critic = require(Shared:WaitForChild("Config"):WaitForChild("Critic"))
local Mutations = require(Shared:WaitForChild("Config"):WaitForChild("Mutations"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))

local CriticController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local LOCAL_PLAYER = Players.LocalPlayer
local CARD_SECONDS = 14
local WALNUT = Color3.fromRGB(46, 30, 18)
local CREAM = Color3.fromRGB(255, 244, 222)
local GOLD = Color3.fromRGB(255, 205, 90)
local DISCO_BLUE = Color3.fromRGB(90, 150, 255) -- Disco mutation (docs/39)
local DIM = Color3.fromRGB(120, 96, 70)
local PART_NAMES = {
	{ "exhibit", "Pedestal items" }, { "full", "Shelves filled" }, { "tidy", "Tidy (no boxes waiting)" },
	{ "style", "Paint & skins" }, { "present", "You were there" }, { "greet", "You greeted him" },
}

local others: { [string]: any } = {}
local card: ScreenGui? = nil

local function log(...)
	if DEBUG then
		print("[CriticController]", ...)
	end
end

local function calm(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextColor3 = CREAM
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

-- ===== 1. The verdict card =====

local function closeCard()
	if card then
		card:Destroy()
		card = nil
	end
end

local function showVerdict(v: any)
	if type(v) ~= "table" or type(v.stars) ~= "number" then
		return
	end
	closeCard()
	local stars = math.clamp(math.floor(v.stars), 1, 5)
	local screen = Instance.new("ScreenGui")
	screen.Name = "CriticVerdict"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 40
	screen.Parent = LOCAL_PLAYER:WaitForChild("PlayerGui")
	card = screen

	local mutations = if type(v.mutations) == "table" then v.mutations else {}
	local height = 372 + #mutations * 26
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromOffset(420, height)
	box.BackgroundColor3 = WALNUT
	box.Parent = screen
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = box
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 3
	stroke.Parent = box
	local scale = Instance.new("UIScale")
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local fit = math.clamp(math.min(view.X / 520, (view.Y - 40) / (height + 40)), 0.55, 1.1)
	scale.Scale = fit * 0.7
	scale.Parent = box
	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = fit }):Play()

	text(box, { Text = `🎩 {Critic.Name}'s Verdict`, TextColor3 = GOLD, Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -70, 0, 30), TextXAlignment = Enum.TextXAlignment.Left })
	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -12, 0, 12)
	close.Size = UDim2.fromOffset(32, 32)
	close.BackgroundColor3 = Color3.fromRGB(200, 80, 70)
	close.Text = "X" -- (the ✕ glyph is missing from this font)
	close.TextColor3 = Color3.new(1, 1, 1)
	close.Font = Enum.Font.GothamBold
	close.TextScaled = true
	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 8)
	closeCorner.Parent = close
	close.Parent = box
	close.Activated:Connect(closeCard)

	-- the stars, filling in one by one
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(0, 50)
	row.Size = UDim2.new(1, 0, 0, 54)
	row.Parent = box
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = row
	local starLabels = {}
	for i = 1, 5 do
		starLabels[i] = text(row, { Text = "★", TextColor3 = DIM, Size = UDim2.fromOffset(50, 50), LayoutOrder = i })
	end
	task.spawn(function()
		for i = 1, stars do
			task.wait(0.35)
			if not starLabels[i].Parent then
				return
			end
			starLabels[i].TextColor3 = GOLD
			local s = Instance.new("UIScale")
			s.Scale = 1.6
			s.Parent = starLabels[i]
			TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			local sounds = others.SoundController
			if sounds and sounds.Play then
				pcall(sounds.Play, "stepDone")
			end
		end
	end)

	text(box, {
		Text = `"{tostring(v.review or "")}"`, Font = Enum.Font.GothamMedium, TextWrapped = true,
		Position = UDim2.fromOffset(24, 110), Size = UDim2.new(1, -48, 0, 44),
	})
	text(box, { Text = `Score: {tonumber(v.score) or 0} / 100`, TextColor3 = GOLD, Position = UDim2.fromOffset(24, 160), Size = UDim2.new(1, -48, 0, 22) })
	-- what the score was made of: one thin bar per part
	local y = 190
	local parts = if type(v.parts) == "table" then v.parts else {}
	for _, entry in PART_NAMES do
		local key, label = entry[1], entry[2]
		local value = math.clamp(tonumber(parts[key]) or 0, 0, 1)
		text(box, { Text = `{label} ({Critic.Weights[key]})`, Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(220, 205, 180), Position = UDim2.fromOffset(24, y), Size = UDim2.fromOffset(200, 14), TextXAlignment = Enum.TextXAlignment.Left })
		local track = Instance.new("Frame")
		track.Position = UDim2.fromOffset(232, y + 3)
		track.Size = UDim2.fromOffset(160, 8)
		track.BackgroundColor3 = Color3.fromRGB(80, 60, 40)
		track.BorderSizePixel = 0
		track.Parent = box
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(value, 1)
		fill.BackgroundColor3 = GOLD
		fill.BorderSizePixel = 0
		fill.Parent = track
		for _, f in { track, fill } do
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = f
		end
		y += 20
	end
	y += 8
	if #mutations > 0 then
		text(box, { Text = "✨ Mutations on your pedestals:", TextColor3 = GOLD, Position = UDim2.fromOffset(24, y), Size = UDim2.new(1, -48, 0, 20), TextXAlignment = Enum.TextXAlignment.Left })
		y += 24
		for _, m in mutations do
			local def = Mutations.BY_ID[m.mutation]
			if def then
				text(box, {
					Text = `{def.icon} {m.name} · sells x{def.mult}`, TextColor3 = def.color, Font = Enum.Font.GothamBold,
					Position = UDim2.fromOffset(36, y), Size = UDim2.new(1, -60, 0, 20), TextXAlignment = Enum.TextXAlignment.Left,
				})
				y += 26
			end
		end
	else
		text(box, { Text = "No mutations this time. More stars = more chances!", Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(220, 205, 180), Position = UDim2.fromOffset(24, y), Size = UDim2.new(1, -48, 0, 18) })
	end
	task.delay(CARD_SECONDS, function()
		if card == screen then
			closeCard()
		end
	end)
	log("verdict", stars, "stars,", #mutations, "mutation(s)")
end

-- ===== 2. Mutation effects on the slots =====

local function clearEffect(slot: BasePart)
	local old = slot:FindFirstChild("MutationEffect")
	if old then
		old:Destroy()
	end
end

local function applyEffect(slot: BasePart)
	clearEffect(slot)
	local def = Mutations.BY_ID[slot:GetAttribute("Mutation") or ""]
	if def == nil or slot:GetAttribute("ItemId") == nil then
		return
	end
	local holder = Instance.new("Attachment") -- just above the pad, where the item stands
	holder.Name = "MutationEffect"
	holder.Position = Vector3.new(0, slot.Size.Y / 2 + 1, 0)
	holder.Parent = slot
	local light = Instance.new("PointLight")
	light.Color = def.color
	light.Brightness = if def.effect == "aura" then 2.2 else 1.2
	light.Range = if def.effect == "aura" then 9 else 6
	light.Parent = holder
	if def.effect == "disco" and not calm() then -- pink and blue, fading slowly into each other
		light.Brightness = 1.8
		local fade = TweenService:Create(light, TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Color = DISCO_BLUE })
		holder.Destroying:Once(function()
			fade:Cancel()
		end)
		fade:Play()
	end
	if calm() then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.new(1, 1, 1), def.color)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, 1, 0)
	if def.effect == "shine" then
		emitter.Rate, emitter.Lifetime, emitter.Speed = 1.5, NumberRange.new(0.6, 1), NumberRange.new(0.2, 0.5)
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
	elseif def.effect == "tint" then
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Rate, emitter.Lifetime, emitter.Speed = 2, NumberRange.new(1.5, 2.2), NumberRange.new(0.2, 0.4)
		emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(1, 1) })
		emitter.Size = NumberSequence.new(1.2, 2)
	elseif def.effect == "sparkle" then
		emitter.Rate, emitter.Lifetime, emitter.Speed = 6, NumberRange.new(0.8, 1.4), NumberRange.new(0.5, 1.2)
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.3), NumberSequenceKeypoint.new(1, 0) })
	elseif def.effect == "disco" then
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, def.color), ColorSequenceKeypoint.new(0.5, DISCO_BLUE), ColorSequenceKeypoint.new(1, GOLD),
		})
		emitter.Rate, emitter.Lifetime, emitter.Speed = 7, NumberRange.new(0.9, 1.5), NumberRange.new(0.6, 1.4)
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.38), NumberSequenceKeypoint.new(1, 0) })
	else -- "aura": a rising gold glow
		emitter.Rate, emitter.Lifetime, emitter.Speed = 10, NumberRange.new(1.2, 1.8), NumberRange.new(0.8, 1.6)
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.4, 0.45), NumberSequenceKeypoint.new(1, 0) })
	end
	emitter.Parent = holder
end

local function hookSlot(slot: Instance)
	if not slot:IsA("BasePart") then
		return
	end
	applyEffect(slot)
	slot:GetAttributeChangedSignal("Mutation"):Connect(function()
		applyEffect(slot)
	end)
	slot:GetAttributeChangedSignal("ItemId"):Connect(function()
		applyEffect(slot)
	end)
end

function CriticController.Init(controllers)
	others = controllers
end

function CriticController.Start()
	Remotes.CriticVerdict.OnClientEvent:Connect(showVerdict)
	task.spawn(function()
		-- Streaming-safe (Phase 2.1): Plots only exists on the client once a plot streams in; keep retrying.
		local plots = workspace:WaitForChild("Plots", 30)
		while not plots do
			task.wait(5)
			plots = workspace:WaitForChild("Plots", 30)
		end
		for _, plot in plots:GetChildren() do
			for _, folderName in { "DisplaySlots", "ExhibitSlots" } do
				local folder = plot:WaitForChild(folderName, 10)
				if folder then
					for _, slot in folder:GetChildren() do
						hookSlot(slot)
					end
					folder.ChildAdded:Connect(hookSlot)
				end
			end
		end
	end)
	ClientState.OnChanged("settings.reduceEffects", function()
		local plots = workspace:FindFirstChild("Plots")
		for _, d in (if plots then plots:GetDescendants() else {}) do
			if d:IsA("BasePart") and d:GetAttribute("Mutation") then
				applyEffect(d)
			end
		end
	end)
	log("ready")
end

return CriticController
