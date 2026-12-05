-- PremiumFx.luau (StarterPlayerScripts.Client.PremiumFx)
-- Purpose: the always-on effects that put RELIC and MYTHIC skins (look.premium) clearly above Legendary, even on an empty
-- shelf (Sean, 2026-12-05: "legendary is way more better than those 2 rarity"). Calmer than the Secret tier (SecretFx).
--   runic  (Relic):  a circle of glowing runes on the floor, turning slowly and lighting up one after another; violet light
--                    rising from the standing stones; rune motes drifting up
--   cosmic (Mythic): a slowly turning galaxy on the floor under the piece; a shooting star now and then; twinkling stars
--   sakura (Mythic): petals drifting down over the piece; a blossom-strewn pink glow on the floor; two floating lanterns
-- Every Relic / Mythic piece also gets a floor glow pool and light in its tier colour (Legendary has neither).
-- Everything sits INSIDE the skin model, so SkinModelController's setFx (nearest pieces only, Reduce effects) switches it
-- like the other skin effects: moving parts are named OrbitStar, and Step only moves models whose FxOn attribute is true.
-- Textures: reuses SecretFx.TEX (our own art, already uploaded) and the sakura petal. Purely visual, no remotes.
-- Owner: Dev 3 (Sean). Depends on: SecretFx (TEX ids). Called by SkinModelController.renderNow.

local RunService = game:GetService("RunService")

local SecretFx = require(script.Parent:WaitForChild("SecretFx"))

local PremiumFx = {}

local TEX = SecretFx.TEX
local PETAL = "rbxassetid://92667698474654" -- the sakura petal (same as SkinModelController / DisplayController)

local KINDS = {
	runic = { glow = Color3.fromRGB(160, 120, 255), deep = Color3.fromRGB(90, 40, 200) },
	cosmic = { glow = Color3.fromRGB(190, 150, 255), deep = Color3.fromRGB(60, 150, 230) },
	sakura = { glow = Color3.fromRGB(255, 160, 205), deep = Color3.fromRGB(230, 90, 160) },
}

type Mover = { part: BasePart, fn: (CFrame, number) -> CFrame, still: boolean? } -- still: placed only when the piece moves
type Fx = {
	model: Model,
	kind: string,
	size: Vector3, -- the block in the model's frame (X = length, Y = height, Z = depth)
	seed: number,
	movers: { Mover },
	runes: { BasePart }?,
	pad: SurfaceGui?,
	spin: { GuiObject },
	grad: UIGradient?,
	beams: { { a0: Attachment, a1: Attachment, x: number, z: number } },
	star: BasePart?,
	lastBase: CFrame?,
	lastGlow: number,
}

local active: { [Model]: Fx } = {}
local stepping = false

