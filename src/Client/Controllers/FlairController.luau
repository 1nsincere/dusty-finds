-- FlairController.luau (StarterPlayerScripts.Client.Controllers.FlairController)
-- Purpose: the VIP / pass cosmetics everybody can see (docs/12 Stage 5), all drawn on the client from Player attributes the server
-- sets (MonetizationService.PublishCosmetics): the COMPANION PET that follows a player (DF_Pet, DF_PetColor), the VIP TITLE above
-- the head (DF_Title, with a star for VIP), and the GLOW PACK sparkle / confetti bursts when YOU finish restoring or open a box
-- (ClientState entitlements.GlowPack). Looks only; nothing is sent to the server.
-- Owner: Dev 1 (Ace). Depends on: Shared.Config.Monetization (pet looks), Shared.Config.Collector (draw distance), Shared.Remotes
-- (ItemRestored, BoxOpened events), ClientState.
-- Performance: pets and titles only for players within AuraDrawDistance; a pet is ~10 anchored parts (Blender meshes from
-- ReplicatedStorage.Assets.Pets, tools/blender/pets.py + tools/studio/SetupPets.luau; plain ball pets if a template is missing).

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
local ArchitectEmblem = require(script.Parent.Parent:WaitForChild("ArchitectEmblem")) -- Ace's mark on The Architect title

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
local pets: { [Player]: { model: Model, kind: string, color: string, body: BasePart, seed: number, [string]: any } } = {}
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

-- ===== Blender pets (Sean, 2026-12-05) =====
-- The template's parts keep their pose relative to the pet's bottom centre ("Rest"), ears and tails wobble around "Pivot".
-- Rest is shifted down so the pose point stays the old body centre: placePet works the same for both kinds of pet.
local TEMPLATE_DROP = 0.65 -- the old ball body's half height
local TINT = { Fur = 0, EarL = 0, EarR = 0, Tail = 0, Light = 1, TailPuff = 1 } -- 0 = the pet colour, 1 = its light shade
local WAG = { Cat = { speed = 2.6, amount = 0.3 }, Pup = { speed = 11, amount = 0.45 }, Bunny = { speed = 7, amount = 0.18 } }

local function buildTemplatePet(kind: string, color: Color3): (Model?, BasePart?)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local templates = assets and assets:FindFirstChild("Pets")
	local tpl = templates and templates:FindFirstChild(kind)
	if not (tpl and tpl:IsA("Model") and tpl.PrimaryPart) then
		return nil, nil
	end
	local model = tpl:Clone()
	model.Name = "Pet"
	local root = model.PrimaryPart :: BasePart
	local drop = CFrame.new(0, -TEMPLATE_DROP, 0)
	local light = color:Lerp(Color3.new(1, 1, 1), 0.6)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			p:SetAttribute("Rest", drop * root.CFrame:ToObjectSpace(p.CFrame))
			local pivot = p:GetAttribute("Pivot")
			if typeof(pivot) == "Vector3" then
				p:SetAttribute("Pivot", drop * root.CFrame:PointToObjectSpace(pivot)) -- template space -> Rest space
			end
			local tint = TINT[p.Name]
			if tint == 1 then
				p.Color = light
			elseif tint == 0 then
				p.Color = if kind == "Pup" and p.Name:match("^Ear") then color:Lerp(Color3.fromRGB(40, 36, 36), 0.35) else color
			end
		end
	end
	return model, root
end

-- Ear twitch / tail wag / blink, applied on top of each part's Rest pose. Cheap: a few CFrame multiplies per part.
local function wobble(entry: any, p: BasePart, rest: CFrame, now: number): CFrame
	local pivot = p:GetAttribute("Pivot")
	if typeof(pivot) ~= "Vector3" then
		return rest
	end
	local turn
	if p.Name == "Tail" or p.Name == "TailPuff" then
		local w = WAG[entry.kind] or WAG.Cat
		turn = CFrame.Angles(0, math.sin(now * w.speed + entry.seed) * w.amount, 0)
	else
		-- every ~4 s one quick flick outward (both ears, the left one a hair later)
		local t = (now + entry.seed) % 4.2 - (if p.Name:match("L$") then 0.06 else 0)
		local flick = if t > 0 and t < 0.3 then math.sin(t / 0.3 * math.pi) * 0.35 else 0
		turn = CFrame.Angles(0, 0, if pivot.X < 0 then flick else -flick) -- outward, whichever side the importer put the ear
	end
	return CFrame.new(pivot) * turn * CFrame.new(-pivot) * rest
end

