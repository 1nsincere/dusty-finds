-- SkinShowroomController.luau (StarterPlayerScripts.Client.Controllers.SkinShowroomController)
-- Purpose: the live stock showroom in the Warehouse (Sean, 2026-12-05): the Rare-and-up skins that are in stock RIGHT NOW stand
-- behind the Skins Booth counter as the real models, with their real effects, so players see exactly what they would buy.
-- They stand on a 2-step oak display ranked by rarity: the commonest at the front, the rarest on the high back step. Every piece
-- spins on its own turntable, scaled so its whole turn fits its spot (a shelf would need a 12-stud circle at full size; the
-- area is only ~22 x 16). A brass plaque in front of each piece gives its name, rarity and price. At a restock the old pieces
-- sink into the steps and the new ones rise with a burst of sparkles (Legendary and up also get a spotlight beam). Nothing rare
-- in stock: a "?" crate turns on the top step and its plaque counts down to the next restock.
-- The display stands where the Warehouse's four tool-skin tables were (removed 2026-12-05); its size is Config.Stock.Showroom.
-- CLIENT ONLY: the stock is the same roll on every screen (Shared.Stock from the server clock), so nothing is sent or saved;
-- buying still happens at the counter (SkinService checks everything). Studio test: set the Workspace attribute
-- ShowroomTest = "SkinId,SkinId" to show those skins instead of the real stock (ignored in the live game).
-- Owner: Dev 3 (Sean). Depends on: Shared.Stock, Shared.Config (Stock.Showroom, Skins, Rarities, UiSkin), UiTheme, ClientState
-- (settings.reduceEffects), SkinModelController.Track (draws model skins with their light, aura and motifs, fitted to the block).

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

-- The same block sizes as the shop pieces (Plot Shelves / ExhibitSlots parts, ShopProps.CashCounter.Body). SkinModelController
-- fits a model skin to its block's height, so a smaller block draws the same skin smaller.
local BLOCK = {
	Shelf = Vector3.new(4.2, 4.2, 11.2),
	Pedestal = Vector3.new(2.8, 4.2, 2.8),
	Cashier = Vector3.new(8.04, 3.13, 2.51),
}
-- The turn that makes each kind face the hall (-Z), matching SkinModelController's FRAME: a shelf's room side is the part's +X.
local BASE_YAW = { Shelf = math.rad(90), Pedestal = 0, Cashier = 0 }
local RISE_SECONDS = 1.3
local SINK_SECONDS = 0.8
local UPDATE_EVERY = 1 / 30
local SPOTLIGHT_FROM = 5 -- Rarities index: Legendary and up get the spotlight beam
local OAK = Color3.fromRGB(181, 138, 87) -- the market's stall oak
local OAK_DARK = Color3.fromRGB(110, 74, 44)
local GOLD = Color3.fromRGB(214, 170, 72)
local RISER_H = 0.4
local PLAQUE_ROOM = 1.2 -- depth kept free at the front of each step for the plaques

