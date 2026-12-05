-- SkinShowroomController.luau (StarterPlayerScripts.Client.Controllers.SkinShowroomController)
-- Purpose: the live stock showroom in the Warehouse (Sean, 2026-12-05): the Rare-and-up skins that are in stock RIGHT NOW stand
-- on a display stage behind the Skins Booth counter as the real models, with their real effects, so players see exactly what
-- they would buy. The stage's front band names each piece with its rarity and price, right under it. At a restock the old pieces
-- sink into the stage and the new ones rise with a burst of sparkles (Legendary and up also get a spotlight beam). Nothing rare
-- in stock: a "?" crate turns on the stage and the band counts down to the next restock.
-- The stage covers the four tool-skin tables baked into the Warehouse mesh (Config.Stock.Showroom), so they look replaced.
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
local WIDTH = { Shelf = 11.2, Pedestal = 2.8, Cashier = 8.04 } -- along the stage, facing the hall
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
local bandGui: SurfaceGui? = nil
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

-- ===== The stage =====

local VELVET = Color3.fromRGB(158, 26, 38) -- side curtains, valance, front skirt
local VELVET_DARK = Color3.fromRGB(116, 16, 28)
local BACKDROP = Color3.fromRGB(64, 14, 30) -- the back curtain is darker so the pieces stand out against it
local BACKDROP_DARK = Color3.fromRGB(46, 9, 21)
local GOLD = Color3.fromRGB(214, 170, 72)
local PLANKS = Color3.fromRGB(176, 120, 66)
local RISER_H = 0.5

-- A curtain: vertical folds of alternating shade, each pushed slightly forward / back so it reads as cloth from any angle.
local function pleats(name: string, x0: number, x1: number, y0: number, y1: number, z: number, light: Color3, dark: Color3, parent: Instance)
	local n = math.max(1, math.floor((x1 - x0) / 1.2 + 0.5))
	local w = (x1 - x0) / n
	for i = 0, n - 1 do
		local even = i % 2 == 0
		solid(name, Vector3.new(w + 0.05, y1 - y0, 0.3), CFrame.new(x0 + w * (i + 0.5), (y0 + y1) / 2, z + (if even then -0.08 else 0.08)),
			if even then light else dark, Enum.Material.Fabric, parent)
	end
end

