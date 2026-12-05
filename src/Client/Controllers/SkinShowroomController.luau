-- SkinShowroomController.luau (StarterPlayerScripts.Client.Controllers.SkinShowroomController)
-- Purpose: the live stock showroom in the Warehouse (Sean, 2026-12-05): the Rare-and-up skins that are in stock RIGHT NOW stand
-- on a low platform behind the Skins Booth counter as the real models, with their real effects, so players see exactly what
-- they would buy. A brass plaque in front of each piece gives its name, rarity and price. At a restock the old pieces sink into
-- the platform and the new ones rise with a burst of sparkles (Legendary and up also get a spotlight beam). Nothing rare in
-- stock: a "?" crate turns on the platform and its plaque counts down to the next restock.
-- The platform stands where the Warehouse's four tool-skin tables were (removed 2026-12-05); its size is Config.Stock.Showroom.
-- CLIENT ONLY: the stock is the same roll on every screen (Shared.Stock from the server clock), so nothing is sent or saved;
-- buying still happens at the counter (SkinService checks everything). Studio test: set the Workspace attribute
-- ShowroomTest = "SkinId,SkinId" to show those skins instead of the real stock (ignored in the live game).
-- Owner: Dev 3 (Sean). Depends on: Shared.Stock, Shared.Config (Stock.Showroom, Skins, Rarities, UiSkin), UiTheme, ClientState
-- (settings.reduceEffects), SkinModelController.Track (draws model skins with their light, aura and motifs).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Stock = require(Shared:WaitForChild("Stock"))
local StockConfig = require(Config:WaitForChild("Stock"))
local Skins = require(Config:WaitForChild("Skins"))
local Rarities = require(Config:WaitForChild("Rarities"))
local Skin = require(Config:WaitForChild("UiSkin"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))

local SkinShowroomController = {}
local DEBUG = RunService:IsStudio() -- logs only in Studio, silent in the live game

local SHOW = StockConfig.Showroom
local C = Skin.COLORS

-- The same block sizes as the shop pieces (Plot Shelves / ExhibitSlots parts, ShopProps.CashCounter.Body), so model skins fit
-- exactly as they do in a shop.
local BLOCK = {
	Shelf = Vector3.new(4.2, 4.2, 11.2),
	Pedestal = Vector3.new(2.8, 4.2, 2.8),
	Cashier = Vector3.new(8.04, 3.13, 2.51),
}
local WIDTH = { Shelf = 11.2, Pedestal = 2.8, Cashier = 8.04 } -- along the platform, facing the hall
local DEPTH = { Shelf = 4.2, Pedestal = 2.8, Cashier = 2.51 }
local GAP = 1.6
-- The turn that makes each kind face the hall (-Z), matching SkinModelController's FRAME: a shelf's room side is the part's +X.
local BASE_YAW = { Shelf = math.rad(90), Pedestal = 0, Cashier = 0 }
local RISE_SECONDS = 1.3
local SINK_SECONDS = 0.8
local UPDATE_EVERY = 1 / 30
local SPOTLIGHT_FROM = 5 -- Rarities index: Legendary and up get the spotlight beam

local folder: Folder? = nil
local stageTopY = 0
local bandWidth, bandLeftX = 1, 0
local emptyLine: TextLabel? = nil -- the "next stock in" line while nothing rare is on show
local pieces: { any } = {}
local shownKey: string? = nil
local count = 0
local others: { [string]: any } = {}

local function log(...)
	if DEBUG then
		print("[SkinShowroomController]", ...)
	end
end