local folder: Folder? = nil
local plaques: Folder? = nil
local rows: { { z: number, topY: number } } = {} -- front to back
local spinRoom = 6 -- diameter of each turntable (and of the circle every piece's turn must fit in)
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

-- How much a piece is shrunk so its whole turn (its footprint's diagonal) fits the turntable; never enlarged.
local function scaleFor(kind: string): number
	local b = BLOCK[kind]
	return math.min(1, (spinRoom - 0.2) / math.sqrt(b.X * b.X + b.Z * b.Z))
end

-- ===== The display: oak steps rising to the back =====

local function buildStage(parent: Instance)
	local depth = SHOW.TierDepth
	local tiers = #SHOW.TierHeights
	local front = SHOW.Center.Z - tiers * depth / 2
	local floorY = SHOW.Center.Y
	spinRoom = math.min(SHOW.Width / SHOW.PerRow, depth - PLAQUE_ROOM)
	local stage = make("Model", { Name = "Steps" }, parent)
	for t, h in SHOW.TierHeights do
		local z = front + (t - 0.5) * depth
		local topY = floorY + h
		solid("Step", Vector3.new(SHOW.Width, h - 0.2, depth), CFrame.new(SHOW.Center.X, floorY + (h - 0.2) / 2, z), OAK_DARK, Enum.Material.Wood, stage, true)
		solid("Tread", Vector3.new(SHOW.Width + 0.2, 0.2, depth + 0.1), CFrame.new(SHOW.Center.X, topY - 0.1, z), OAK, Enum.Material.WoodPlanks, stage, true)
		solid("Nosing", Vector3.new(SHOW.Width + 0.3, 0.14, 0.14), CFrame.new(SHOW.Center.X, topY - 0.02, z - depth / 2 - 0.05), GOLD, Enum.Material.Metal, stage)
		for _, sx in { -1, 1 } do
			solid("Side", Vector3.new(0.14, 0.14, depth + 0.1), CFrame.new(SHOW.Center.X + sx * (SHOW.Width / 2 + 0.1), topY - 0.02, z), GOLD, Enum.Material.Metal, stage)
		end
		-- one soft light per step (not one per piece)
		local lamp = solid("Lamp", Vector3.new(0.2, 0.2, 0.2), CFrame.new(SHOW.Center.X, topY + 5, z - 1), GOLD, Enum.Material.Metal, stage)
		lamp.Transparency = 1
		make("PointLight", { Range = 13, Brightness = 0.6, Color = Color3.fromRGB(255, 226, 170), Shadows = false }, lamp)
		table.insert(rows, { z = z, topY = topY })
	end
	solid("Plinth", Vector3.new(SHOW.Width + 0.3, 0.16, tiers * depth + 0.3), CFrame.new(SHOW.Center.X, floorY + 0.08, SHOW.Center.Z), Color3.fromRGB(44, 44, 46), Enum.Material.Metal, stage)
	plaques = make("Folder", { Name = "Plaques" }, parent)
end

-- A museum plaque on a short brass post at the front of a step, tilted back toward the hall: name, then rarity and price.
-- Returns the second line (the empty state counts down on it).
local function plaque(x: number, row: any, width: number, title: string, subtitle: string, subColor: Color3): TextLabel
	local w = math.clamp(width, 3, 5.4)
	local z = row.z - SHOW.TierDepth / 2 + 0.55
	local holder = make("Model", { Name = "Plaque" }, plaques)
	solid("Post", Vector3.new(0.14, 0.5, 0.14), CFrame.new(x, row.topY + 0.25, z + 0.1), GOLD, Enum.Material.Metal, holder)
	local cf = CFrame.new(x, row.topY + 0.8, z) * CFrame.Angles(math.rad(30), 0, 0)
	solid("Frame", Vector3.new(w + 0.18, 1.35, 0.08), cf * CFrame.new(0, 0, 0.05), GOLD, Enum.Material.Metal, holder)
	local board = solid("Board", Vector3.new(w, 1.17, 0.08), cf, Color3.fromRGB(34, 20, 14), Enum.Material.SmoothPlastic, holder)
	local gui = make("SurfaceGui", {
		Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 60, LightInfluence = 0,
		ResetOnSpawn = false, MaxDistance = 120,
	}, board)
	local function line(text: string, y: number, h: number, color: Color3, font: Font, maxSize: number): TextLabel
		local l = make("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromScale(0.04, y), Size = UDim2.fromScale(0.92, h), Text = text, TextColor3 = color,
			FontFace = font, TextScaled = true,
		}, gui)
		make("UITextSizeConstraint", { MaxTextSize = maxSize }, l)
		return l
	end
	line(title, 0.07, 0.48, C.cream, Skin.FONT_TITLE, 34)
	return line(subtitle, 0.58, 0.36, subColor, Skin.FONT_NUMBER, 28)
end

-- ===== One piece =====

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

local CYL = CFrame.Angles(0, 0, math.rad(90)) -- a Cylinder part's round faces are its X ends: stand it on one

-- The round walnut turntable a piece spins on, with a glowing rarity-colour rim, its sparkle burst, and (Legendary and up) a
-- spotlight beam from above. It comes up out of the step with its piece and goes back down with it.
local function turntable(holder: Instance, x: number, z: number, topY: number, rarity: string): (Part, ParticleEmitter, Part)
	local color = UiTheme.rarityColor(rarity)
	local d = spinRoom
	local p = make("Part", {
		Name = "Turntable", Shape = Enum.PartType.Cylinder, Size = Vector3.new(RISER_H, d - 0.2, d - 0.2), CFrame = CFrame.new(x, topY - RISER_H / 2, z) * CYL,
		Color = Color3.fromRGB(70, 44, 28), Material = Enum.Material.Wood, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
	}, holder) :: Part
	local glow = make("Part", {
		Name = "Glow", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, d + 0.1, d + 0.1), CFrame = CFrame.new(x, topY + 0.06, z) * CYL,
		Color = color, Material = Enum.Material.Neon, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
	}, holder) :: Part
	make("PointLight", { Color = color, Range = 8, Brightness = 0.9, Shadows = false }, p)
	local burst = make("ParticleEmitter", {
		Name = "Burst", Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(color, Color3.new(1, 1, 1)),
		LightEmission = 1, Rate = 0, Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(60, 60),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }), EmissionDirection = Enum.NormalId.Right,
	}, p)
	local index = Rarities[rarity] and Rarities[rarity].index or 0
	if index >= SPOTLIGHT_FROM and not reduceEffects() then
		-- the turntable is stood on its side (CYL), so "up" in its own frame is +X
		local top = make("Attachment", { Position = Vector3.new(7.5, 0, 0) }, p)
		local bottom = make("Attachment", { Position = Vector3.new(RISER_H / 2, 0, 0) }, p)
		make("Beam", {
			Name = "Spotlight", Attachment0 = top, Attachment1 = bottom, Color = ColorSequence.new(color), LightEmission = 1, LightInfluence = 0,
			Width0 = 0.6, Width1 = d - 0.6, FaceCamera = true, Segments = 1,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0.85) }),
		}, p)
	end
	return p, burst, glow