local function blink(entry: any, now: number)
	local eyes = entry.model:FindFirstChild("Eyes")
	if not (eyes and eyes:IsA("BasePart")) then
		return
	end
	entry.eyeSize = entry.eyeSize or eyes.Size
	local closed = (now + entry.seed * 3) % 3.7 < 0.13
	if closed ~= entry.blinking then
		entry.blinking = closed
		eyes.Size = if closed then entry.eyeSize * Vector3.new(1, 0.15, 1) else entry.eyeSize
		local shine = entry.model:FindFirstChild("Shine")
		if shine and shine:IsA("BasePart") then
			shine.Transparency = if closed then 1 else 0
		end
	end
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
	local color = petColor(kind, colorId)
	local model, body = buildTemplatePet(kind, color)
	if not (model and body) then
		model, body = buildPet(kind, color) -- no Blender template in this place: the ball pet
	end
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
	if mine and (hrp.Position - mine.Position).Magnitude > Collector.AuraDrawDistance then
		entry.model.Parent = nil -- too far to matter (saves work on phones)
		return
	end
	if entry.model.Parent == nil then
		entry.model.Parent = folder
	end
	-- follow behind and to the right of the player: little hops while the player moves, a gentle bob when they stand still
	local moving = (hrp.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 2
	local bob = if moving then math.abs(math.sin(now * 9 + entry.seed)) * 0.4 else math.sin(now * 3 + entry.seed) * 0.08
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
			local rest = p:GetAttribute("Rest")
			if typeof(rest) == "CFrame" then
				p.CFrame = pose * wobble(entry, p, rest, now)
			else
				p.CFrame = pose * CFrame.new(p:GetAttribute("Offset") :: Vector3)
			end
		end
	end
	blink(entry, now)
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
		sub = "", size = Vector2.new(240, 74), clean = true, emblem = true, -- the Founder layout in monochrome (2026-12-03), devs only;
		-- 2026-12-04: renamed THE ARCHITECT, Ace's emblem (ArchitectEmblem) replaces the ◆ on top
	},
	-- Lead Developer (2026-12-04): the clean Founder layout in steel blue, a gear on top. A notch under The Architect: no emblem, no aura
	Developer = {
		ink = Color3.fromRGB(226, 240, 255), light = Color3.fromRGB(120, 176, 232), deep = Color3.fromRGB(14, 32, 58),
		plaque = Color3.fromRGB(14, 24, 40), shade = Color3.fromRGB(190, 206, 224), rimMid = Color3.fromRGB(230, 242, 255),
		sheenEdge = Color3.fromRGB(110, 160, 214), sheenNear = Color3.fromRGB(176, 212, 246),
		sub = "", size = Vector2.new(220, 58), clean = true, crown = "⚙",
	},
	Founder = {
		ink = Color3.fromRGB(255, 236, 170), light = Color3.fromRGB(242, 193, 78), deep = Color3.fromRGB(92, 58, 12),
		plaque = Color3.fromRGB(32, 22, 12), shade = Color3.fromRGB(214, 196, 168), rimMid = Color3.fromRGB(255, 246, 214),
		sheenEdge = Color3.fromRGB(214, 160, 52), sheenNear = Color3.fromRGB(240, 196, 92),
		sub = "", size = Vector2.new(220, 58), clean = true, -- Sean 2026-11-29: "make it look clean": no box, crown + FOUNDER + gold line
	},
	-- Content Creator (Sean 2026-12-08): the clean layout in a bright video red with a ▶ play button on top. Admin-given (/title)
	ContentCreator = {
		ink = Color3.fromRGB(255, 238, 240), light = Color3.fromRGB(240, 70, 90), deep = Color3.fromRGB(74, 10, 22),
		plaque = Color3.fromRGB(40, 10, 16), shade = Color3.fromRGB(224, 196, 200), rimMid = Color3.fromRGB(255, 220, 226),
		sheenEdge = Color3.fromRGB(236, 84, 104), sheenNear = Color3.fromRGB(255, 160, 172),
		sub = "", size = Vector2.new(250, 58), clean = true, crown = "▶",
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
	if look.emblem then
		-- The Architect: Ace's emblem on top (white, with a soft ink shadow so it reads on bright walls too)
		local holder = Instance.new("Frame")
		holder.Name = "Crown"
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0)
		holder.Position = UDim2.fromScale(0.5, 0)
		holder.Size = UDim2.fromScale(1, 0.4)
		holder.Parent = board
		local shadow = ArchitectEmblem.Build(holder, look.deep, 28)
		shadow.Name = "EmblemShadow"
		shadow.Position = UDim2.new(0.5, 1, 0.5, 1)
		ArchitectEmblem.SetTransparency(shadow, 0.4)
		ArchitectEmblem.Build(holder, look.ink, 28)
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Position = UDim2.fromScale(0.5, 0.42)
		label.Size = UDim2.fromScale(1, 0.4)
	else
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
	end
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
	line.Position = UDim2.fromScale(0.5, if look.emblem then 0.88 else 0.86)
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
	local shown = if style == "OneOfOne" then "THE ARCHITECT" elseif style == "Founder" then string.upper(string.gsub(text, "^👑%s*", ""))
		elseif style == "Developer" then "LEAD DEVELOPER" else text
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
-- The only black-and-white figure in a colourful game. Hand-made art from tools/blender/ink_aura_vfx.py (ink wisp, dry-brush
-- stroke, dust puff, glint, sculpted stones), never Roblox's default particle textures.
--   * always: a thin WHITE outline that breathes; ink smoke off the shoulders; a few white glints rising
--   * walking: the smoke trails behind like a cape. STOP after walking: one ink ripple across the floor
--   * standing still ~1 s: a white-to-ink flame column rises around the whole body, slow debris floats up off the floor, and
--     dust is pushed out from the feet (replaced the stones, then the comets/ribbons: "aura farm" look, slow and heavy, 2026-12-03)
--   * standing still ~3.5 s (CHARGED): the flame grows taller and denser, white lightning crackles around the body, the smoke thickens, the outline and the
--     glow brighten, and a soft aura pulse ripples out every few seconds
-- Local only (each screen draws it; nothing is sent). Reduce effects removes it all; it hides beyond Collector.AuraDrawDistance.
-- Cost: 1 Highlight, 1 light, 8 emitters, 10 bolt segments, 1 ripple disc, 1 raycast per frame while the ground effects show.