local function reduceEffects(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function solid(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance, collide: boolean?): Part
	return make("Part", {
		Name = name, Size = size, CFrame = cf, Color = color, Material = material, Anchored = true, CanCollide = collide == true,
		CanQuery = collide == true, CanTouch = false, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth,
	}, parent)
end

-- ===== The platform =====

local OAK = Color3.fromRGB(181, 138, 87) -- the market's stall oak
local OAK_DARK = Color3.fromRGB(110, 74, 44)
local GOLD = Color3.fromRGB(214, 170, 72)
local RISER_H = 0.5
local PLAQUE_Z_IN = 0.9 -- how far behind the platform's front edge the plaques stand

local plaques: Folder? = nil

local function buildStage(parent: Instance)
	local floor = SHOW.StageFloor
	local size = SHOW.StageSize
	local front = floor.Z - size.Z / 2
	stageTopY = floor.Y + size.Y
	local stage = make("Model", { Name = "Platform" }, parent)
	-- a low oak platform you step around (it collides), planked top, a brass edge all round and a dark plinth line at the floor
	solid("Body", Vector3.new(size.X, size.Y - 0.2, size.Z), CFrame.new(floor.X, floor.Y + (size.Y - 0.2) / 2, floor.Z), OAK_DARK, Enum.Material.Wood, stage, true)
	solid("Top", Vector3.new(size.X + 0.2, 0.2, size.Z + 0.2), CFrame.new(floor.X, stageTopY - 0.1, floor.Z), OAK, Enum.Material.WoodPlanks, stage, true)
	for _, dz in { -1, 1 } do
		solid("Edge", Vector3.new(size.X + 0.4, 0.14, 0.14), CFrame.new(floor.X, stageTopY - 0.02, floor.Z + dz * (size.Z / 2 + 0.12)), GOLD, Enum.Material.Metal, stage)
	end
	for _, dx in { -1, 1 } do
		solid("Edge", Vector3.new(0.14, 0.14, size.Z + 0.4), CFrame.new(floor.X + dx * (size.X / 2 + 0.12), stageTopY - 0.02, floor.Z), GOLD, Enum.Material.Metal, stage)
	end
	solid("Plinth", Vector3.new(size.X + 0.3, 0.16, size.Z + 0.3), CFrame.new(floor.X, floor.Y + 0.08, floor.Z), Color3.fromRGB(44, 44, 46), Enum.Material.Metal, stage)
	-- the pieces stand along the platform's width; plaques use the same span
	bandWidth = size.X - 1
	bandLeftX = floor.X - bandWidth / 2
	plaques = make("Folder", { Name = "Plaques" }, parent)
end

-- A museum plaque on a short brass stand in front of a piece, tilted back toward the hall: name, then rarity and price.
-- Returns the second line (the empty state counts down on it).
local function bandLabel(x: number, width: number, title: string, subtitle: string, subColor: Color3): TextLabel
	local w = math.clamp(width, 3, 6.2)
	local z = SHOW.StageFloor.Z - SHOW.StageSize.Z / 2 + PLAQUE_Z_IN
	local holder = make("Model", { Name = "Plaque" }, plaques)
	local postH = 1.1
	solid("Post", Vector3.new(0.16, postH, 0.16), CFrame.new(x, stageTopY + postH / 2, z), GOLD, Enum.Material.Metal, holder)
	solid("Foot", Vector3.new(0.7, 0.08, 0.5), CFrame.new(x, stageTopY + 0.04, z), GOLD, Enum.Material.Metal, holder)
	-- tilted 25 degrees: the top leans away from the hall so the face looks up at players standing at the counter
	local cf = CFrame.new(x, stageTopY + postH + 0.7, z) * CFrame.Angles(math.rad(25), 0, 0)
	solid("Frame", Vector3.new(w + 0.2, 1.6, 0.08), cf * CFrame.new(0, 0, 0.05), GOLD, Enum.Material.Metal, holder)
	local board = solid("Board", Vector3.new(w, 1.4, 0.08), cf, Color3.fromRGB(34, 20, 14), Enum.Material.SmoothPlastic, holder)
	local gui = make("SurfaceGui", {
		Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 60, LightInfluence = 0, ResetOnSpawn = false,
		MaxDistance = 120,
	}, board)
	local function line(text: string, y: number, h: number, color: Color3, font: Font, maxSize: number)
		local l = make("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.new(0.04, 0, y, 0), Size = UDim2.fromScale(0.92, h), Text = text, TextColor3 = color,
			FontFace = font, TextScaled = true,
		}, gui)
		make("UITextSizeConstraint", { MaxTextSize = maxSize }, l)
		return l
	end
	line(title, 0.06, 0.5, C.cream, Skin.FONT_TITLE, 40)
	return line(subtitle, 0.58, 0.36, subColor, Skin.FONT_NUMBER, 32)
end

-- ===== One piece on the platform =====