local function invisiblePart(name: string, size: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function glowPart(name: string, shape: Enum.PartType, size: Vector3, colour: Color3, parent: Instance): Part
	local p = invisiblePart(name, size, parent)
	p.Shape = shape
	p.Material = Enum.Material.Neon
	p.Color = colour
	p.Transparency = 0
	return p
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function seq(...: number): NumberSequence
	local v = { ... }
	local kps = {}
	for i = 1, #v, 2 do
		table.insert(kps, NumberSequenceKeypoint.new(v[i], v[i + 1]))
	end
	return NumberSequence.new(kps)
end

local function light(parent: Instance, colour: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Name = "PremiumLight"
	l.Color = colour
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	return l
end

-- the tier's floor glow: a soft round pool under the piece (corona image), plus extra layers per set
local function floorPad(fx: Fx, root: Instance, w: number, d: number, colour: Color3): (Frame)
	local pad = invisiblePart("PremiumFloor", Vector3.new(w, 0.05, d), root)
	table.insert(fx.movers, { part = pad, fn = function(base: CFrame)
		return base * CFrame.new(0, 0.07, 0)
	end })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.Brightness = 1.2
	gui.CanvasSize = Vector2.new(512, math.floor(512 * d / w))
	gui.Adornee = pad
	gui.Enabled = false
	gui.Parent = pad
	local holder = Instance.new("Frame")
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.ClipsDescendants = true
	holder.Parent = gui
	local pool = Instance.new("ImageLabel")
	pool.BackgroundTransparency = 1
	pool.Image = TEX.corona
	pool.ImageColor3 = colour
	pool.ImageTransparency = 0.45
	pool.Size = UDim2.fromScale(1, 1)
	pool.Parent = holder
	fx.pad = gui
	return holder
end

-- ===== Runic Antique (Relic) =====
local function buildRunic(fx: Fx, root: Folder)
	local c = KINDS.runic
	local sx, sy, sz = fx.size.X, fx.size.Y, fx.size.Z
	floorPad(fx, root, sx + 3, sz + 3, c.glow)
	-- the rune circle: flat glowing glyphs on an oval round the base, lighting up one after another (they stand still:
	-- 18 runes x 2 parts per shelf, moved every frame in a full Runic shop, was ~900 parts a frame)
	local n = if sx > 6 then 18 else 10
	local rx, rz = sx / 2 + 0.75, sz / 2 + 0.75
	local runes = {}
	for i = 1, n do
		local glyph = glowPart("OrbitStar", Enum.PartType.Block, Vector3.new(0.62, 0.04, 0.16), c.glow, root)
		local bar = glowPart("OrbitStar", Enum.PartType.Block, Vector3.new(0.14, 0.04, 0.5), c.glow, root)
		local th0 = (i - 1) / n * math.pi * 2
		for k, part in { glyph, bar } do
			table.insert(fx.movers, { still = true, part = part, fn = function(base: CFrame)
				return base * CFrame.new(math.cos(th0) * rx, 0.1, math.sin(th0) * rz) * CFrame.Angles(0, -th0, 0)
					* CFrame.new(if k == 2 then 0.12 else 0, 0, 0)
			end })
			table.insert(runes, part)
		end
	end
	fx.runes = runes
	-- violet light rising from the standing stones (shelf / cashier: both ends; pedestal: the gate behind the item)
	-- the stones stand on the back half (the model's +Z): shelf gate at 0.32 of the depth, cashier stones 0.22, pedestal gate 0.4
	local back = sz * (if fx.kind == "Shelf" then 0.32 elseif fx.kind == "Cashier" then 0.22 else 0.4)
	local ends = if fx.kind == "Pedestal" then { { 0, back } } else { { -(sx / 2 - 0.33), back }, { sx / 2 - 0.33, back } }
	local carrier = invisiblePart("BeamCarrier", Vector3.one * 0.2, root)
	table.insert(fx.movers, { part = carrier, fn = function(base: CFrame)
		return base
	end })
	for i, e in ends do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent = carrier
		a1.Parent = carrier
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a0, a1
		b.Texture = TEX.ray
		b.TextureMode = Enum.TextureMode.Stretch
		b.Width0, b.Width1 = 0.9, 1.6
		b.FaceCamera = true
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = 1
		b.Color = ColorSequence.new(c.glow, c.deep)
		b.Transparency = seq(0, 0.35, 0.6, 0.7, 1, 1)
		b.Parent = carrier
		table.insert(fx.beams, { a0 = a0, a1 = a1, x = e[1], z = e[2] })
	end
	-- rune motes drifting up off the piece
	local box = invisiblePart("PremiumVolume", Vector3.new(sx, 0.3, sz), root)
	table.insert(fx.movers, { part = box, fn = function(base: CFrame)
		return base * CFrame.new(0, sy, 0)
	end })
	emitter(box, {
		Texture = TEX.glint, Rate = 2 + sx * 0.4, Lifetime = NumberRange.new(2.2, 3.2), Speed = NumberRange.new(0.5, 0.9),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(15, 15), LightEmission = 1, Size = seq(0, 0, 0.3, 0.32, 1, 0),
		Color = ColorSequence.new(c.glow, Color3.fromRGB(230, 220, 255)), Transparency = seq(0, 0.1, 0.8, 0.3, 1, 1),
		Rotation = NumberRange.new(0, 90), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	light(box, c.glow, math.max(9, sx * 0.85), 0.85)
end

-- ===== Cosmic Harmony (Mythic) =====
local function buildCosmic(fx: Fx, root: Folder)
	local c = KINDS.cosmic
	local sx, sy, sz = fx.size.X, fx.size.Y, fx.size.Z
	local holder = floorPad(fx, root, sx + 3.4, sz + 3.4, c.glow)
	-- the galaxy: a slowly turning swirl of colour (a shifting gradient on the light pool) with a field of stars over it
	local swirl = Instance.new("ImageLabel")
	swirl.BackgroundTransparency = 1
	swirl.Image = TEX.sunburst
	swirl.ImageTransparency = 0.55
	swirl.Size = UDim2.fromScale(1.4, 1.4)
	swirl.Position = UDim2.fromScale(-0.2, -0.2)
	swirl.Parent = holder
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(176, 71, 159)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(110, 70, 200)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(50, 160, 210)),
	})
	grad.Parent = swirl
	local stars = Instance.new("ImageLabel")
	stars.BackgroundTransparency = 1
	stars.Image = TEX.glint
	stars.ImageColor3 = Color3.fromRGB(255, 242, 204)
	stars.ImageTransparency = 0.2
	stars.ScaleType = Enum.ScaleType.Tile
	stars.TileSize = UDim2.fromOffset(46, 46)
	stars.Size = UDim2.fromScale(1.6, 1.6)
	stars.Position = UDim2.fromScale(-0.3, -0.3)
	stars.Parent = holder
	local mask = Instance.new("UIGradient") -- fade the star field out toward the edges of the pool
	mask.Transparency = seq(0, 1, 0.3, 0.3, 0.5, 0, 0.7, 0.3, 1, 1)
	mask.Parent = stars
	fx.spin = { swirl, stars }
	fx.grad = grad
	-- a shooting star crossing above the piece every few seconds
	local star = glowPart("OrbitStar", Enum.PartType.Ball, Vector3.one * 0.22, Color3.fromRGB(255, 246, 220), root)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.08, 0), Vector3.new(0, -0.08, 0)
	a0.Parent, a1.Parent = star, star
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 0.45
	trail.LightEmission = 1
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 246, 220), c.glow)
	trail.Transparency = seq(0, 0, 1, 1)
	trail.WidthScale = seq(0, 1, 1, 0)
	trail.Parent = star
	local period = 5 + (fx.seed % 3)
	table.insert(fx.movers, { part = star, fn = function(base: CFrame, t: number)
		local p = (t % period) / 1.1 -- crosses in 1.1 s, then waits below the floor (hidden in the base) till the next one
		if p > 1 then
			return base * CFrame.new(0, -2, 0)
		end
		local dir = if math.floor(t / period) % 2 == 0 then 1 else -1
		local x = dir * (-sx / 2 - 1 + (sx + 2) * p)
		return base * CFrame.new(x, sy + 2.6 - 1.3 * p, -sz * 0.2)
	end })
	-- twinkling stars round the piece
	local box = invisiblePart("PremiumVolume", Vector3.new(sx + 0.6, sy + 1.6, sz + 0.6), root)
	table.insert(fx.movers, { part = box, fn = function(base: CFrame)
		return base * CFrame.new(0, (sy + 1.6) / 2, 0)
	end })
	emitter(box, {
		Texture = TEX.glint, Rate = 3 + sx * 0.4, Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(0, 0),
		LightEmission = 1, Size = seq(0, 0, 0.5, 0.4, 1, 0), Color = ColorSequence.new(Color3.fromRGB(255, 242, 204), c.glow),
		Rotation = NumberRange.new(0, 90), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
	})
	light(box, c.glow, math.max(9, sx * 0.85), 0.75)