-- Uploaded with OneOfOne_AuraVfx.glb (Import 3D; ids read from the carrier quads). "" = not imported yet: built-in fallback.
local INK_ART = {
	wisp = "rbxassetid://111083308098341",
	brush = "rbxassetid://129845026707279",
	dust = "rbxassetid://125578379251738",
	glint = "rbxassetid://92700536422878",
}
local FALLBACK_ART = {
	wisp = "rbxasset://textures/particles/smoke_main.dds",
	brush = "",
	dust = "rbxasset://textures/particles/smoke_main.dds",
	glint = "rbxasset://textures/particles/sparkles_main.dds",
}
local function art(key: string): string
	local id = INK_ART[key]
	return if id ~= "" then id else FALLBACK_ART[key]
end

type RingStroke = { stroke: UIStroke, base: number }
type Bolt = { segs: { BasePart }, t: number? }
type DevAura = {
	highlight: Highlight, emitters: { ParticleEmitter }, light: PointLight, character: Model, seed: number,
	smoke: { { emitter: ParticleEmitter, rate: number } }, trail: ParticleEmitter, dust: ParticleEmitter,
	anchor: BasePart, flames: ParticleEmitter, flameField: BasePart, drops: ParticleEmitter, dropField: BasePart,
	bolts: { Bolt }, boltIn: number, rng: Random, lift: number, charge: number, stillFor: number,
	ripple: BasePart, rippleStrokes: { RingStroke }, rippleT: number?, rippleSize: number, rippleStrength: number,
	movedFor: number, wasMoving: boolean, pulseIn: number, lastNow: number?, groundY: number?,
	energy: ParticleEmitter, streaks: ParticleEmitter,
}
local devAuraState: { [Player]: DevAura } = {}

local OUTLINE_WHITE = Color3.fromRGB(250, 250, 252)
local SMOKE_PALE = Color3.fromRGB(150, 150, 156) -- a pale start so the smoke still reads on dark floors
local SMOKE_GREY = Color3.fromRGB(78, 78, 84)
local SMOKE_BLACK = Color3.fromRGB(10, 10, 12)
local INK = Color3.fromRGB(14, 14, 16)
local LIFT_AFTER, LIFT_IN, LIFT_OUT = 1, 1.6, 0.35 -- seconds still before the ground gives way; rise; fall
local CHARGE_AFTER, CHARGE_IN, CHARGE_OUT = 3.5, 0.9, 0.3
local PULSE_EVERY = 2.8 -- seconds between aura pulses while charged
local RIPPLE_SECONDS, STOP_RIPPLE_SIZE, PULSE_RIPPLE_SIZE = 0.55, 8.5, 7
local MOVE_BEFORE_RIPPLE = 0.5
local BOLT_COUNT, BOLT_SEGMENTS = 2, 5
local BOLT_SECONDS = 0.13 -- how long one crackle shows
local BOLT_GAP_MIN, BOLT_GAP_MAX = 0.45, 1.3 -- seconds between crackles while charged
local BOLT_HEIGHT = 2.6 -- centre of the lightning shell above the feet (chest)
local SMOKE_PARTS = {
	{ "UpperTorso", 2.4, 1.1 },
	{ "LeftUpperArm", 1, 0.7 },
	{ "RightUpperArm", 1, 0.7 },
}

local function smokeLook(e: ParticleEmitter, size: number)
	e.Texture = art("wisp")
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
		NumberSequenceKeypoint.new(0.15, 0.58),
		NumberSequenceKeypoint.new(0.6, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.RotSpeed = NumberRange.new(-24, 24)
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

-- The cape of smoke: world-space particles with no speed stay where they were born, so they trail behind while walking.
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

local function buildGlints(part: BasePart): ParticleEmitter
	local glints = Instance.new("ParticleEmitter")
	glints.Name = "OneOfOneGlints"
	glints.Texture = art("glint")
	glints.Shape = Enum.ParticleEmitterShape.Box
	glints.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	glints.EmissionDirection = Enum.NormalId.Top
	glints.Rate = 1.4
	glints.Lifetime = NumberRange.new(2.4, 3.6)
	glints.Speed = NumberRange.new(0.4, 1)
	glints.SpreadAngle = Vector2.new(35, 35)
	glints.Acceleration = Vector3.new(0, 0.5, 0)
	glints.Drag = 0.4
	glints.LightEmission = 1
	glints.LightInfluence = 0
	glints.Color = ColorSequence.new(OUTLINE_WHITE)
	glints.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.32),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	glints.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.05),
		NumberSequenceKeypoint.new(0.75, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	glints.Parent = part
	return glints
end

-- Pressure dust: a flat fan of puffs pushed out along the floor in every direction from the feet.
local function buildDust(anchor: BasePart): ParticleEmitter
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "OneOfOneDust"
	dust.Texture = art("dust")
	dust.EmissionDirection = Enum.NormalId.Front
	dust.SpreadAngle = Vector2.new(180, 4) -- a full circle, flat to the floor
	dust.Rate = 0
	dust.Lifetime = NumberRange.new(0.7, 1.1)
	dust.Speed = NumberRange.new(3.5, 5.5)
	dust.Drag = 3.2
	dust.Acceleration = Vector3.new(0, 0.4, 0)
	dust.LightEmission = 0
	dust.LightInfluence = 0.6
	dust.Color = ColorSequence.new(Color3.fromRGB(196, 192, 186), Color3.fromRGB(120, 118, 114))
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 1.6),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.62),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.RotSpeed = NumberRange.new(-60, 60)
	dust.Rotation = NumberRange.new(0, 360)
	dust.Parent = anchor
	return dust
