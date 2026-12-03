-- FlairController.luau (StarterPlayerScripts.Client.Controllers.FlairController)
-- Purpose: the VIP / pass cosmetics everybody can see (docs/12 Stage 5), all drawn on the client from Player attributes the server
-- sets (MonetizationService.PublishCosmetics): the COMPANION PET that follows a player (DF_Pet, DF_PetColor), the VIP TITLE above
-- the head (DF_Title, with a star for VIP), and the GLOW PACK sparkle / confetti bursts when YOU finish restoring or open a box
-- (ClientState entitlements.GlowPack). Looks only; nothing is sent to the server.
-- Owner: Dev 1 (Ace). Depends on: Shared.Config.Monetization (pet looks), Shared.Config.Collector (draw distance), Shared.Remotes
-- (ItemRestored, BoxOpened events), ClientState.
-- Performance: pets and titles only for players within AuraDrawDistance; pets are 6 plain anchored parts each.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Monetization = require(Shared:WaitForChild("Config"):WaitForChild("Monetization"))
local Collector = require(Shared:WaitForChild("Config"):WaitForChild("Collector"))
local GroupReward = require(Shared:WaitForChild("Config"):WaitForChild("GroupReward"))
local Titles = require(Shared:WaitForChild("Titles")) -- Style(id): how a worn title looks
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))

local FlairController = {}

-- Monochrome "Ink Sovereign" (Ace, 2026-12-03): white lettering, silver sheen, a near-black underline and stroke. The only
-- black-and-white thing in a colourful game is what makes people look; no colour accent on purpose.
local ONE_OF_ONE = {
	ink = Color3.fromRGB(250, 250, 252), -- white; the Sheen gradient dims it to silver and sweeps a bright band across
	light = Color3.fromRGB(206, 206, 212), -- silver (the ◆ on top)
	deep = Color3.fromRGB(12, 12, 14), -- ink black (text stroke)
	plaque = Color3.fromRGB(16, 16, 18),
	line = Color3.fromRGB(18, 18, 20), -- the thin ink underline
}
local ONE_OF_ONE_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium)
-- Fonts by name, with a fallback, so a missing font never breaks the title (Enum.Font:FromName gives nil for an unknown name).
local function pickFont(name: string, fallback: Font): Font
	local item = Enum.Font:FromName(name)
	return if item then Font.fromEnum(item) else fallback
end
local TITLE_FONT = pickFont("Michroma", ONE_OF_ONE_FONT) -- wide, geometric, futuristic: reads as a rare title next to the dark-flame aura
local TITLE_SUB_FONT = pickFont("Fondamento", ONE_OF_ONE_FONT) -- calligraphic, for the small "The" above it (contrast with the wide main line)

local localPlayer = Players.LocalPlayer
local pets: { [Player]: { model: Model, kind: string, color: string, body: BasePart, seed: number } } = {}
local folder: Folder? = nil

local function lookup(list: { any }, id: any): any
	for _, entry in list do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

local function root(player: Player): BasePart?
	local character = player.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