local function buildStage(parent: Instance)
	local floor = SHOW.StageFloor
	local size = SHOW.StageSize
	local top = SHOW.CurtainTopY or 18.6
	local slab = 0.4
	local bodyH = size.Y - slab
	local front = floor.Z - size.Z / 2
	local back = floor.Z + size.Z / 2
	local left, right = floor.X - size.X / 2, floor.X + size.X / 2
	stageTopY = floor.Y + size.Y
	local stage = make("Model", { Name = "Stage" }, parent)

	-- the platform: a dark body you can't walk through, a plank stage floor with a gold lip along the front
	solid("Body", Vector3.new(size.X, bodyH, size.Z), CFrame.new(floor.X, floor.Y + bodyH / 2, floor.Z), Color3.fromRGB(52, 32, 22), Enum.Material.Wood, stage, true)
	solid("Floor", Vector3.new(size.X + 0.4, slab, size.Z + 0.4), CFrame.new(floor.X, stageTopY - slab / 2, floor.Z), PLANKS, Enum.Material.WoodPlanks, stage, true)
	solid("Lip", Vector3.new(size.X + 0.6, 0.3, 0.3), CFrame.new(floor.X, stageTopY - 0.1, front - 0.2), GOLD, Enum.Material.Metal, stage)

	-- the label band at the top of the front (each piece's name and price under it), framed in gold
	bandWidth = size.X - 1
	bandLeftX = floor.X - bandWidth / 2
	local bandY = stageTopY - slab - 0.95
	local band = solid("Sign", Vector3.new(bandWidth, 1.7, 0.1), CFrame.new(floor.X, bandY, front - 0.25), Color3.fromRGB(34, 20, 14), Enum.Material.SmoothPlastic, stage)
	solid("SignTrim", Vector3.new(bandWidth + 0.3, 0.14, 0.14), CFrame.new(floor.X, bandY - 0.92, front - 0.28), GOLD, Enum.Material.Metal, stage)
	bandGui = make("SurfaceGui", {
		Name = "SignGui", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 40,
		LightInfluence = 0, ResetOnSpawn = false,
	}, band)

	-- the velvet skirt below the band, down to the floor, and a gold kick strip
	pleats("Skirt", left, right, floor.Y + 0.3, bandY - 0.99, front - 0.12, VELVET, VELVET_DARK, stage)
	solid("Kick", Vector3.new(size.X + 0.3, 0.3, 0.4), CFrame.new(floor.X, floor.Y + 0.15, front - 0.15), GOLD, Enum.Material.Metal, stage)

	-- footlights along the front edge: warm bulbs behind a low brass shield (only three of them actually light)
	local lights = math.floor(size.X / 2.6)
	for i = 1, lights do
		local x = left + (i - 0.5) * size.X / lights
		local bulb = make("Part", {
			Name = "Footlight", Shape = Enum.PartType.Ball, Size = Vector3.new(0.45, 0.45, 0.45), CFrame = CFrame.new(x, stageTopY + 0.2, front + 0.45),
			Color = Color3.fromRGB(255, 226, 150), Material = Enum.Material.Neon, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		}, stage)
		if i == 1 or i == lights or i == (lights + 1) // 2 then
			make("PointLight", { Color = Color3.fromRGB(255, 214, 150), Range = 7, Brightness = 0.7, Shadows = false }, bulb)
		end
	end
	solid("Shield", Vector3.new(size.X, 0.35, 0.12), CFrame.new(floor.X, stageTopY + 0.17, front + 0.12), Color3.fromRGB(150, 112, 48), Enum.Material.Metal, stage)

	-- the backdrop: a dark velvet curtain along the back edge, stage floor to the valance
	pleats("Backdrop", left, right, stageTopY, top, back - 0.3, BACKDROP, BACKDROP_DARK, stage)

	-- the side curtains, gathered at about a third of their height with a gold tie-back
	local curtainW = 2.4
	for _, side in { -1, 1 } do
		local outer = if side < 0 then left else right
		local inner = outer - side * curtainW
		local x0, x1 = math.min(outer, inner), math.max(outer, inner)
		pleats("Curtain", x0, x1, stageTopY, top, front + 0.35, VELVET, VELVET_DARK, stage)
		solid("TieBack", Vector3.new(curtainW + 0.2, 0.3, 0.5), CFrame.new((x0 + x1) / 2, stageTopY + (top - stageTopY) * 0.35, front + 0.3), GOLD, Enum.Material.Metal, stage)
	end

	-- the valance across the top: a velvet pelmet, a row of scalloped swags below it and a gold fringe, with the title in gold
	local valanceH = 1.3
	local valance = solid("Valance", Vector3.new(size.X + 0.4, valanceH, 0.4), CFrame.new(floor.X, top - valanceH / 2, front + 0.3), VELVET, Enum.Material.Fabric, stage)
	solid("ValanceTrim", Vector3.new(size.X + 0.5, 0.16, 0.5), CFrame.new(floor.X, top - 0.08, front + 0.3), GOLD, Enum.Material.Metal, stage)
	local swags = math.floor(size.X / 2.6)
	local swagW = (size.X + 0.4) / swags
	for i = 0, swags - 1 do
		local x = left - 0.2 + swagW * (i + 0.5)
		-- a cylinder lying along Z, its centre on the valance's bottom edge: only the lower half shows, a velvet scallop
		make("Part", {
			Name = "Swag", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.36, swagW, swagW),
			CFrame = CFrame.new(x, top - valanceH, front + 0.3) * CFrame.Angles(0, math.rad(90), 0),
			Color = VELVET_DARK, Material = Enum.Material.Fabric, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		}, stage)
		solid("Tassel", Vector3.new(0.18, 0.5, 0.18), CFrame.new(x + swagW / 2, top - valanceH - 0.2, front + 0.12), GOLD, Enum.Material.Metal, stage)
	end
	local title = make("SurfaceGui", {
		Name = "TitleGui", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 40,
		LightInfluence = 0, ResetOnSpawn = false,
	}, valance)
	local titleLabel = make("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.5, 0.7),
		Text = "★ RARE STOCK ON STAGE ★", TextColor3 = C.gold, FontFace = Skin.FONT_TITLE, TextScaled = true,
	}, title)
	make("UITextSizeConstraint", { MaxTextSize = 38 }, titleLabel)
	make("UIStroke", { Color = Color3.fromRGB(60, 10, 18), Thickness = 2 }, titleLabel)
end

-- One label on the band, centred under world x, `width` studs wide.
local function bandLabel(x: number, width: number, title: string, subtitle: string, subColor: Color3): TextLabel
	local gui = bandGui :: SurfaceGui
	local frame = make("Frame", {
		Name = "Label", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0),
		-- seen from the hall, the Front face's left edge is world +X, so the band runs right-to-left in world X
		Position = UDim2.fromScale(1 - (x - bandLeftX) / bandWidth, 0),
		Size = UDim2.new(width / bandWidth, 0, 1, 0),
	}, gui)
	local function line(text: string, y: number, h: number, color: Color3, font: Font, maxSize: number)
		local l = make("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, h), Text = text, TextColor3 = color,
			FontFace = font, TextScaled = true,
		}, frame)
		make("UITextSizeConstraint", { MaxTextSize = maxSize }, l)
		return l
	end
	line(title, 0.06, 0.5, C.cream, Skin.FONT_TITLE, 30)
	return line(subtitle, 0.56, 0.4, subColor, Skin.FONT_NUMBER, 24)
end

-- ===== One piece on the stage =====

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
-- spotlight beam from the valance. The riser comes up out of the stage floor with its piece and goes back down with it.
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
		local beamTop = (SHOW.CurtainTopY or 18.6) - 1.4 - stageTopY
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

-- Nothing rare in stock: a "?" crate floats on the middle of the stage.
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

-- ===== Which skins go on the stage =====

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

-- The rarest pieces that fit on the stage, laid out from left to right with the rarest in the middle.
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
	for _, old in (bandGui :: SurfaceGui):GetChildren() do
		old:Destroy()
	end
	emptyLine = nil
	if #chosen == 0 then
		table.insert(pieces, newMystery())
		emptyLine = bandLabel(SHOW.StageFloor.X, bandWidth - 2, "NOTHING RARE RIGHT NOW", "", C.textDim)
	else
		-- spread the pieces evenly along the stage (equal space between them and at both ends)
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