end

local function invisiblePart(name: string, size: Vector3): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = size
	return part
end

-- Rising motes: white and ink specks drift up off the floor around the feet, as if gravity let go (reversed rain).
local function buildDrops(field: BasePart): ParticleEmitter
	local drops = Instance.new("ParticleEmitter")
	drops.Name = "OneOfOneDrops"
	drops.Texture = art("dust")
	drops.Shape = Enum.ParticleEmitterShape.Box
	drops.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	drops.EmissionDirection = Enum.NormalId.Top
	drops.Rate = 0
	drops.Lifetime = NumberRange.new(1.4, 2.2)
	drops.Speed = NumberRange.new(0.5, 1.1) -- slow, weightless drift
	drops.SpreadAngle = Vector2.new(6, 6)
	drops.Acceleration = Vector3.new(0, 0.6, 0)
	drops.Drag = 0.3
	drops.LightEmission = 0.3
	drops.LightInfluence = 0
	drops.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, OUTLINE_WHITE),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 150, 156)),
		ColorSequenceKeypoint.new(1, INK),
	})
	drops.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, 0.22),
		NumberSequenceKeypoint.new(1, 0.08),
	})
	drops.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	drops.Parent = field
	return drops
end

-- The aura flame: wisps born in a box around the feet shoot straight up and fade, wrapping the whole body in a column of
-- white-to-ink fire. Slow and heavy, nothing spins.
local function buildFlames(field: BasePart): ParticleEmitter
	local flames = Instance.new("ParticleEmitter")
	flames.Name = "OneOfOneFlames"
	flames.Texture = art("wisp")
	flames.Shape = Enum.ParticleEmitterShape.Box
	flames.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	flames.EmissionDirection = Enum.NormalId.Top
	flames.Rate = 0
	flames.Lifetime = NumberRange.new(0.6, 0.95)
	flames.Speed = NumberRange.new(3.5, 5)
	flames.SpreadAngle = Vector2.new(8, 8)
	flames.Acceleration = Vector3.new(0, 2, 0)
	flames.Drag = 0.8
	flames.LightEmission = 0.15
	flames.LightInfluence = 0
	flames.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, OUTLINE_WHITE),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(170, 170, 176)),
		ColorSequenceKeypoint.new(0.7, SMOKE_GREY),
		ColorSequenceKeypoint.new(1, INK),
	})
	flames.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.4, 1.5),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	flames.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, 0.45),
		NumberSequenceKeypoint.new(0.6, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	flames.Rotation = NumberRange.new(-20, 20)
	flames.RotSpeed = NumberRange.new(-15, 15)
	flames.Parent = field
	return flames
end

-- Lightning: each bolt is a few thin neon segments along a jagged line, shown for a split second, flickering.
local function buildBolts(): { Bolt }
	local bolts: { Bolt } = {}
	for b = 1, BOLT_COUNT do
		local segs: { BasePart } = {}
		for i = 1, BOLT_SEGMENTS do
			local seg = Instance.new("Part")
			seg.Name = "OneOfOneBolt" .. b .. "_" .. i
			seg.Material = Enum.Material.Neon
			seg.Color = OUTLINE_WHITE
			seg.Size = Vector3.new(0.07, 0.07, 1)
			seg.Anchored, seg.CanCollide, seg.CanQuery, seg.CanTouch, seg.CastShadow = true, false, false, false, false
			seg.Transparency = 1
			seg.Parent = workspace.CurrentCamera
			table.insert(segs, seg)
		end
		table.insert(bolts, { segs = segs, t = nil })
	end
	return bolts
end

local function randomUnit(rng: Random): Vector3
	local v = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
	return if v.Magnitude > 0.01 then v.Unit else Vector3.yAxis
end

-- A bolt jumps between two points on a shell around the body, zig-zagging sideways at each joint.
local function fireBolt(bolt: Bolt, center: Vector3, rng: Random)
	local shell = Vector3.new(1.7, 2.3, 1.7)
	local from = center + randomUnit(rng) * shell
	local to = center + randomUnit(rng) * shell
	for _ = 1, 4 do -- keep the arc a decent length
		if (to - from).Magnitude >= 1.8 then
			break
		end
		to = center + randomUnit(rng) * shell
	end
	local points = { from }
	for i = 1, BOLT_SEGMENTS - 1 do
		table.insert(points, from:Lerp(to, i / BOLT_SEGMENTS) + randomUnit(rng) * 0.4)
	end
	table.insert(points, to)
	for i, seg in bolt.segs do
		local a, b = points[i], points[i + 1]
		seg.Size = Vector3.new(0.07, 0.07, math.max(0.05, (b - a).Magnitude))
		seg.CFrame = CFrame.lookAt((a + b) / 2, b)
	end
	bolt.t = 0
end

-- A flat invisible part with a SurfaceGui on top holding circles drawn as strokes (the ripple). Parented to the camera: local only.
local function flatDisc(name: string, size: number): (BasePart, SurfaceGui)
	local disc = invisiblePart(name, Vector3.new(size, 0.05, size))
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Ink"
	gui.Face = Enum.NormalId.Top
	gui.CanvasSize = Vector2.new(512, 512)
	gui.LightInfluence = 0
	gui.Adornee = disc
	gui.Parent = disc
	return disc, gui
end

local function circle(gui: SurfaceGui, strokes: { RingStroke }, inset: number, thickness: number, color: Color3, base: number)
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
end

local function buildRipple(): (BasePart, { RingStroke })
	local ripple, gui = flatDisc("OneOfOneRipple", 1)
	local strokes: { RingStroke } = {}
	circle(gui, strokes, 8, 22, OUTLINE_WHITE, 0.8)
	circle(gui, strokes, 12, 10, INK, 0.25)
	return ripple, strokes
end

-- ===== Power-up energy (Ace, 2026-12-04; replaced the floor sigil: "small particles floating up, super saiyan"): =====
-- bright motes and thin streaks shoot up around the body while standing still, building with the lift and blasting when charged.
-- Both ride on the flame field at the feet, so they follow the player; rates are set in animateOneOfOne.
local ENERGY_WHITE = Color3.fromRGB(255, 255, 255)
local ENERGY_SILVER = Color3.fromRGB(196, 200, 214)

local function buildEnergy(field: BasePart): (ParticleEmitter, ParticleEmitter)
	-- motes: small bright specks rising fast with a little wobble
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "ArchitectEnergy"
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- a bright round spark (the ink glint art is too faint here)
	motes.Color = ColorSequence.new(ENERGY_WHITE, ENERGY_SILVER)
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.Rate = 0
	motes.Lifetime = NumberRange.new(0.5, 0.9)
	motes.Speed = NumberRange.new(5, 9)
	motes.EmissionDirection = Enum.NormalId.Top
	motes.SpreadAngle = Vector2.new(8, 8)
	motes.Acceleration = Vector3.new(0, 4, 0)
	motes.Drag = 1
	motes.Shape = Enum.ParticleEmitterShape.Box
	motes.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.6, 0.32), NumberSequenceKeypoint.new(1, 0) })
	motes.Brightness = 3
	motes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.15, 0), NumberSequenceKeypoint.new(1, 0.4) })
	motes.ZOffset = 0.5
	motes.Parent = field
	-- streaks: thin lines of energy stretched along their path, the "aura flaring up" look
	local streaks = Instance.new("ParticleEmitter")
	streaks.Name = "ArchitectStreaks"
	streaks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	streaks.Color = ColorSequence.new(ENERGY_WHITE)
	streaks.LightEmission = 1
	streaks.LightInfluence = 0
	streaks.Rate = 0
	streaks.Lifetime = NumberRange.new(0.25, 0.45)
	streaks.Speed = NumberRange.new(12, 18)
	streaks.EmissionDirection = Enum.NormalId.Top
	streaks.SpreadAngle = Vector2.new(4, 4)
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Squash = NumberSequence.new(-2.5) -- tall and thin
	streaks.Shape = Enum.ParticleEmitterShape.Box
	streaks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.38), NumberSequenceKeypoint.new(1, 0.12) })
	streaks.Brightness = 4
	streaks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.3, 0), NumberSequenceKeypoint.new(1, 1) })
	streaks.ZOffset = 0.5
	streaks.Parent = field
	return motes, streaks