local function reduceEffects(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

-- ===== Pets =====

local function part(parent: Instance, name: string, shape: Enum.PartType, size: Vector3, color: Color3, offset: Vector3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p:SetAttribute("Offset", offset)
	p.Parent = parent
	return p
end

-- A small round friend: body, head, two ears, two eyes, a tail. `kind` changes the ears and tail a little.
local function buildPet(kind: string, color: Color3): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "Pet"
	local dark = Color3.fromRGB(40, 36, 36)
	local body = part(model, "Body", Enum.PartType.Ball, Vector3.new(1.5, 1.3, 1.7), color, Vector3.new(0, 0, 0))
	part(model, "Head", Enum.PartType.Ball, Vector3.new(1.1, 1.0, 1.1), color, Vector3.new(0, 0.85, -0.7))
	if kind == "Bunny" then
		part(model, "EarL", Enum.PartType.Block, Vector3.new(0.25, 0.9, 0.25), color, Vector3.new(-0.28, 1.75, -0.7))
		part(model, "EarR", Enum.PartType.Block, Vector3.new(0.25, 0.9, 0.25), color, Vector3.new(0.28, 1.75, -0.7))
		part(model, "Tail", Enum.PartType.Ball, Vector3.new(0.5, 0.5, 0.5), Color3.fromRGB(255, 255, 255), Vector3.new(0, 0.1, 0.95))
	elseif kind == "Pup" then
		part(model, "EarL", Enum.PartType.Block, Vector3.new(0.3, 0.6, 0.2), color:Lerp(dark, 0.35), Vector3.new(-0.5, 1.2, -0.7))
		part(model, "EarR", Enum.PartType.Block, Vector3.new(0.3, 0.6, 0.2), color:Lerp(dark, 0.35), Vector3.new(0.5, 1.2, -0.7))
		part(model, "Tail", Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.7), color, Vector3.new(0, 0.5, 1.0))
	else -- Cat
		part(model, "EarL", Enum.PartType.Wedge, Vector3.new(0.3, 0.4, 0.3), color, Vector3.new(-0.38, 1.5, -0.7))
		part(model, "EarR", Enum.PartType.Wedge, Vector3.new(0.3, 0.4, 0.3), color, Vector3.new(0.38, 1.5, -0.7))
		part(model, "Tail", Enum.PartType.Block, Vector3.new(0.2, 0.2, 1.0), color, Vector3.new(0, 0.55, 1.1))
	end
	part(model, "EyeL", Enum.PartType.Ball, Vector3.new(0.18, 0.18, 0.18), dark, Vector3.new(-0.25, 0.95, -1.2))
	part(model, "EyeR", Enum.PartType.Ball, Vector3.new(0.18, 0.18, 0.18), dark, Vector3.new(0.25, 0.95, -1.2))
	return model, body
end

local function removePet(player: Player)
	local entry = pets[player]
	if entry then
		entry.model:Destroy()
		pets[player] = nil
	end
end

local function petColor(kind: string, colorId: any): Color3
	local choice = lookup(Monetization.VIP.PetColors, colorId)
	if choice and choice.color then
		return choice.color
	end
	local pet = lookup(Monetization.VIP.Pets, kind)
	return if pet then pet.color else Color3.fromRGB(240, 170, 90)
end

-- Make sure a player's pet matches their attributes (create, rebuild or remove).
local function syncPet(player: Player)
	local kind = player:GetAttribute("DF_Pet")
	if type(kind) ~= "string" or lookup(Monetization.VIP.Pets, kind) == nil then
		removePet(player)
		return
	end
	local colorId = player:GetAttribute("DF_PetColor")
	local colorKey = tostring(colorId)
	local entry = pets[player]
	if entry and entry.kind == kind and entry.color == colorKey then
		return
	end
	removePet(player)
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "FlairPets"
		folder.Parent = workspace
	end
	local model, body = buildPet(kind, petColor(kind, colorId))
	model.Parent = folder
	pets[player] = { model = model, kind = kind, color = colorKey, body = body, seed = math.random() * 6 }
end

local function placePet(player: Player, entry: any, dt: number, now: number)
	local hrp = root(player)
	if hrp == nil then
		entry.model.Parent = nil
		return
	end
	local mine = root(localPlayer)
	if mine and hrp.Position:Distance(mine.Position) > Collector.AuraDrawDistance then
		entry.model.Parent = nil -- too far to matter (saves work on phones)
		return
	end
	if entry.model.Parent == nil then
		entry.model.Parent = folder
	end
	-- follow behind and to the right of the player, bobbing a little
	local bob = math.sin(now * 3 + entry.seed) * 0.15
	local target = hrp.CFrame * CFrame.new(2.6, -1.6 + 0.9 + bob, 3.2)
	local body: BasePart = entry.body
	local current: CFrame = body:GetAttribute("Pose") or target
	local alpha = math.clamp(dt * 5, 0, 1)
	local pos = current.Position:Lerp(target.Position, alpha)
	local look = Vector3.new(hrp.Position.X - pos.X, 0, hrp.Position.Z - pos.Z)
	local pose = if look.Magnitude > 0.2 then CFrame.lookAt(pos, pos + look) else CFrame.new(pos) * (current - current.Position)
	body:SetAttribute("Pose", pose)
	for _, p in entry.model:GetChildren() do
		if p:IsA("BasePart") then
			p.CFrame = pose * CFrame.new(p:GetAttribute("Offset") :: Vector3)
		end
	end
end

-- ===== Title above the head =====
-- One title at a time (Sean, 2026-11-29): only the title the player WEARS shows (ProgressionService: DF_LevelTitle text +
-- DF_LevelTitleId), whatever else they own. Its look comes from the title's style (Shared.Titles.Style):
--   OneOfOne = the stacked platinum plaque, Founder = a gold plaque with a sweeping shine (+ sparkles, see the Founder aura),
--   VIP = gold text, Insider = the group pink, Level = cream.
local PLAQUES = {
	OneOfOne = {
		ink = ONE_OF_ONE.ink, light = ONE_OF_ONE.light, deep = ONE_OF_ONE.deep, plaque = ONE_OF_ONE.plaque, line = ONE_OF_ONE.line,
		shade = Color3.fromRGB(214, 214, 218), rimMid = Color3.fromRGB(244, 244, 246),
		sheenEdge = Color3.fromRGB(168, 168, 174), sheenNear = Color3.fromRGB(212, 212, 218),
		sub = "", size = Vector2.new(220, 58), clean = true, crown = "◆", -- the Founder layout in monochrome (2026-12-03), devs only
	},
	Founder = {
		ink = Color3.fromRGB(255, 236, 170), light = Color3.fromRGB(242, 193, 78), deep = Color3.fromRGB(92, 58, 12),
		plaque = Color3.fromRGB(32, 22, 12), shade = Color3.fromRGB(214, 196, 168), rimMid = Color3.fromRGB(255, 246, 214),
		sheenEdge = Color3.fromRGB(214, 160, 52), sheenNear = Color3.fromRGB(240, 196, 92),
		sub = "", size = Vector2.new(220, 58), clean = true, -- Sean 2026-11-29: "make it look clean": no box, crown + FOUNDER + gold line
	},
}
-- The One of One title (2026-12-02): "THE" small and calligraphic on top, "ONE of ONE" as the big line (the little "of" in italic
-- purple between two wide Michroma words), and a spaced tagline under it, with HUD-style corner brackets and two turning gems that
-- twinkle (animateOneOfOne). Rich text keeps it one label, so the sheen that sweeps the lettering still works.
local ONE_OF_ONE_RICH = 'ONE <font size="22" color="#B79BDD" face="GothamMedium">of</font> ONE'

local SIMPLE_COLORS = {
	VIP = Color3.fromRGB(255, 214, 120),
	Level = Color3.fromRGB(255, 241, 214),
}

local function buildPlaque(board: BillboardGui, label: TextLabel, look)
	local plaque = Instance.new("Frame")
	plaque.Name = "Plaque"
	plaque.Size = UDim2.fromScale(1, 1)
	plaque.BackgroundColor3 = look.plaque
	plaque.BackgroundTransparency = 0.08
	plaque.BorderSizePixel = 0
	plaque.ZIndex = 0
	plaque.Parent = board
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 9)
	corner.Parent = plaque
	local shade = Instance.new("UIGradient")
	shade.Name = "Shade"
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), look.shade)
	shade.Parent = plaque
	local rim = Instance.new("UIStroke")
	rim.Color = look.light
	rim.Thickness = 1.5
	rim.Transparency = 0.08
	rim.Parent = plaque
	local rimSheen = Instance.new("UIGradient") -- the rim slowly turns (animated in animateTitles)
	rimSheen.Name = "RimSheen"
	rimSheen.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, look.light),
		ColorSequenceKeypoint.new(0.5, look.rimMid),
		ColorSequenceKeypoint.new(1, look.light),
	})
	rimSheen.Parent = rim
	local accent = Instance.new("Frame")
	accent.Name = "Accent"
	accent.AnchorPoint = Vector2.new(0.5, 1)
	accent.Position = UDim2.new(0.5, 0, 1, -2)
	accent.Size = UDim2.new(0.32, 0, 0, 1)
	accent.BackgroundColor3 = look.light
	accent.BorderSizePixel = 0
	accent.ZIndex = 1
	accent.Parent = plaque
	local fade = Instance.new("UIGradient")
	fade.Name = "Fade"
	fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.45) })
	fade.Parent = accent
	local inset = Instance.new("UIPadding")
	inset.Name = "Inset"
	inset.PaddingLeft = UDim.new(0, 10)
	inset.PaddingRight = UDim.new(0, 10)
	inset.PaddingTop = UDim.new(0, 1)
	inset.PaddingBottom = UDim.new(0, 1)
	inset.Parent = label
	local sheen = Instance.new("UIGradient") -- a bright band sweeps across the lettering every few seconds (animated in animateTitles)
	sheen.Name = "Sheen"
	sheen.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, look.sheenEdge),
		ColorSequenceKeypoint.new(0.42, look.sheenNear),
		ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.58, look.sheenNear),
		ColorSequenceKeypoint.new(1, look.sheenEdge),
	})
	sheen.Parent = label
	label.ZIndex = 1
	-- a stacked title: a small calligraphic line above, the wide title below
	label.Size = UDim2.fromScale(1, 0.62)
	label.Position = UDim2.fromScale(0, 0.34)
	local sub = Instance.new("TextLabel")
	sub.Name = "The"
	sub.BackgroundTransparency = 1
	sub.AnchorPoint = Vector2.new(0.5, 0)
	sub.Position = UDim2.new(0.5, 0, 0, 3)
	sub.Size = UDim2.new(0.5, 0, 0.3, 0)
	sub.TextScaled = true
	sub.FontFace = TITLE_SUB_FONT
	sub.Text = look.sub
	sub.TextColor3 = look.light
	sub.TextTransparency = 0.05
	sub.ZIndex = 2
	sub.Parent = board