-- The look the server gives a colour-only skin on a shop piece (SkinService.drawPiece): trim bands, light, sparkles.
local function colourExtras(part: BasePart, look: any, extras: { any })
	if look.trim then
		for _, dy in { part.Size.Y / 2 - 0.2, -part.Size.Y / 2 + 0.2 } do
			local band = solid("Trim", Vector3.new(part.Size.X + 0.3, 0.4, part.Size.Z + 0.3), part.CFrame, look.trim, look.trimMaterial or Enum.Material.Metal, part.Parent :: Instance)
			table.insert(extras, { part = band, offset = CFrame.new(0, dy, 0) })
		end
	end
	if look.light then
		make("PointLight", { Name = "SkinLight", Color = look.light, Range = 9, Brightness = 0.8, Shadows = false }, part)
	end
	if look.sparkle then
		make("ParticleEmitter", {
			Name = "SkinSparkle", Color = ColorSequence.new(look.sparkle), LightEmission = 1, Rate = 3, Lifetime = NumberRange.new(1, 1.8),
			Speed = NumberRange.new(0.5, 1.2), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) }),
			Transparency = NumberSequence.new(0.2), SpreadAngle = Vector2.new(30, 30), Enabled = not reduceEffects(),
		}, part)
	end
end

-- The low riser a piece stands on (walnut with a glowing rarity-colour edge), its sparkle burst, and (Legendary and up) a
-- spotlight beam from above. The riser comes up out of the platform with its piece and goes back down with it.
local function riser(holder: Instance, x: number, kind: string, rarity: string): (Part, ParticleEmitter, Part)
	local color = UiTheme.rarityColor(rarity)
	local w, d = WIDTH[kind] + 0.8, math.min(DEPTH[kind] + 0.8, SHOW.StageSize.Z - 2)
	local p = solid("Riser", Vector3.new(w, RISER_H, d), CFrame.new(x, stageTopY - RISER_H / 2, SHOW.StageFloor.Z), Color3.fromRGB(70, 44, 28), Enum.Material.Wood, holder)
	local glow = solid("Glow", Vector3.new(w + 0.25, 0.14, d + 0.25), p.CFrame * CFrame.new(0, RISER_H / 2 - 0.12, 0), color, Enum.Material.Neon, holder)
	make("PointLight", { Color = color, Range = 8, Brightness = 0.9, Shadows = false }, p)
	local burst = make("ParticleEmitter", {
		Name = "Burst", Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(color, Color3.new(1, 1, 1)),
		LightEmission = 1, Rate = 0, Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(60, 60),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }), EmissionDirection = Enum.NormalId.Top,
	}, p)
	local index = Rarities[rarity] and Rarities[rarity].index or 0
	if index >= SPOTLIGHT_FROM and not reduceEffects() then
		local beamTop = 7.5 -- the beam comes down from about the height of the booth's lamps
		local top = make("Attachment", { Position = Vector3.new(0, beamTop, 0) }, p)
		local bottom = make("Attachment", { Position = Vector3.new(0, RISER_H / 2, 0) }, p)
		make("Beam", {
			Name = "Spotlight", Attachment0 = top, Attachment1 = bottom, Color = ColorSequence.new(color), LightEmission = 1, LightInfluence = 0,
			Width0 = 0.6, Width1 = math.min(w, 6), FaceCamera = true, Segments = 1,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0.85) }),
		}, p)
	end
	return p, burst, glow
end

local function newPiece(skinId: string, x: number): any?
	local skin = Skins.BY_ID[skinId]
	if skin == nil or BLOCK[skin.kind] == nil then
		return nil
	end
	local kind = skin.kind
	local size = BLOCK[kind]
	count += 1
	local holder = make("Model", { Name = "Piece_" .. skinId }, folder)
	local part = make("Part", {
		Size = size, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = true,
		TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth,
	}) :: Part
	local look = skin.look or {}
	part.Color = look.color or Color3.fromRGB(216, 185, 138)
	part.Material = look.material or Enum.Material.WoodPlanks
	part.Reflectance = look.reflectance or 0
	part:SetAttribute("Skin", skinId)
	if kind == "Cashier" then
		-- SkinModelController knows a cash counter by this shape (a Body inside a model named CashCounter)
		local counter = make("Model", { Name = "CashCounter" }, holder)
		part.Name = "Body"
		part.Parent = counter
	else
		part.Name = "Block"
		part:SetAttribute("PieceId", "Showroom" .. count)
		part:SetAttribute("PieceKind", kind)
		part.Parent = holder
	end
	local restY = stageTopY + RISER_H + size.Y / 2
	local sunkY = stageTopY - size.Y / 2 - 0.3
	local piece = {
		id = skinId, kind = kind, part = part, holder = holder, x = x, restY = restY, sunkY = sunkY, extras = {},
		born = os.clock(), dying = nil, phase = (count * 1.7) % (2 * math.pi),
	}
	part.CFrame = CFrame.new(x, sunkY, SHOW.StageFloor.Z) * CFrame.Angles(0, BASE_YAW[kind], 0)
	if not look.model then
		colourExtras(part, look, piece.extras)
	end
	piece.riser, piece.burst, piece.glow = riser(holder, x, kind, skin.rarity)
	if others.SkinModelController and others.SkinModelController.Track then
		others.SkinModelController.Track(part)
	end
	return piece