end

local function removeDevAura(player: Player)
	local state = devAuraState[player]
	if state then
		state.highlight:Destroy()
		state.light:Destroy()
		state.ripple:Destroy()
		state.anchor:Destroy() -- the dust lives on it
		state.dropField:Destroy()
		state.flameField:Destroy()
		for _, bolt in state.bolts do
			for _, seg in bolt.segs do
				seg:Destroy()
			end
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
		table.insert(emitters, buildGlints(chest))
	end
	local trail = buildTrail(hrp)
	table.insert(emitters, trail)
	local light = Instance.new("PointLight")
	light.Name = "OneOfOneGlow"
	light.Color = OUTLINE_WHITE
	light.Brightness = 0.25
	light.Range = 7
	light.Shadows = false
	light.Parent = hrp
	local anchor = invisiblePart("OneOfOneAuraAnchor", Vector3.new(0.2, 0.2, 0.2))
	anchor.Parent = workspace.CurrentCamera
	local dust = buildDust(anchor)
	local dropField = invisiblePart("OneOfOneDropField", Vector3.new(6, 0.1, 6))
	dropField.Parent = workspace.CurrentCamera
	local flameField = invisiblePart("OneOfOneFlameField", Vector3.new(2.4, 0.2, 2))
	flameField.Parent = workspace.CurrentCamera
	local energy, streaks = buildEnergy(flameField)
	local ripple, rippleStrokes = buildRipple()
	ripple.Parent = workspace.CurrentCamera
	devAuraState[player] = {
		highlight = highlight, emitters = emitters, light = light, character = character, seed = (player.UserId % 97) / 10,
		smoke = smoke, trail = trail, dust = dust,
		anchor = anchor, flames = buildFlames(flameField), flameField = flameField, drops = buildDrops(dropField), dropField = dropField,
		bolts = buildBolts(), boltIn = 0.4, rng = Random.new(player.UserId),
		lift = 0, charge = 0, stillFor = 0,
		ripple = ripple, rippleStrokes = rippleStrokes, rippleT = nil, rippleSize = STOP_RIPPLE_SIZE, rippleStrength = 1,
		energy = energy, streaks = streaks,
		movedFor = 0, wasMoving = false, pulseIn = PULSE_EVERY,
	}