end

local function newPiece(skinId: string, x: number, row: any): any?
	local skin = Skins.BY_ID[skinId]
	if skin == nil or BLOCK[skin.kind] == nil then
		return nil
	end
	local kind = skin.kind
	local size = BLOCK[kind] * scaleFor(kind)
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
	local z = row.z + PLAQUE_ROOM / 2
	local piece = {
		id = skinId, kind = kind, part = part, holder = holder, x = x, z = z, topY = row.topY,
		restY = row.topY + RISER_H + size.Y / 2, sunkY = row.topY - size.Y / 2 - 0.3, extras = {},
		born = os.clock(), dying = nil, phase = (count * 1.7) % (2 * math.pi),
	}
	part.CFrame = CFrame.new(x, piece.sunkY, z) * CFrame.Angles(0, BASE_YAW[kind], 0)
	if not look.model then
		colourExtras(part, look, piece.extras)
	end
	piece.riser, piece.burst, piece.glow = turntable(holder, x, z, row.topY, skin.rarity)
	if others.SkinModelController and others.SkinModelController.Track then
		others.SkinModelController.Track(part)
	end
	return piece
end

-- Nothing rare in stock: a "?" crate turns on the middle of the top step.
local function newMystery(row: any): any
	count += 1
	local holder = make("Model", { Name = "Mystery" }, folder)
	local cube = solid("Crate", Vector3.new(2.6, 2.6, 2.6), CFrame.new(), Color3.fromRGB(255, 200, 58), Enum.Material.SmoothPlastic, holder)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		local s = make("SurfaceGui", { Face = face, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 50, LightInfluence = 0 }, cube)
		make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "?", TextScaled = true, FontFace = Skin.FONT_TITLE, TextColor3 = C.ink }, s)
	end
	local x, z = SHOW.Center.X, row.z + PLAQUE_ROOM / 2
	local piece = {
		id = "?", kind = "Mystery", part = cube, holder = holder, x = x, z = z, topY = row.topY,
		restY = row.topY + RISER_H + 2.4, sunkY = row.topY - 1.6, extras = {}, born = os.clock(), dying = nil, phase = 0,
	}
	piece.riser, piece.burst, piece.glow = turntable(holder, x, z, row.topY, "Common")
	return piece
end

-- ===== Which skins go on the display, and where =====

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