end

-- Nothing rare in stock: a "?" crate floats on the middle of the platform.
local function newMystery(): any
	count += 1
	local holder = make("Model", { Name = "Mystery" }, folder)
	local cube = solid("Crate", Vector3.new(2.6, 2.6, 2.6), CFrame.new(), Color3.fromRGB(255, 200, 58), Enum.Material.SmoothPlastic, holder)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		local s = make("SurfaceGui", { Face = face, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 50, LightInfluence = 0 }, cube)
		make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "?", TextScaled = true, FontFace = Skin.FONT_TITLE, TextColor3 = C.ink }, s)
	end
	local x = SHOW.StageFloor.X
	local piece = {
		id = "?", kind = "Mystery", part = cube, holder = holder, x = x, restY = stageTopY + RISER_H + 2.4, sunkY = stageTopY - 1.6, extras = {},
		born = os.clock(), dying = nil, phase = 0,
	}
	piece.riser, piece.burst, piece.glow = riser(holder, x, "Pedestal", "Common")
	return piece
end

-- ===== Which skins go on the platform =====

local function inStock(): { string }
	if RunService:IsStudio() then
		local test = workspace:GetAttribute("ShowroomTest")
		if type(test) == "string" and test ~= "" then
			local list = {}
			for id in string.gmatch(test, "[^,%s]+") do
				table.insert(list, id)
			end
			return list
		end
	end
	return Stock.roll(Stock.restockIndex(now()))
end