end

local function decorateOneOfOne(board: BillboardGui, label: TextLabel, look)
	label.RichText = true
	label.TextScaled = false
	label.TextSize = 40
	label.Text = ONE_OF_ONE_RICH
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.86, 0.46)
	local sub = board:FindFirstChild("The")
	if sub and sub:IsA("TextLabel") then
		sub.Position = UDim2.new(0.5, 0, 0, 6)
		sub.Size = UDim2.new(0.34, 0, 0.2, 0)
	end
	local tag = Instance.new("TextLabel")
	tag.Name = "Tagline"
	tag.BackgroundTransparency = 1
	tag.AnchorPoint = Vector2.new(0.5, 1)
	tag.Position = UDim2.new(0.5, 0, 1, -8)
	tag.Size = UDim2.new(0.8, 0, 0, 12)
	tag.FontFace = TITLE_FONT
	tag.TextSize = 9
	tag.Text = "O N L Y   O N E   E X I S T S"
	tag.TextColor3 = look.light
	tag.TextTransparency = 0.15
	tag.ZIndex = 2
	tag.Parent = board
	-- HUD corner brackets (two thin bars per corner)
	for _, c in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		for _, vertical in { false, true } do
			local bar = Instance.new("Frame")
			bar.Name = "Bracket"
			bar.AnchorPoint = Vector2.new(c[1], c[2])
			bar.Position = UDim2.new(c[1], if c[1] == 0 then 5 else -5, c[2], if c[2] == 0 then 5 else -5)
			bar.Size = if vertical then UDim2.fromOffset(1, 12) else UDim2.fromOffset(12, 1)
			bar.BackgroundColor3 = look.light
			bar.BorderSizePixel = 0
			bar.ZIndex = 2
			bar.Parent = board
		end
	end
	-- two turning gems beside the big line
	for _, side in { 0.035, 0.965 } do
		local gem = Instance.new("Frame")
		gem.Name = "Gem"
		gem.AnchorPoint = Vector2.new(0.5, 0.5)
		gem.Position = UDim2.fromScale(side, 0.5)
		gem.Size = UDim2.fromOffset(12, 12)
		gem.Rotation = 45
		gem.BackgroundColor3 = look.light
		gem.BorderSizePixel = 0
		gem.ZIndex = 2
		gem.Parent = board
		local ring = Instance.new("UIStroke")
		ring.Color = look.rimMid
		ring.Thickness = 1
		ring.Parent = gem
	end
end

-- The clean premium look (Founder, Sean 2026-11-29): no box. A small crown on top, the wide gold title with a sweeping shine (the
-- same "Sheen" gradient animateOneOfOne moves) and a thin gold line under it that fades out at both ends. Reads well on any background
-- thanks to a soft dark stroke.
local function buildClean(board: BillboardGui, label: TextLabel, look)
	local crown = Instance.new("TextLabel")
	crown.Name = "Crown"
	crown.BackgroundTransparency = 1
	crown.AnchorPoint = Vector2.new(0.5, 0)
	crown.Position = UDim2.fromScale(0.5, 0)
	crown.Size = UDim2.fromScale(1, 0.3)
	crown.TextScaled = true
	crown.Text = look.crown or "👑"
	if look.crown then crown.TextColor3 = look.light end
	crown.Parent = board
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.3)
	label.Size = UDim2.fromScale(1, 0.52)
	label.TextStrokeTransparency = 0.55
	local sheen = Instance.new("UIGradient")
	sheen.Name = "Sheen"
	sheen.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, look.sheenEdge),
		ColorSequenceKeypoint.new(0.42, look.sheenNear),
		ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.58, look.sheenNear),
		ColorSequenceKeypoint.new(1, look.sheenEdge),
	})
	sheen.Parent = label
	local line = Instance.new("Frame")
	line.Name = "Line"
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.fromScale(0.5, 0.86)
	line.Size = UDim2.new(0.78, 0, 0, 2)
	line.BackgroundColor3 = look.line or look.light
	line.BorderSizePixel = 0
	line.Parent = board
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = line
end