local function rarityIndex(id: string): number
	return Rarities[Skins.BY_ID[id].rarity].index
end

-- The Rare-and-up skins, commonest first; if there are more than fit, the commonest are left out.
local function choose(ids: { string }): { string }
	local minIndex = Rarities[SHOW.MinRarity] and Rarities[SHOW.MinRarity].index or 1
	local list = {}
	for _, id in ids do
		local s = Skins.BY_ID[id]
		local r = s and Rarities[s.rarity]
		if s and r and r.index >= minIndex and BLOCK[s.kind] and not table.find(list, id) then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a, b)
		local ra, rb = rarityIndex(a), rarityIndex(b)
		return if ra ~= rb then ra < rb else a < b
	end)
	local max = math.min(SHOW.MaxPieces, SHOW.PerRow * #rows)
	while #list > max do
		table.remove(list, 1)
	end
	return list
end

-- Split the ranked list over the steps: the rarest half (rounded up) on the back step, the rest in front.
local function placeRows(list: { string }): { { string } }
	local out = {}
	for _ = 1, #rows do
		table.insert(out, {})
	end
	local n = #list
	local back = math.min(SHOW.PerRow, math.ceil(n / #rows))
	local i = n
	for r = #rows, 1, -1 do
		local take = if r == #rows then back else math.min(SHOW.PerRow, i)
		local start = i - take + 1
		for k = math.max(1, start), i do
			table.insert(out[r], list[k])
		end
		i = start - 1
		if i < 1 then
			break
		end
	end
	return out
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
		local top = rows[#rows]
		table.insert(pieces, newMystery(top))
		emptyLine = plaque(SHOW.Center.X, top, 6, "NOTHING RARE RIGHT NOW", "", C.textDim)
	else
		for r, ids in placeRows(chosen) do
			local row = rows[r]
			local slot = SHOW.Width / math.max(1, #ids)
			for i, id in ids do
				-- commonest on the left as seen from the hall (looking +Z, world +X is the viewer's left)
				local x = SHOW.Center.X + SHOW.Width / 2 - (i - 0.5) * slot
				local skin = Skins.BY_ID[id]
				local p = newPiece(id, x, row)
				if p then
					table.insert(pieces, p)
				end
				plaque(x, row, math.min(slot, SHOW.Width / SHOW.PerRow) - 0.6, string.upper(skin.name or id),
					`{string.upper(skin.rarity)} · {UiTheme.formatCash(skin.price or 0)}`, UiTheme.rarityColor(skin.rarity))
			end
		end
	end
	log("on show:", if key == "" then "(nothing rare: mystery crate)" else key)
end

-- ===== Moving: rise, spin, sink =====

local function backOut(t: number): number
	local s = 1.4
	t -= 1
	return t * t * ((s + 1) * t + s) + 1
end

local function update()
	local clock = os.clock()
	local spin = 2 * math.pi / (SHOW.SpinSeconds or 14)
	for i = #pieces, 1, -1 do
		local p = pieces[i]
		local y
		local lift -- how far the turntable is out of the step (0 = flush, 1 = up)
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
		local yaw = (BASE_YAW[p.kind] or 0) + clock * spin + p.phase
		if p.kind == "Mystery" then
			y += math.sin(clock * 1.6) * 0.25
		end
		local riserY = p.topY - RISER_H / 2 + RISER_H * lift
		if p.lastLift ~= lift then
			p.lastLift = lift
			p.riser.CFrame = CFrame.new(p.x, riserY, p.z) * CYL
			p.glow.CFrame = CFrame.new(p.x, riserY + RISER_H / 2 - 0.08, p.z) * CYL
		end
		local cf = CFrame.new(p.x, y, p.z) * CFrame.Angles(0, yaw, 0)
		p.part.CFrame = cf
		for _, e in p.extras do
			e.part.CFrame = cf * e.offset
		end
	end
end

local function updateSign()
	-- the booth's own sign already counts down; the display shows it only while nothing rare is on show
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
	log(`ready: {#rows} steps behind the Skins Booth, turntables {string.format("%.1f", spinRoom)} studs`)
end

return SkinShowroomController