end

-- ===== The Founder aura (Sean, 2026-11-29): while the Founder title is worn =====
-- The gold match of the One of One flame, but calm and regal: a soft GOLD outline traces the avatar (a Highlight, no fill, hidden
-- behind walls) and slowly breathes between deep gold and pale champagne; small gold motes of light drift up off the body; a few
-- bright glints twinkle around the head; a warm gold glow lights the player. Reduce effects removes it all; it also hides beyond
-- Collector.AuraDrawDistance. Light on phones: 1 Highlight, 1 light, ~4 emitters with a handful of particles each.
-- Royal crown halo (Sean 2026-12-08): plus a glowing gold crown floating and slowly turning above the head, a ring of gold light
-- turning on the floor at the feet (a flat disc with a SurfaceGui, like the Architect's ripple) and a trail of gold sparks while
-- walking. The crown and ring are small anchored parts under the camera: local only, ~12 parts, moved once a frame.
type FounderAura = {
	highlight: Highlight, emitters: { ParticleEmitter }, light: PointLight, character: Model, head: BasePart,
	crown: { { part: BasePart, offset: CFrame } }, ring: BasePart, trail: ParticleEmitter, groundY: number?, rayAt: number,
}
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
		for _, piece in state.crown do
			piece.part:Destroy()
		end
		state.ring:Destroy()
		founderState[player] = nil
	end
end

local function founderPart(name: string, shape: Enum.PartType, size: Vector3, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = workspace.CurrentCamera
	return p
end

-- The floating crown: a thin glowing band with five points, each tipped with a pale gem. Offsets are from the crown's centre.
local CROWN_RADIUS, CROWN_POINTS = 0.55, 5
local function buildCrown(): { { part: BasePart, offset: CFrame } }
	local pieces = {}
	-- the band: a short wide cylinder standing upright (a Cylinder's axis is X, so it is turned onto Y)
	table.insert(pieces, {
		part = founderPart("FounderCrownBand", Enum.PartType.Cylinder, Vector3.new(0.18, CROWN_RADIUS * 2, CROWN_RADIUS * 2), FOUNDER_GOLD),
		offset = CFrame.Angles(0, 0, math.pi / 2),
	})
	for i = 1, CROWN_POINTS do
		local a = (i / CROWN_POINTS) * math.pi * 2
		local at = Vector3.new(math.cos(a) * CROWN_RADIUS * 0.92, 0, math.sin(a) * CROWN_RADIUS * 0.92)
		table.insert(pieces, {
			part = founderPart("FounderCrownPoint", Enum.PartType.Block, Vector3.new(0.1, 0.34, 0.1), FOUNDER_DEEP:Lerp(FOUNDER_GOLD, 0.6)),
			offset = CFrame.new(at + Vector3.new(0, 0.24, 0)) * CFrame.Angles(0, -a, 0),
		})
		table.insert(pieces, {
			part = founderPart("FounderCrownGem", Enum.PartType.Ball, Vector3.new(0.16, 0.16, 0.16), FOUNDER_PALE),
			offset = CFrame.new(at + Vector3.new(0, 0.44, 0)),
		})
	end
	return pieces
end

-- The ring of light on the floor: two gold circles and eight bright dots on the rim (they show it turning).
local FOUNDER_RING_SIZE = 6
local function buildFounderRing(): BasePart
	local disc = Instance.new("Part")
	disc.Name = "FounderRing"
	disc.Anchored, disc.CanCollide, disc.CanQuery, disc.CanTouch, disc.CastShadow = true, false, false, false, false
	disc.Transparency = 1
	disc.Size = Vector3.new(FOUNDER_RING_SIZE, 0.05, FOUNDER_RING_SIZE)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Light"
	gui.Face = Enum.NormalId.Top
	gui.CanvasSize = Vector2.new(512, 512)
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.Adornee = disc
	gui.Parent = disc
	for _, spec in { { 14, 8, FOUNDER_GOLD, 0.15 }, { 46, 3, FOUNDER_PALE, 0.45 } } do
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.new(1, -spec[1] * 2, 1, -spec[1] * 2)
		frame.BackgroundTransparency = 1
		frame.Parent = gui
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = frame
		local stroke = Instance.new("UIStroke")
		stroke.Name = "Glow"
		stroke.Thickness = spec[2]
		stroke.Color = spec[3]
		stroke.Transparency = spec[4]
		stroke.Parent = frame
	end
	for i = 1, 8 do
		local a = (i / 8) * math.pi * 2
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(0.5 + math.cos(a) * 0.4725, 0.5 + math.sin(a) * 0.4725)
		dot.Size = UDim2.fromOffset(if i % 2 == 0 then 26 else 16, if i % 2 == 0 then 26 else 16)
		dot.Rotation = 45
		dot.BackgroundColor3 = FOUNDER_PALE
		dot.BorderSizePixel = 0
		dot.Parent = gui
	end
	disc.Parent = workspace.CurrentCamera
	return disc
end

local founderRayParams = RaycastParams.new()
founderRayParams.FilterType = Enum.RaycastFilterType.Exclude
founderRayParams.IgnoreWater = true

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
	-- the walking trail: gold sparks left behind while moving (Rate set each frame from the speed)
	local trail = Instance.new("ParticleEmitter")
	trail.Name = "FounderTrail"
	trail.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	trail.Shape = Enum.ParticleEmitterShape.Box
	trail.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	trail.Rate = 0
	trail.Lifetime = NumberRange.new(0.8, 1.4)
	trail.Speed = NumberRange.new(0.2, 0.6)
	trail.SpreadAngle = Vector2.new(180, 180)
	trail.Acceleration = Vector3.new(0, -1.2, 0) -- they settle slowly, like gold dust
	trail.Drag = 1
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Color = ColorSequence.new(FOUNDER_PALE, FOUNDER_GOLD)
	trail.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) })
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	trail.Parent = hrp
	table.insert(emitters, trail)
	founderState[player] = {
		highlight = highlight, emitters = emitters, light = light, character = character :: Model, head = head :: BasePart,
		crown = buildCrown(), ring = buildFounderRing(), trail = trail, groundY = nil, rayAt = 0,
	}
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
		state.highlight.OutlineTransparency = 0.1 + 0.25 * (1 - pulse)
		state.light.Brightness = 0.45 + 0.35 * pulse
		-- the crown: floats over the head, bobbing gently and turning slowly; the gems twinkle
		local hidden = not near or state.head.Parent == nil
		local center = state.head.Position + Vector3.new(0, 1.3 + 0.08 * math.sin(now * 2), 0)
		local spin = CFrame.new(center) * CFrame.Angles(0, now * 0.8, 0)
		for i, piece in state.crown do
			piece.part.CFrame = spin * piece.offset
			piece.part.Transparency = if hidden then 1 elseif piece.part.Name == "FounderCrownGem" then 0.15 + 0.35 * (0.5 + 0.5 * math.sin(now * 4 + i)) else 0.05
		end
		-- the ring of light at the feet: finds the floor a few times a second, turns the other way to the crown
		if now - state.rayAt > 0.2 then
			state.rayAt = now
			founderRayParams.FilterDescendantsInstances = { state.character, workspace.CurrentCamera }
			local hit = workspace:Raycast(hrp.Position, Vector3.new(0, -8, 0), founderRayParams)
			state.groundY = if hit then hit.Position.Y else nil
		end
		local ground = state.groundY or (hrp.Position.Y - 3)
		local breathe = 1 + 0.04 * math.sin(now * 1.6)
		state.ring.Size = Vector3.new(FOUNDER_RING_SIZE * breathe, 0.05, FOUNDER_RING_SIZE * breathe)
		state.ring.CFrame = CFrame.new(hrp.Position.X, ground + 0.06, hrp.Position.Z) * CFrame.Angles(0, -now * 0.6, 0)
		local gui = state.ring:FindFirstChild("Light")
		if gui and gui:IsA("SurfaceGui") then
			gui.Enabled = near and state.groundY ~= nil -- no floor under them (jumping high, falling): no ring in mid-air
		end
		-- the trail: only while walking
		local speed = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude
		state.trail.Rate = if near and speed > 2 then 16 else 0
	end