local function syncTitle(player: Player)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	local text = player:GetAttribute("DF_LevelTitle")
	local style = Titles.Style(player:GetAttribute("DF_LevelTitleId"))
	local existing = head:FindFirstChild("FlairTitle")
	if type(text) ~= "string" or text == "" then
		if existing then
			existing:Destroy()
		end
		return
	end
	local look = PLAQUES[style]
	local shown = if style == "OneOfOne" then "ONE OF ONE" elseif style == "Founder" then string.upper(string.gsub(text, "^👑%s*", "")) else text
	if existing and existing:GetAttribute("Style") == style then
		local label = existing:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			label.Text = shown
		end
		return
	end
	if existing then
		existing:Destroy() -- another style: rebuild
	end
	local board = Instance.new("BillboardGui")
	board.Name = "FlairTitle"
	board:SetAttribute("Style", style)
	board.Adornee = head
	board.Size = if look then UDim2.fromOffset(look.size.X, look.size.Y) else UDim2.fromOffset(180, 24)
	board.StudsOffsetWorldSpace = Vector3.new(0, if look then 2.6 else 3.1, 0)
	board.MaxDistance = 60
	board.AlwaysOnTop = false
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.FontFace = if look then TITLE_FONT else Font.fromEnum(Enum.Font.GothamBold)
	label.TextColor3 = if look then look.ink
		elseif style == "Insider" then GroupReward.TitleColor
		else SIMPLE_COLORS[style] or SIMPLE_COLORS.Level
	label.TextStrokeColor3 = if look then look.deep else Color3.fromRGB(20, 17, 15)
	label.TextStrokeTransparency = if look then 0.45 else 0.4
	label.Text = shown
	label.Parent = board
	if look and look.clean then
		buildClean(board, label, look)
	elseif look then
		buildPlaque(board, label, look)
	end
	board.Parent = head
end

-- ===== The One of One aura: "Ink Sovereign" (Ace, 2026-12-03; replaces the dark-purple flame) =====
-- Quiet but unmistakable: the only black-and-white figure in a colourful game. Subtle moments instead of constant effects:
--   * a thin WHITE outline traces the avatar (Highlight, no fill, hidden behind walls) and slowly breathes
--   * soft smoke off the shoulders that REACTS: rises straight up when standing, trails behind like a cape of smoke when walking
--   * a few white embers rise through it now and then
--   * STOP: the moment they plant their feet after walking, one soft ink ripple spreads across the floor and fades
--   * STAND STILL: an ink ring (a brushed ensō, SurfaceGui strokes, no uploaded art) fades in under the feet; after a few more
--     seconds it CHARGES: the brush stroke sweeps closed, the smoke thickens, the outline brightens and a few white motes orbit once
-- Local only (each screen draws it; nothing is sent). Reduce effects removes it all; it hides beyond Collector.AuraDrawDistance.
-- Cost: 1 Highlight, 1 light, 5 emitters with a handful of particles, 2 flat parts + 6 tiny motes, 1 raycast per frame while shown.
type RingStroke = { stroke: UIStroke, base: number }
type DevAura = {
	highlight: Highlight, emitters: { ParticleEmitter }, light: PointLight, character: Model, seed: number,
	smoke: { { emitter: ParticleEmitter, rate: number } }, trail: ParticleEmitter?,
	ring: BasePart, ringStrokes: { RingStroke }, ringGradient: UIGradient, ringAlpha: number, stillFor: number,
	charge: number, gapShown: number, orbitT: number?, orbited: boolean, motes: { BasePart },
	ripple: BasePart, rippleStrokes: { RingStroke }, rippleT: number?, movedFor: number, wasMoving: boolean,
	lastNow: number?, groundY: number?,
}
local devAuraState: { [Player]: DevAura } = {}

local OUTLINE_WHITE = Color3.fromRGB(250, 250, 252)
local SMOKE_PALE = Color3.fromRGB(150, 150, 156) -- a pale start so the smoke still reads on dark floors
local SMOKE_GREY = Color3.fromRGB(78, 78, 84)
local SMOKE_BLACK = Color3.fromRGB(10, 10, 12)
local INK = Color3.fromRGB(14, 14, 16)
local RING_SIZE = 6.5 -- studs across
local RING_STILL_SECONDS = 1.2 -- stand still this long before the ring starts to show
local RING_FADE_IN = 2 -- seconds to fully appear
local RING_FADE_OUT = 0.35 -- seconds to vanish once walking
local CHARGE_SECONDS = 4 -- standing still this long charges the aura
local CHARGE_IN, CHARGE_OUT = 0.8, 0.3 -- seconds
local ORBIT_SECONDS = 2.6 -- one slow turn of the motes
local MOTES = 6
local RIPPLE_SECONDS, RIPPLE_SIZE = 0.55, 8.5
local MOVE_BEFORE_RIPPLE = 0.5 -- walk at least this long before a stop makes a ripple
-- body parts that shed smoke, how many per second, and how big (R15 names; parts a rig does not have are skipped)
local SMOKE_PARTS = {
	{ "UpperTorso", 2.4, 1.1 },
	{ "LeftUpperArm", 1, 0.7 },
	{ "RightUpperArm", 1, 0.7 },
}
-- the brush gradient across the ring: open (an ensō with its gap) and closed (charged)
local GAP_KEYS = { 0, 0.55, 0.8, 0.9, 1 }
local GAP_OPEN = { 0, 0.1, 0.55, 1, 1 }
local GAP_CLOSED = { 0, 0.04, 0.08, 0.1, 0.12 }

local function gapSequence(charge: number): NumberSequence
	local keys = table.create(#GAP_KEYS)
	for i, x in GAP_KEYS do
		keys[i] = NumberSequenceKeypoint.new(x, GAP_OPEN[i] + (GAP_CLOSED[i] - GAP_OPEN[i]) * charge)
	end
	return NumberSequence.new(keys)
end

local function smokeLook(e: ParticleEmitter, size: number)
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.LightEmission = 0 -- dark smoke must not glow
	e.LightInfluence = 0
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, SMOKE_PALE),
		ColorSequenceKeypoint.new(0.3, SMOKE_GREY),
		ColorSequenceKeypoint.new(1, SMOKE_BLACK),
	})
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.5),
		NumberSequenceKeypoint.new(1, size * 1.5),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.64),
		NumberSequenceKeypoint.new(0.6, 0.76),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.RotSpeed = NumberRange.new(-18, 18)
	e.Rotation = NumberRange.new(0, 360)
end