-- The rarest pieces that fit on the platform, laid out from left to right with the rarest in the middle.
local function choose(ids: { string }): { string }
	local minIndex = Rarities[SHOW.MinRarity] and Rarities[SHOW.MinRarity].index or 1
	local list = {}
	for _, id in ids do
		local s = Skins.BY_ID[id]
		local r = s and Rarities[s.rarity]
		if s and r and r.index >= minIndex and WIDTH[s.kind] then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a, b)
		local ra, rb = Rarities[Skins.BY_ID[a].rarity].index, Rarities[Skins.BY_ID[b].rarity].index
		return if ra ~= rb then ra > rb else a < b
	end)
	local kept, width = {}, 0
	for _, id in list do
		local w = WIDTH[Skins.BY_ID[id].kind] + (if #kept > 0 then GAP else 0)
		if #kept < SHOW.MaxPieces and width + w <= SHOW.StageSize.X - 1 then
			table.insert(kept, id)
			width += w
		end
	end
	if #kept == 3 then
		kept = { kept[2], kept[1], kept[3] }
	end
	return kept
end

local function refresh()
	local chosen = choose(inStock())
	local key = table.concat(chosen, ",")
	if key == shownKey then
		return
	end
	shownKey = key
	for _, p in pieces do
		p.dying = p.dying or os.clock()
	end
	(plaques :: Folder):ClearAllChildren()
	emptyLine = nil
	if #chosen == 0 then
		table.insert(pieces, newMystery())
		emptyLine = bandLabel(SHOW.StageFloor.X, bandWidth - 2, "NOTHING RARE RIGHT NOW", "", C.textDim)
	else
		-- spread the pieces evenly along the platform (equal space between them and at both ends)
		local used = 0
		for _, id in chosen do
			used += WIDTH[Skins.BY_ID[id].kind]
		end
		local free = SHOW.StageSize.X - 1 - used
		local gap = math.max(GAP, free / (#chosen + 1))
		local total = used + gap * (#chosen - 1)
		local x = SHOW.StageFloor.X - total / 2
		local centres = {}
		for _, id in chosen do
			local w = WIDTH[Skins.BY_ID[id].kind]
			table.insert(centres, x + w / 2)
			x += w + gap
		end
		for i, id in chosen do
			local skin = Skins.BY_ID[id]
			local p = newPiece(id, centres[i])
			if p then
				table.insert(pieces, p)
			end
			-- the label is centred under the piece and never reaches halfway to its neighbours
			local left = if i > 1 then (centres[i] - centres[i - 1]) / 2 else centres[i] - bandLeftX
			local right = if i < #chosen then (centres[i + 1] - centres[i]) / 2 else bandLeftX + bandWidth - centres[i]
			local width = math.min(2 * math.min(left, right) - 0.4, 12)
			bandLabel(centres[i], width, string.upper(skin.name or id), `{string.upper(skin.rarity)} · {UiTheme.formatCash(skin.price or 0)}`, UiTheme.rarityColor(skin.rarity))
		end
	end
	log("on show:", if key == "" then "(nothing rare: mystery crate)" else key)
end

-- ===== Moving: rise, sway, sink =====

local function backOut(t: number): number
	local s = 1.4
	t -= 1
	return t * t * ((s + 1) * t + s) + 1
end

local function update()
	local clock = os.clock()
	for i = #pieces, 1, -1 do
		local p = pieces[i]
		local y
		local lift -- how far the riser is out of the stage floor (0 = flush, 1 = up)
		if p.dying then
			local k = math.clamp((clock - p.dying) / SINK_SECONDS, 0, 1)
			y = p.restY + (p.sunkY - p.restY) * k * k
			lift = 1 - k
			if k >= 1 then
				p.holder:Destroy()
				table.remove(pieces, i)
				continue
			end
		else
			local k = math.clamp((clock - p.born) / RISE_SECONDS, 0, 1)
			y = p.sunkY + (p.restY - p.sunkY) * backOut(k)
			lift = math.clamp(k * 2.5, 0, 1)
			if k >= 1 and not p.risen then
				p.risen = true
				if not reduceEffects() then
					p.burst:Emit(40)
				end
			end
		end
		local yaw
		if p.kind == "Mystery" then
			yaw = clock * 0.9
			y += math.sin(clock * 1.6) * 0.25
		elseif p.kind == "Pedestal" then
			yaw = BASE_YAW.Pedestal + (clock / (SHOW.SwaySeconds * 1.5)) * 2 * math.pi + p.phase
		else
			local amp = math.rad((SHOW.SwayDegrees and SHOW.SwayDegrees[p.kind]) or 8)
			yaw = BASE_YAW[p.kind] + amp * math.sin(clock / SHOW.SwaySeconds * 2 * math.pi + p.phase)
		end
		local riserCf = CFrame.new(p.x, stageTopY - RISER_H / 2 + RISER_H * lift, SHOW.StageFloor.Z)
		if p.riser.CFrame ~= riserCf then
			p.riser.CFrame = riserCf
			p.glow.CFrame = riserCf * CFrame.new(0, RISER_H / 2 - 0.12, 0)
		end
		local cf = CFrame.new(p.x, y, SHOW.StageFloor.Z) * CFrame.Angles(0, yaw, 0)
		p.part.CFrame = cf
		for _, e in p.extras do
			e.part.CFrame = cf * e.offset
		end
	end
end

local function updateSign()
	-- the booth's own sign already counts down; the stage shows it only while nothing rare is on show
	if emptyLine == nil then
		return
	end
	local left = math.max(0, math.floor(Stock.secondsLeft(now())))
	emptyLine.Text = string.format("NEXT STOCK IN %d:%02d", left // 60, left % 60)
end

function SkinShowroomController.Init(controllers)
	others = controllers
end

function SkinShowroomController.Start()
	if SHOW == nil or SHOW.Enabled ~= true then
		log("off (Config.Stock.Showroom.Enabled)")
		return
	end
	local f = make("Folder", { Name = "SkinShowroom" }, workspace)
	folder = f
	buildStage(f)
	refresh()
	updateSign()
	if RunService:IsStudio() then
		workspace:GetAttributeChangedSignal("ShowroomTest"):Connect(refresh)
	end
	local acc, slow = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		slow += dt
		if acc >= UPDATE_EVERY then
			acc = 0
			update()
		end
		if slow >= 0.5 then
			slow = 0
			updateSign()
			refresh() -- a no-op until the restock number (or the Studio test list) changes
		end
	end)
	log("ready: stage behind the Skins Booth")
end

return SkinShowroomController