end

-- One RaycastParams reused for the aura's ground effects (they must not land on the dev's own body).
local ringParams = RaycastParams.new()
ringParams.FilterType = Enum.RaycastFilterType.Exclude
ringParams.IgnoreWater = true
local function ringRayParams(character: Model): RaycastParams
	ringParams.FilterDescendantsInstances = { character, workspace.CurrentCamera }
	return ringParams
end

-- Every frame: the outline breathes, the smoke reacts, the ground gives way and the aura charges, and the title's shine sweeps.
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
			state.rippleT, state.rippleSize, state.rippleStrength = 0, STOP_RIPPLE_SIZE, 1
		end
		if not moving then
			state.movedFor = 0
		end
		state.wasMoving = moving
		-- the ground gives way (lift), then the aura charges
		local liftTarget = if near and state.stillFor >= LIFT_AFTER then 1 else 0
		state.lift = if liftTarget > state.lift then math.min(1, state.lift + dt / LIFT_IN) else math.max(0, state.lift - dt / LIFT_OUT)
		local chargeTarget = if near and state.stillFor >= CHARGE_AFTER then 1 else 0
		state.charge = if chargeTarget > state.charge then math.min(1, state.charge + dt / CHARGE_IN) else math.max(0, state.charge - dt / CHARGE_OUT)
		local lift, charge = state.lift, state.charge
		state.highlight.OutlineTransparency = (0.12 + 0.32 * (1 - pulse)) * (1 - 0.8 * charge)
		state.light.Brightness = 0.18 + 0.14 * pulse + 0.35 * charge
		state.light.Range = 7 + 3 * charge
		for _, e in state.emitters do
			e.Enabled = near
		end
		for _, entry in state.smoke do
			entry.emitter.Rate = entry.rate * (if moving then 1.3 else 1) * (1 + 0.8 * charge)
			entry.emitter.Acceleration = if moving then Vector3.new(0, 0.3, 0) else Vector3.new(0, 0.9 + 0.6 * charge, 0)
		end
		state.trail.Enabled = near and moving
		-- aura pulse: a softer ripple every few seconds while charged
		if charge >= 1 then
			state.pulseIn -= dt
			if state.pulseIn <= 0 and state.rippleT == nil then
				state.pulseIn = PULSE_EVERY
				state.rippleT, state.rippleSize, state.rippleStrength = 0, PULSE_RIPPLE_SIZE, 0.6
			end
		else
			state.pulseIn = 0.6 -- the first pulse comes right after charging
		end
		local groundShown = lift > 0 or charge > 0 or state.rippleT ~= nil
		if groundShown then
			local hit = workspace:Raycast(hrp.Position, Vector3.new(0, -8, 0), ringRayParams(state.character))
			state.groundY = if hit then hit.Position.Y else hrp.Position.Y - 3
		end
		local ground = state.groundY or (hrp.Position.Y - 3)
		local feet = Vector3.new(hrp.Position.X, ground, hrp.Position.Z)
		state.anchor.CFrame = CFrame.new(feet + Vector3.new(0, 0.25, 0))
		state.dust.Rate = if near then 22 * lift * (1 - 0.5 * charge) + (if charge > 0 then 6 else 0) else 0
		-- rising debris: slow specks drift up off the floor around the feet while still
		state.dropField.CFrame = CFrame.new(feet + Vector3.new(0, 0.1, 0))
		state.drops.Rate = if near then 7 * lift + 5 * charge else 0
		-- the aura flame: a white-and-ink column rising around the whole body, taller and denser when charged
		state.flameField.CFrame = CFrame.new(feet + Vector3.new(0, 0.3, 0))
		state.flames.Rate = if near then 26 * lift + 30 * charge else 0
		state.flames.Speed = NumberRange.new(3.5 + 2.5 * charge, 5 + 3 * charge)
		-- lightning: white arcs crackle around the body every so often while fully charged
		if near and charge >= 1 then
			state.boltIn -= dt
			if state.boltIn <= 0 then
				state.boltIn = state.rng:NextNumber(BOLT_GAP_MIN, BOLT_GAP_MAX)
				for _, bolt in state.bolts do
					if bolt.t == nil then
						fireBolt(bolt, feet + Vector3.new(0, BOLT_HEIGHT, 0), state.rng)
						break
					end
				end
			end
		else
			state.boltIn = 0.4 -- the first crackle comes right after charging
		end
		local flash = 0
		for _, bolt in state.bolts do
			if bolt.t then
				bolt.t += dt
				if bolt.t >= BOLT_SECONDS or not near then
					bolt.t = nil
					for _, seg in bolt.segs do
						seg.Transparency = 1
					end
				else
					local flicker = if math.floor(bolt.t * 45) % 2 == 0 then 0 else 0.55
					for _, seg in bolt.segs do
						seg.Transparency = flicker
					end
					flash = math.max(flash, 1 - bolt.t / BOLT_SECONDS)
				end
			end
		end
		state.light.Brightness += 1.2 * flash -- each crackle flashes the glow
		-- power-up energy: motes and streaks shoot up, building with the lift, blasting when charged (each crackle adds a burst)
		state.energy.Rate = if near then 14 * lift + 30 * charge else 0
		state.streaks.Rate = if near then 4 * lift + 16 * charge else 0
		if near and flash > 0.9 then
			state.streaks:Emit(6)
		end
		-- the ripple (stop or pulse): grows fast, eases out, fades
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
				local size = 1 + (state.rippleSize - 1) * grow
				state.ripple.Size = Vector3.new(size, 0.05, size)
				state.ripple.CFrame = CFrame.new(feet + Vector3.new(0, 0.05, 0))
				for _, entry in state.rippleStrokes do
					entry.stroke.Transparency = 1 - (1 - entry.base) * (1 - k) * state.rippleStrength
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