local function buildSmoke(part: BasePart, rate: number, size: number): ParticleEmitter
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "OneOfOneSmoke"
	smokeLook(smoke, size)
	smoke.Shape = Enum.ParticleEmitterShape.Box
	smoke.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	smoke.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Rate = rate
	smoke.Lifetime = NumberRange.new(2, 3.2)
	smoke.Speed = NumberRange.new(0.35, 0.8)
	smoke.SpreadAngle = Vector2.new(14, 14)
	smoke.Acceleration = Vector3.new(0, 0.9, 0)
	smoke.Drag = 1.2
	smoke.Parent = part
	return smoke
end

-- The cape of smoke: world-space particles with no speed, so they stay where they were born and trail behind while walking.
local function buildTrail(part: BasePart): ParticleEmitter
	local trail = Instance.new("ParticleEmitter")
	trail.Name = "OneOfOneTrail"
	smokeLook(trail, 1.5)
	trail.Shape = Enum.ParticleEmitterShape.Box
	trail.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	trail.Rate = 14
	trail.Lifetime = NumberRange.new(1.1, 1.7)
	trail.Speed = NumberRange.new(0, 0.2)
	trail.Acceleration = Vector3.new(0, 0.6, 0)
	trail.Drag = 2
	trail.LockedToPart = false
	trail.Enabled = false
	trail.Parent = part
	return trail
end

local function buildEmbers(part: BasePart): ParticleEmitter
	local embers = Instance.new("ParticleEmitter")
	embers.Name = "OneOfOneEmbers"
	embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	embers.Shape = Enum.ParticleEmitterShape.Box
	embers.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	embers.EmissionDirection = Enum.NormalId.Top
	embers.Rate = 1.4 -- now and then, not a shower
	embers.Lifetime = NumberRange.new(2.4, 3.6)
	embers.Speed = NumberRange.new(0.4, 1)
	embers.SpreadAngle = Vector2.new(35, 35)
	embers.Acceleration = Vector3.new(0, 0.5, 0)
	embers.Drag = 0.4
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Color = ColorSequence.new(OUTLINE_WHITE)
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.11),
		NumberSequenceKeypoint.new(1, 0.04),
	})
	embers.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.1),
		NumberSequenceKeypoint.new(0.75, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	embers.Parent = part
	return embers
end

-- A flat invisible part with a SurfaceGui on top holding circles drawn as strokes. Parented to the camera: local only.
local function flatDisc(name: string, size: number): (BasePart, SurfaceGui)
	local disc = Instance.new("Part")
	disc.Name = name
	disc.Anchored, disc.CanCollide, disc.CanQuery, disc.CanTouch, disc.CastShadow = true, false, false, false, false
	disc.Transparency = 1
	disc.Size = Vector3.new(size, 0.05, size)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Ink"
	gui.Face = Enum.NormalId.Top
	gui.CanvasSize = Vector2.new(512, 512)
	gui.LightInfluence = 0
	gui.Adornee = disc
	gui.Parent = disc
	return disc, gui
end

local function circle(gui: SurfaceGui, strokes: { RingStroke }, inset: number, thickness: number, color: Color3, base: number): UIStroke
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.new(1, -inset * 2, 1, -inset * 2)
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = thickness
	stroke.Color = color
	stroke.Transparency = 1
	stroke.Parent = frame
	table.insert(strokes, { stroke = stroke, base = base })
	return stroke
end

-- The ink ring: a thick black stroke whose gradient tapers and opens a gap reads as one brush stroke (an ensō); a faint pale
-- halo and a hairline white inner ring keep it visible on dark floors.
local function buildRing(): (BasePart, { RingStroke }, UIGradient)
	local ring, gui = flatDisc("OneOfOneInkRing", RING_SIZE)
	local strokes: { RingStroke } = {}
	circle(gui, strokes, 34, 40, OUTLINE_WHITE, 0.86)
	local brush = circle(gui, strokes, 40, 26, INK, 0.08)
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = gapSequence(0)
	gradient.Parent = brush
	circle(gui, strokes, 74, 2, OUTLINE_WHITE, 0.55)
	return ring, strokes, gradient
end

-- The stop ripple: one thin ink circle with a pale halo, grown and faded by animateOneOfOne.
local function buildRipple(): (BasePart, { RingStroke })
	local ripple, gui = flatDisc("OneOfOneRipple", 1)
	local strokes: { RingStroke } = {}
	circle(gui, strokes, 8, 22, OUTLINE_WHITE, 0.8)
	circle(gui, strokes, 12, 10, INK, 0.25)
	return ripple, strokes
end

local function buildMotes(): { BasePart }
	local motes = {}
	for i = 1, MOTES do
		local mote = Instance.new("Part")
		mote.Name = "OneOfOneMote" .. i
		mote.Shape = Enum.PartType.Ball
		mote.Material = Enum.Material.Neon
		mote.Color = OUTLINE_WHITE
		mote.Size = Vector3.new(0.14, 0.14, 0.14)
		mote.Anchored, mote.CanCollide, mote.CanQuery, mote.CanTouch, mote.CastShadow = true, false, false, false, false
		mote.Transparency = 1
		mote.Parent = workspace.CurrentCamera
		motes[i] = mote
	end
	return motes
end

local function removeDevAura(player: Player)
	local state = devAuraState[player]
	if state then
		state.highlight:Destroy()
		state.light:Destroy()
		state.ring:Destroy()
		state.ripple:Destroy()
		for _, mote in state.motes do
			mote:Destroy()
		end
		for _, e in state.emitters do
			e:Destroy()
		end
		devAuraState[player] = nil
	end
end

local function syncDevAura(player: Player)
	local character = player.Character
	local hrp = root(player)
	-- only while the One of One title is WORN (one title at a time, Sean 2026-11-29)
	local enabled = player:GetAttribute("DF_OneOfOne") == true and player:GetAttribute("DF_LevelTitleId") == "OneOfOne" and not reduceEffects()
	if not enabled or hrp == nil or character == nil then
		removeDevAura(player)
		return
	end
	local current = devAuraState[player]
	if current and current.character == character and current.highlight.Parent ~= nil then
		return
	end
	removeDevAura(player)
	local highlight = Instance.new("Highlight")
	highlight.Name = "OneOfOneOutline"
	highlight.Adornee = character
	highlight.FillTransparency = 1 -- outline only: the avatar itself is not tinted
	highlight.OutlineColor = OUTLINE_WHITE
	highlight.OutlineTransparency = 0.3
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = character
	local emitters: { ParticleEmitter } = {}
	local smoke = {}
	for _, spec in SMOKE_PARTS do
		local part = character:FindFirstChild(spec[1])
		if part and part:IsA("BasePart") then
			local e = buildSmoke(part, spec[2], spec[3])
			table.insert(emitters, e)
			table.insert(smoke, { emitter = e, rate = spec[2] })
		end
	end
	local chest = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if chest and chest:IsA("BasePart") then
		table.insert(emitters, buildEmbers(chest))
	end
	local trail = buildTrail(hrp)
	local light = Instance.new("PointLight")
	light.Name = "OneOfOneGlow"
	light.Color = OUTLINE_WHITE
	light.Brightness = 0.25
	light.Range = 7
	light.Shadows = false
	light.Parent = hrp
	local ring, strokes, gradient = buildRing()
	ring.Parent = workspace.CurrentCamera
	local ripple, rippleStrokes = buildRipple()
	ripple.Parent = workspace.CurrentCamera
	devAuraState[player] = {
		highlight = highlight, emitters = emitters, light = light, character = character, seed = (player.UserId % 97) / 10,
		smoke = smoke, trail = trail,
		ring = ring, ringStrokes = strokes, ringGradient = gradient, ringAlpha = 0, stillFor = 0,
		charge = 0, gapShown = 0, orbitT = nil, orbited = false, motes = buildMotes(),
		ripple = ripple, rippleStrokes = rippleStrokes, rippleT = nil, movedFor = 0, wasMoving = false,
	}
	-- the trail is not in `emitters` (animateOneOfOne switches it on only while walking) but must be cleaned up with the rest
	table.insert(emitters, trail)
end

-- ===== The Founder aura (Sean, 2026-11-29): while the Founder title is worn =====
-- The gold match of the One of One flame, but calm and regal: a soft GOLD outline traces the avatar (a Highlight, no fill, hidden
-- behind walls) and slowly breathes between deep gold and pale champagne; small gold motes of light drift up off the body; a few
-- bright glints twinkle around the head; a warm gold glow lights the player. Reduce effects removes it all; it also hides beyond
-- Collector.AuraDrawDistance. Light on phones: 1 Highlight, 1 light, ~4 emitters with a handful of particles each.
type FounderAura = { highlight: Highlight, emitters: { ParticleEmitter }, light: PointLight, character: Model }
local founderState: { [Player]: FounderAura } = {}
local FOUNDER_GOLD = Color3.fromRGB(255, 205, 90)
local FOUNDER_DEEP = Color3.fromRGB(196, 136, 30)
local FOUNDER_PALE = Color3.fromRGB(255, 240, 196)
-- body parts that shed rising motes: { part, particles per second, size }
local MOTE_PARTS = { { "UpperTorso", 4, 0.22 }, { "LowerTorso", 3, 0.2 }, { "LeftUpperArm", 2, 0.18 }, { "RightUpperArm", 2, 0.18 } }

local function removeFounderAura(player: Player)
	local state = founderState[player]
	if state then
		state.highlight:Destroy()
		state.light:Destroy()
		for _, e in state.emitters do
			e:Destroy()
		end
		founderState[player] = nil
	end
end

local function buildMote(part: BasePart, rate: number, size: number): ParticleEmitter
	local mote = Instance.new("ParticleEmitter")
	mote.Name = "FounderMotes"
	mote.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	mote.Shape = Enum.ParticleEmitterShape.Box
	mote.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface -- they leave from the skin, so they hug the outline
	mote.EmissionDirection = Enum.NormalId.Top
	mote.Rate = rate
	mote.Lifetime = NumberRange.new(1.4, 2.2)
	mote.Speed = NumberRange.new(0.6, 1.2)
	mote.SpreadAngle = Vector2.new(15, 15)
	mote.Acceleration = Vector3.new(0, 1.4, 0) -- drifting up, slowly
	mote.Drag = 0.4
	mote.LightEmission = 1
	mote.LightInfluence = 0
	mote.Color = ColorSequence.new(FOUNDER_PALE, FOUNDER_GOLD)
	mote.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, size), NumberSequenceKeypoint.new(1, 0) })
	mote.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.7, 0.35), NumberSequenceKeypoint.new(1, 1) })
	mote.Parent = part
	return mote