end

-- ===== Sakura Starlight (Mythic) =====
local function buildSakura(fx: Fx, root: Folder)
	local c = KINDS.sakura
	local sx, sy, sz = fx.size.X, fx.size.Y, fx.size.Z
	local holder = floorPad(fx, root, sx + 3, sz + 3, Color3.fromRGB(255, 200, 225))
	-- fallen petals lying in the glow, turning very slowly
	local rnd = Random.new(math.floor(fx.seed * 100))
	local spin = {}
	for _ = 1, if sx > 6 then 14 else 7 do
		local p = Instance.new("ImageLabel")
		p.BackgroundTransparency = 1
		p.Image = PETAL
		p.ImageTransparency = 0.15
		local s = rnd:NextNumber(0.05, 0.08)
		p.Size = UDim2.fromScale(s, s * sx / sz)
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		local a = rnd:NextNumber(0, math.pi * 2)
		local r = rnd:NextNumber(0.3, 0.46)
		p.Position = UDim2.fromScale(0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r)
		p.Rotation = rnd:NextNumber(0, 360)
		p.Parent = holder
		table.insert(spin, p)
	end
	fx.spin = spin
	-- petals drifting down over the piece from above the blossom arch
	local sky = invisiblePart("PremiumSky", Vector3.new(sx + 1, 0.2, sz + 1), root)
	table.insert(fx.movers, { part = sky, fn = function(base: CFrame)
		return base * CFrame.new(0, sy + 2.6, 0)
	end })
	emitter(sky, {
		Texture = PETAL, Rate = 2 + sx * 0.45, Lifetime = NumberRange.new(4, 5.5), Speed = NumberRange.new(0.3, 0.6),
		EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(25, 25), Size = seq(0, 0.16, 1, 0.12),
		Transparency = seq(0, 1, 0.1, 0, 0.85, 0.1, 1, 1), Acceleration = Vector3.new(0.15, -0.35, 0), Drag = 0.6,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-80, 80), LightEmission = 0.2,
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	-- two floating paper lanterns bobbing at the ends (one on a pedestal)
	local spots = if fx.kind == "Pedestal" then { -0.9 } else { -(sx / 2 - 0.4), sx / 2 - 0.4 }
	for i, x in spots do
		local lantern = glowPart("OrbitStar", Enum.PartType.Ball, Vector3.new(0.42, 0.5, 0.42), Color3.fromRGB(255, 196, 222), root)
		light(lantern, Color3.fromRGB(255, 225, 236), 5, 0.3)
		local phase = i * 1.9 + fx.seed
		table.insert(fx.movers, { part = lantern, fn = function(base: CFrame, t: number)
			return base * CFrame.new(x, sy + 1.25 + 0.18 * math.sin(t * 0.9 + phase), -sz * 0.25 + 0.1 * math.sin(t * 0.5 + phase))
				* CFrame.Angles(0, t * 0.3, 0)
		end })
	end
	light(sky, Color3.fromRGB(255, 228, 238), math.max(9, sx * 0.85), 0.4)
end

local BUILD = { runic = buildRunic, cosmic = buildCosmic, sakura = buildSakura }

local function step()
	local now = os.clock()
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for model, fx in active do
		if model.Parent == nil then
			active[model] = nil
			continue
		end
		local on = model:GetAttribute("FxOn") == true
		if fx.pad then
			fx.pad.Enabled = on
		end
		if not on then
			continue
		end
		local base = model:GetPivot()
		local t = now + fx.seed
		local moved = fx.lastBase == nil or fx.lastBase ~= base
		fx.lastBase = base
		for _, m in fx.movers do
			if moved or not m.still then
				table.insert(parts, m.part)
				table.insert(cframes, m.fn(base, t))
			end
		end
		if fx.runes and now - fx.lastGlow > 0.1 then -- light up one after another round the circle (10 times a second is smooth enough)
			fx.lastGlow = now
			local n = #fx.runes
			for i, r in fx.runes do
				local wave = (math.sin(t * 1.6 - (i / n) * math.pi * 4) + 1) / 2
				r.Transparency = 0.55 - 0.5 * wave
			end
		end
		for _, b in fx.beams do
			local sway = 0.25 * math.sin(t * 0.4 + b.x)
			b.a0.WorldPosition = (base * CFrame.new(b.x, fx.size.Y + 0.6, b.z)).Position
			b.a1.WorldPosition = (base * CFrame.new(b.x + sway, fx.size.Y + 6, b.z)).Position
		end
		for i, g in fx.spin do
			g.Rotation = (if i % 2 == 0 then -1 else 1) * t * (if fx.kind == "sakura" then 2 else 5) + i * 40
		end
		if fx.grad then
			fx.grad.Rotation = (t * 9) % 360
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Adds the effects for `kind` ("runic" | "cosmic" | "sakura") to a placed, scaled skin model. `blockSize` is the piece's
-- block in the model's own frame (X = length, Y = height, Z = depth); the pivot is the block's bottom centre.
function PremiumFx.Build(model: Model, kind: string, blockSize: Vector3, pieceKind: string)
	local build = BUILD[kind]
	if build == nil then
		return
	end
	local root = Instance.new("Folder")
	root.Name = "PremiumFx"
	root.Parent = model
	local p = model:GetPivot().Position
	local fx: Fx = {
		model = model, kind = pieceKind, size = blockSize, seed = (p.X * 3.1 + p.Z * 1.7) % 20,
		movers = {}, spin = {}, beams = {}, lastGlow = 0,
	}
	build(fx, root)
	fx.kind = kind -- after building: pieceKind only mattered there; step uses the set
	active[model] = fx
	if not stepping then
		stepping = true
		RunService.Heartbeat:Connect(step)
	end
end

return PremiumFx