end

local function syncFounderAura(player: Player)
	local character = player.Character
	local hrp = root(player)
	local head = character and character:FindFirstChild("Head")
	local enabled = player:GetAttribute("DF_LevelTitleId") == "Founder" and not reduceEffects()
	if not enabled or hrp == nil or head == nil or not head:IsA("BasePart") then
		removeFounderAura(player)
		return
	end
	local current = founderState[player]
	if current and current.character == character and current.highlight.Parent ~= nil then
		return
	end
	removeFounderAura(player)
	local highlight = Instance.new("Highlight")
	highlight.Name = "FounderOutline"
	highlight.Adornee = character
	highlight.FillTransparency = 1 -- outline only: the avatar itself is not tinted
	highlight.OutlineColor = FOUNDER_DEEP
	highlight.OutlineTransparency = 0.35
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = character
	local emitters: { ParticleEmitter } = {}
	for _, spec in MOTE_PARTS do
		local part = character:FindFirstChild(spec[1])
		if part and part:IsA("BasePart") then
			table.insert(emitters, buildMote(part, spec[2], spec[3]))
		end
	end
	local glints = Instance.new("ParticleEmitter") -- a few bright glints twinkling around the head
	glints.Name = "FounderGlints"
	glints.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	glints.Shape = Enum.ParticleEmitterShape.Sphere
	glints.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	glints.Rate = 3
	glints.Lifetime = NumberRange.new(0.6, 1.1)
	glints.Speed = NumberRange.new(0.2, 0.5)
	glints.SpreadAngle = Vector2.new(180, 180)
	glints.LightEmission = 1
	glints.LightInfluence = 0
	glints.Color = ColorSequence.new(Color3.new(1, 1, 1), FOUNDER_GOLD)
	glints.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.3), NumberSequenceKeypoint.new(1, 0) })
	glints.Parent = head
	table.insert(emitters, glints)
	local light = Instance.new("PointLight")
	light.Name = "FounderGlow"
	light.Color = FOUNDER_GOLD
	light.Brightness = 0.5
	light.Range = 9
	light.Shadows = false
	light.Parent = hrp
	founderState[player] = { highlight = highlight, emitters = emitters, light = light, character = character :: Model }
end

-- Every frame: the gold outline breathes (deep gold <-> champagne), the glow follows it, everything hides when far away.
local function animateFounder(now: number)
	local mine = root(localPlayer)
	for player, state in founderState do
		local hrp = root(player)
		if hrp == nil or state.highlight.Parent == nil then
			continue
		end
		local near = mine == nil or (hrp.Position - mine.Position).Magnitude <= Collector.AuraDrawDistance
		state.highlight.Enabled = near
		state.light.Enabled = near
		for _, e in state.emitters do
			e.Enabled = near
		end
		local pulse = 0.5 + 0.5 * math.sin(now * 1.6 + player.UserId % 7)
		state.highlight.OutlineColor = FOUNDER_DEEP:Lerp(FOUNDER_PALE, pulse * 0.6)
		state.highlight.OutlineTransparency = 0.2 + 0.3 * (1 - pulse)
		state.light.Brightness = 0.35 + 0.3 * pulse
	end
end

-- One RaycastParams reused for the ink ring (it must not land on the dev's own body).
local ringParams = RaycastParams.new()
ringParams.FilterType = Enum.RaycastFilterType.Exclude
ringParams.IgnoreWater = true
local function ringRayParams(character: Model): RaycastParams
	ringParams.FilterDescendantsInstances = { character, workspace.CurrentCamera }
	return ringParams
end

-- Every frame: the white outline breathes, the ink ring settles in while standing still, and the title's shine sweeps.
local function animateOneOfOne(now: number)
	local mine = root(localPlayer)
	for player, state in devAuraState do
		local hrp = root(player)
		if hrp == nil or state.highlight.Parent == nil then
			continue
		end
		local near = mine == nil or (hrp.Position - mine.Position).Magnitude <= Collector.AuraDrawDistance
		state.highlight.Enabled = near
		state.light.Enabled = near
		local t = now + state.seed
		local pulse = 0.5 + 0.5 * math.sin(t * 1.3) -- slow breath
		local humanoid = state.character:FindFirstChildOfClass("Humanoid")
		local moving = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
		local airborne = humanoid ~= nil and humanoid.FloorMaterial == Enum.Material.Air
		local dt = if state.lastNow then math.clamp(now - state.lastNow, 0, 0.1) else 0
		state.lastNow = now
		state.stillFor = if moving or airborne then 0 else state.stillFor + dt
		-- STOP: one ink ripple when they plant their feet after walking
		if moving then
			state.movedFor += dt
		elseif state.wasMoving and not airborne and state.movedFor >= MOVE_BEFORE_RIPPLE and near then
			state.rippleT = 0
		end
		if not moving then
			state.movedFor = 0
		end
		state.wasMoving = moving
		-- CHARGE: standing still long enough
		local chargeTarget = if near and state.stillFor >= CHARGE_SECONDS then 1 else 0
		state.charge = if chargeTarget > state.charge then math.min(1, state.charge + dt / CHARGE_IN) else math.max(0, state.charge - dt / CHARGE_OUT)
		local charge = state.charge
		state.highlight.OutlineTransparency = (0.12 + 0.32 * (1 - pulse)) * (1 - 0.75 * charge)
		state.light.Brightness = 0.18 + 0.14 * pulse + 0.2 * charge
		for _, e in state.emitters do
			e.Enabled = near
		end
		-- the smoke reacts: straight up and calm when standing (heavier when charged), low and lingering when walking
		for _, entry in state.smoke do
			entry.emitter.Rate = entry.rate * (if moving then 1.3 else 1) * (1 + 0.7 * charge)
			entry.emitter.Acceleration = if moving then Vector3.new(0, 0.3, 0) else Vector3.new(0, 0.9 + 0.5 * charge, 0)
		end
		if state.trail then
			state.trail.Enabled = near and moving
		end
		-- the ink ring: settles in after standing still, gone the moment they walk or jump
		local target = if near and state.stillFor >= RING_STILL_SECONDS then 1 else 0
		local step = if target > state.ringAlpha then dt / RING_FADE_IN else dt / RING_FADE_OUT
		state.ringAlpha = if target > state.ringAlpha then math.min(target, state.ringAlpha + step) else math.max(target, state.ringAlpha - step)
		if charge >= 0.99 and not state.orbited then
			state.orbited = true -- the motes turn ONCE per charge
			state.orbitT = 0
		elseif charge <= 0 then
			state.orbited = false
		end
		local busy = state.ringAlpha > 0 or state.rippleT ~= nil or state.orbitT ~= nil
		if busy then
			local hit = workspace:Raycast(hrp.Position, Vector3.new(0, -8, 0), ringRayParams(state.character))
			state.groundY = if hit then hit.Position.Y + 0.04 else hrp.Position.Y - 3
		end
		local ground = state.groundY or (hrp.Position.Y - 3)
		if state.ringAlpha > 0 then
			state.ring.CFrame = CFrame.new(hrp.Position.X, ground, hrp.Position.Z) * CFrame.Angles(0, t * 0.25, 0) -- turns very slowly
			local breathe = 0.92 + 0.08 * pulse
			for _, entry in state.ringStrokes do
				entry.stroke.Transparency = 1 - (1 - entry.base) * state.ringAlpha * breathe
			end
			if math.abs(state.gapShown - charge) > 0.02 or (charge == 0 and state.gapShown ~= 0) or (charge == 1 and state.gapShown ~= 1) then
				state.gapShown = charge -- the brush stroke sweeps closed as it charges (rebuilt only while it changes)
				state.ringGradient.Transparency = gapSequence(charge)
			end
		elseif state.ringStrokes[1].stroke.Transparency < 1 then
			for _, entry in state.ringStrokes do
				entry.stroke.Transparency = 1
			end
		end
		-- the ripple: grows fast, eases out, fades
		if state.rippleT then
			state.rippleT += dt
			local k = math.clamp(state.rippleT / RIPPLE_SECONDS, 0, 1)
			if k >= 1 then
				state.rippleT = nil
				for _, entry in state.rippleStrokes do
					entry.stroke.Transparency = 1
				end
			else
				local grow = 1 - (1 - k) ^ 3
				local size = 1 + (RIPPLE_SIZE - 1) * grow
				state.ripple.Size = Vector3.new(size, 0.05, size)
				state.ripple.CFrame = CFrame.new(hrp.Position.X, ground + 0.01, hrp.Position.Z)
				for _, entry in state.rippleStrokes do
					entry.stroke.Transparency = 1 - (1 - entry.base) * (1 - k)
				end
			end
		end
		-- the motes: one slow turn around the waist, rising a little, fading in and out
		if state.orbitT then
			state.orbitT += dt
			local k = state.orbitT / ORBIT_SECONDS
			if k >= 1 or charge < 0.5 then
				state.orbitT = nil
				for _, mote in state.motes do
					mote.Transparency = 1
				end
			else
				local fade = math.min(1, k / 0.15, (1 - k) / 0.3)
				for i, mote in state.motes do
					local angle = (i / MOTES) * math.pi * 2 + k * math.pi * 2
					local radius = 2.4 - 0.4 * k
					mote.CFrame = CFrame.new(hrp.Position.X + math.cos(angle) * radius, ground + 1.2 + 1.2 * k + 0.15 * math.sin(angle * 2), hrp.Position.Z + math.sin(angle) * radius)
					mote.Transparency = 1 - 0.9 * fade
				end
			end
		end
	end
	-- the plaque titles (One of One, Founder): a bright band sweeps across the lettering, the rim slowly turns
	local restoring = localPlayer:GetAttribute("DF_Restoring") == true -- every title hides while you restore (RestorationView sets it)
	for _, player in Players:GetPlayers() do
		local head = player.Character and player.Character:FindFirstChild("Head")
		local board = head and head:FindFirstChild("FlairTitle")
		if board and board:IsA("BillboardGui") then
			board.Enabled = not restoring
		end
		if board and board:GetAttribute("Style") == "OneOfOne" then
			for _, d in board:GetChildren() do
				if d.Name == "Gem" and d:IsA("Frame") then
					d.Rotation = 45 + (now * 40) % 360
					d.BackgroundTransparency = 0.25 + 0.5 * (0.5 + 0.5 * math.sin(now * 3 + d.Position.X.Scale * 6))
				end
			end
		end
		if board and PLAQUES[board:GetAttribute("Style")] then
			local label = board:FindFirstChild("Label")
			local sheen = label and label:FindFirstChild("Sheen")
			if sheen and sheen:IsA("UIGradient") then
				local phase = (now % 4) / 4
				sheen.Offset = Vector2.new(-1.2 + 2.4 * math.min(phase * 1.5, 1), 0)
			end
			local plaque = board and board:FindFirstChild("Plaque")
			local rim = plaque and plaque:FindFirstChild("RimSheen", true)
			if rim and rim:IsA("UIGradient") then
				rim.Rotation = (now * 50) % 360
			end
		end
	end
end

-- ===== Glow Pack bursts (only YOU see yours; it's a reward for what you just did) =====

local function burst(colors: { Color3 }, count: number)
	if reduceEffects() then
		return
	end
	local entitlements = ClientState.Get("entitlements")
	if type(entitlements) ~= "table" or entitlements.GlowPack ~= true then
		return
	end
	local hrp = root(localPlayer)
	if hrp == nil then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(colors[1], colors[#colors])
	emitter.LightEmission = 0.7
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(1.0, 1.8)
	emitter.Speed = NumberRange.new(6, 14)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	emitter.Acceleration = Vector3.new(0, -6, 0)
	emitter.Parent = hrp
	emitter:Emit(count)
	task.delay(2.2, function()
		emitter:Destroy()
	end)
end

function FlairController.Init() end

function FlairController.Start()
	local function hook(player: Player)
		for _, name in { "DF_Pet", "DF_PetColor" } do
			player:GetAttributeChangedSignal(name):Connect(function()
				syncPet(player)
			end)
		end
		-- only the WORN title shows (DF_LevelTitle / DF_LevelTitleId); its aura follows what is worn
		for _, name in { "DF_LevelTitle", "DF_LevelTitleId" } do
			player:GetAttributeChangedSignal(name):Connect(function()
				syncTitle(player)
				syncDevAura(player)
				syncFounderAura(player)
			end)
		end
		player:GetAttributeChangedSignal("DF_OneOfOne"):Connect(function() syncDevAura(player) end)
		player.CharacterAdded:Connect(function()
			task.wait(0.5)
			syncTitle(player)
			syncDevAura(player)
			syncFounderAura(player)
		end)
		syncPet(player)
		syncTitle(player)
		syncDevAura(player)
		syncFounderAura(player)
	end
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerAdded:Connect(hook)
	Players.PlayerRemoving:Connect(function(player)
		removePet(player)
		removeDevAura(player)
		removeFounderAura(player)
	end)
	ClientState.OnChanged("settings.reduceEffects", function()
		for _, player in Players:GetPlayers() do
			syncDevAura(player)
			syncFounderAura(player)
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for player, entry in pets do
			placePet(player, entry, dt, now)
		end
		animateOneOfOne(now)
		animateFounder(now)
	end)

	Remotes.ItemRestored.OnClientEvent:Connect(function()
		burst({ Color3.fromRGB(255, 214, 100), Color3.fromRGB(255, 244, 200) }, 40) -- golden shimmer
	end)
	Remotes.BoxOpened.OnClientEvent:Connect(function()
		burst({ Color3.fromRGB(255, 110, 170), Color3.fromRGB(110, 200, 255) }, 60) -- confetti
	end)
end

return FlairController
