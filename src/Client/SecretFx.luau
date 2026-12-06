-- SecretFx.luau (StarterPlayerScripts.Client.SecretFx)
-- Purpose: the in-world effects that make a SECRET skin (look.secret) unmistakable from across the shop (Ace, 2026-12-04:
-- "make it worth the title secret"). Everything is our own art (tools/vfx/secret_vfx.py, uploaded ids in TEX).
--   bakunawa: a gold spirit serpent (neon body, glow beam) swims a loop above the piece with a burning head; embers rise;
--             blood-red smoke crawls on the floor; a crimson light pool under it; gold flecks glint on the lacquer
--   kitsune:  (Sean, 2026-12-05, v2) the NINE-TAILS AURA: nine glowing blue fox-fire tails (curved beams) fan out from the
--             white kyubi statue's tail root (the model's "Aura" marker), swaying in a slow wave and curling at the tips; every
--             8 s they flare (brighter, longer, a burst of sparks); a blue corona halo and a turning pale sunburst behind the
--             fox; five fox-fire wisps drift round it; four blue fox fires travel slowly round the deck's edge (one lap ~40 s,
--             rising over the statue's gate at the back; burning brighter in the flare); blue embers; gold glints; a blue floor glow
--   perlas:   soft god-rays fall on the piece; pearl bubbles rise; a capiz-shell inlay with a shifting pearl sheen on the floor; five pearls
--             float in a halo above it leaving silver trails; white glints twinkle
-- Everything is parented INSIDE the skin model, so SkinModelController's setFx (nearest pieces only, Reduce effects) switches
-- it like the other skin effects; moving parts are named OrbitStar for the same reason. setFx sets the model's FxOn attribute;
-- Step only animates models with FxOn. Purely visual, no remotes.
-- Kitsune also SOUNDS (Sean, 2026-12-06): a soft fox-fire crackle and glass wind chimes on each flare, from the nearest lit piece.
-- Owner: Dev 1 (Ace). Depends on: Shared/Config/Sounds (SECRET); called by SkinModelController.renderNow.

local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Sounds = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Sounds"))

local SecretFx = {}

local TEX = {
	ember = "rbxassetid://125570452826483",
	bubble = "rbxassetid://93117852182368",
	ray = "rbxassetid://140132150530977",
	glint = "rbxassetid://139928158055797",
	scale = "rbxassetid://93413847675733",
	smoke = "rbxassetid://77869213855528",
	corona = "rbxassetid://105348477284292",
	caustics = "rbxassetid://122888978466585",
	sunburst = "rbxassetid://98113050946725",
	capiz = "rbxassetid://86243030731170", -- Perlas floor: a capiz-shell window inlay (2026-12-04, replaces the sea caustics)
}
SecretFx.TEX = TEX

local SERPENT_LINKS = 22 -- body links in the spirit serpent (overlapping neon balls, ~0.5 studs apart)
local PEARLS = 5

type Fx = {
	model: Model,
	kind: string,
	size: Vector3,
	seed: number,
	links: { Attachment }?,
	body: { BasePart }?,
	head: BasePart?,
	pearls: { BasePart }?,
	rays: { { top: Attachment, bottom: Attachment, phase: number } }?,
	floor: { ImageLabel }?,
	floorGui: SurfaceGui?,
	pearl: UIGradient?, -- the capiz inlay's shifting mother-of-pearl tint
	capiz: ImageLabel?,
	-- kitsune: the nine-tails aura
	aura: { { a0: Attachment, a1: Attachment, beams: { Beam }, w: { number } } }?,
	auraAnchor: BasePart?,
	auraMarker: BasePart?,
	auraK: number?, -- the statue's scale in studs (marker size / 0.1)
	auraAt: number?,
	auraCycle: number?,
	auraBurst: ParticleEmitter?,
	halo: BillboardGui?,
	haloSpin: ImageLabel?,
	wisps: { BasePart }?,
	flames: { { carrier: BasePart, orb: BasePart, emit: ParticleEmitter, glow: BillboardGui, x: number, z: number } }?, -- kitsune: corner fox fires
	flameSize: number?,
	flamePath: { hx: number, hz: number, ax: number, az: number, w: number, lift: number, speed: number }?, -- their slow lap
	flameY: number?, -- their height over the floor (relative to the pivot)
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
	if #v == 2 then
		return NumberSequence.new(v[1], v[2])
	end
	local kps = {}
	for i = 1, #v, 2 do
		table.insert(kps, NumberSequenceKeypoint.new(v[i], v[i + 1]))
	end
	return NumberSequence.new(kps)
end

-- A flat SurfaceGui pad on the floor under the piece (caustics / light pool), images tiled so they can drift.
local function floorPad(fx: Fx, root: Instance, cf: CFrame, w: number, d: number, images: { { id: string, color: Color3, t: number, tile: number } })
	local pad = invisiblePart("SecretFloor", Vector3.new(w, 0.05, d), root)
	pad.CFrame = cf * CFrame.new(0, 0.06, 0)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.Brightness = 1.1 -- was 1.6: too bright in a lit shop (2026-12-04)
	gui.CanvasSize = Vector2.new(512, 512 * d / w)
	gui.ClipsDescendants = true
	gui.Adornee = pad
	gui.Parent = pad
	-- soft round edge so the pad never shows a hard rectangle
	local holder = Instance.new("CanvasGroup")
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local fade = Instance.new("UIGradient")
	fade.Transparency = seq(0, 1, 0.3, 0, 0.7, 0, 1, 1)
	fade.Parent = holder
	local inner = Instance.new("CanvasGroup") -- the same fade the other way: soft on all four sides
	inner.Size = UDim2.fromScale(1, 1)
	inner.BackgroundTransparency = 1
	inner.Parent = holder
	local fade2 = fade:Clone()
	fade2.Rotation = 90
	fade2.Parent = inner
	holder = inner
	local list = {}
	for _, img in images do
		local l = Instance.new("ImageLabel")
		l.BackgroundTransparency = 1
		l.Image = img.id
		l.ImageColor3 = img.color
		l.ImageTransparency = img.t
		l.ScaleType = Enum.ScaleType.Tile
		l.TileSize = UDim2.fromScale(img.tile, img.tile * w / d)
		l.Size = UDim2.fromScale(2, 2)
		l.Position = UDim2.fromScale(-0.5, -0.5)
		l.Parent = holder
		table.insert(list, l)
	end
	fx.floor = list
	fx.floorGui = gui
end

-- Perlas floor (2026-12-04, Ace: the sea caustics looked generic): one capiz-shell inlay medallion under the piece, an oval
-- the piece's footprint + a margin, tinted by a slowly turning mother-of-pearl gradient (pink -> aqua -> lavender -> cream).
local function capizPad(fx: Fx, root: Instance, cf: CFrame, w: number, d: number)
	local pad = invisiblePart("SecretFloor", Vector3.new(w, 0.05, d), root)
	pad.CFrame = cf * CFrame.new(0, 0.06, 0)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0.35 -- lit a little by the room, so it sits IN the floor instead of glowing on top
	gui.Brightness = 2 -- the panes are faint white on a dark floor; 1 hid the lattice (checked in Play)
	gui.CanvasSize = Vector2.new(512, 512 * d / w)
	gui.Adornee = pad
	gui.Parent = pad
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Image = TEX.capiz
	img.ImageTransparency = 0.3
	img.Size = UDim2.fromScale(1, 1)
	img.Parent = gui
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 230)),
		ColorSequenceKeypoint.new(0.33, Color3.fromRGB(176, 236, 240)),
		ColorSequenceKeypoint.new(0.66, Color3.fromRGB(214, 200, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 244, 226)),
	})
	grad.Parent = img
	fx.pearl = grad
	fx.capiz = img
	fx.floorGui = gui
end

local function buildBakunawa(fx: Fx, root: Folder, cf: CFrame, size: Vector3)
	-- the spirit serpent: a path of attachments on one anchored carrier, a neon-ball body that follows it, a soft glow beam, a burning head
	local carrier = invisiblePart("SerpentCarrier", Vector3.new(0.2, 0.2, 0.2), root)
	carrier.CFrame = cf
	local links = {}
	for i = 1, SERPENT_LINKS do
		local a = Instance.new("Attachment")
		a.Name = "Link" .. i
		a.Parent = carrier
		links[i] = a
	end
	local n = SERPENT_LINKS
	for i = 1, n - 1 do
		local k0, k1 = (i - 1) / (n - 1), i / (n - 1) -- 0 = head end
		local function width(k: number): number
			return 0.25 + 0.75 * math.sin(math.min(1, (1 - k) * 1.15 + 0.05) * math.pi * 0.5) * (1 - k * 0.6)
		end
		local function color(k: number): Color3
			return Color3.fromRGB(255, 200, 96):Lerp(Color3.fromRGB(230, 40, 30), k)
		end
		-- a soft wide glow along the body (a beam reads well as a halo; the body itself is solid neon parts, below)
		local g = Instance.new("Beam")
		g.Attachment0 = links[i]
		g.Attachment1 = links[i + 1]
		g.Texture = TEX.ember
		g.TextureMode = Enum.TextureMode.Stretch
		g.Width0 = width(k0) * 1.6
		g.Width1 = width(k1) * 1.6
		g.FaceCamera = true
		g.LightEmission = 1
		g.LightInfluence = 0
		g.Brightness = 1.2
		g.Color = ColorSequence.new(color(k0), color(k1))
		g.Transparency = seq(0.6 + 0.3 * k0, 0.6 + 0.3 * k1)
		g.Parent = carrier
	end
	-- the body: overlapping neon balls, thick behind the head, thin at the tail, gold to crimson (named OrbitStar so setFx hides them)
	local body = {}
	for i = 2, n do
		local k = (i - 1) / (n - 1)
		local d = 0.2 + 0.42 * math.sin(math.min(1, (1 - k) * 1.2 + 0.08) * math.pi * 0.5) * (1 - k * 0.55)
		local seg = Instance.new("Part")
		seg.Name = "OrbitStar"
		seg.Shape = Enum.PartType.Ball
		seg.Size = Vector3.new(d, d, d)
		seg.Material = Enum.Material.Neon
		seg.Color = Color3.fromRGB(255, 196, 80):Lerp(Color3.fromRGB(200, 30, 24), k)
		seg.Anchored = true
		seg.CanCollide = false
		seg.CanQuery = false
		seg.CanTouch = false
		seg.CastShadow = false
		seg.Parent = root
		body[i] = seg
	end
	fx.body = body
	local head = Instance.new("Part")
	head.Name = "OrbitStar"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(0.72, 0.72, 0.72)
	head.Material = Enum.Material.Neon
	head.Color = Color3.fromRGB(255, 226, 150)
	head.Anchored = true
	head.CanCollide = false
	head.CanQuery = false
	head.CanTouch = false
	head.CastShadow = false
	head.Parent = root
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 90, 50)
	light.Range = 6
	light.Brightness = 1
	light.Shadows = false
	light.Parent = head
	emitter(head, { -- fire streaming off the head
		Texture = TEX.ember, Rate = 24, Lifetime = NumberRange.new(0.35, 0.6), Speed = NumberRange.new(0.5, 1.5),
		SpreadAngle = Vector2.new(180, 180), LightEmission = 1, Size = seq(0.55, 0),
		Color = ColorSequence.new(Color3.fromRGB(255, 230, 160), Color3.fromRGB(255, 40, 30)), Transparency = seq(0.1, 1),
		Drag = 3, LockedToPart = false,
	})
	fx.links = links
	fx.head = head

	-- embers rising off the whole piece, gold flecks on it, blood smoke on the floor
	local box = invisiblePart("SecretVolume", Vector3.new(size.X, size.Y * 0.9, size.Z), root)
	box.CFrame = cf * CFrame.new(0, size.Y * 0.45, 0)
	emitter(box, {
		Texture = TEX.ember, Rate = 3 + size.X * 0.45, Lifetime = NumberRange.new(2.2, 3.6), Speed = NumberRange.new(1.2, 2.4),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(18, 18), LightEmission = 1, Size = seq(0, 0.12, 0.15, 0.22, 1, 0),
		Color = ColorSequence.new(Color3.fromRGB(255, 210, 120), Color3.fromRGB(255, 50, 30)), Transparency = seq(0, 0.2, 0.8, 0.4, 1, 1),
		Acceleration = Vector3.new(0, 0.6, 0), Drag = 0.4, RotSpeed = NumberRange.new(-60, 60), Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	emitter(box, {
		Texture = TEX.glint, Rate = 2 + size.X * 0.25, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(0, 0),
		LightEmission = 1, Size = seq(0, 0, 0.5, 0.75, 1, 0), Color = ColorSequence.new(Color3.fromRGB(255, 214, 120)),
		Rotation = NumberRange.new(0, 90), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
	})
	local foot = invisiblePart("SecretFoot", Vector3.new(size.X + 1.6, 0.2, size.Z + 1.6), root)
	foot.CFrame = cf * CFrame.new(0, 0.15, 0)
	emitter(foot, {
		Texture = TEX.smoke, Rate = 3 + size.X * 0.3, Lifetime = NumberRange.new(3, 4.5), Speed = NumberRange.new(0.2, 0.5),
		SpreadAngle = Vector2.new(80, 80), Size = seq(0, 1, 1, 2.4), Color = ColorSequence.new(Color3.fromRGB(200, 24, 30), Color3.fromRGB(90, 8, 14)),
		Transparency = seq(0, 1, 0.3, 0.72, 1, 1), LightEmission = 0.35, Drag = 1.2, RotSpeed = NumberRange.new(-12, 12),
		Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 40, 30)
	glow.Range = math.max(7, size.X * 0.7)
	glow.Brightness = 0.55
	glow.Shadows = false
	glow.Parent = foot
	floorPad(fx, root, cf, size.X + 2.6, size.Z + 2.6, {
		{ id = TEX.smoke, color = Color3.fromRGB(255, 40, 30), t = 0.5, tile = 0.5 },
		{ id = TEX.corona, color = Color3.fromRGB(255, 120, 60), t = 0.55, tile = 1 },
	})
end

local function buildPerlas(fx: Fx, root: Folder, cf: CFrame, size: Vector3)
	-- god-rays: beams from above onto the piece, swaying slowly
	local rays = {}
	local carrier = invisiblePart("RayCarrier", Vector3.new(0.2, 0.2, 0.2), root)
	carrier.CFrame = cf
	local count = if size.X > 6 then 4 else 2
	for i = 1, count do
		local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
		top.Parent = carrier
		bottom.Parent = carrier
		local b = Instance.new("Beam")
		b.Attachment0 = top
		b.Attachment1 = bottom
		b.Texture = TEX.ray
		b.TextureMode = Enum.TextureMode.Stretch
		b.Width0 = 1.4 + (i % 2) * 0.6
		b.Width1 = 2.6 + (i % 2) * 0.8
		b.FaceCamera = true
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = 0.9
		b.Color = ColorSequence.new(Color3.fromRGB(230, 250, 255), Color3.fromRGB(150, 230, 236))
		b.Transparency = seq(0, 1, 0.25, 0.7, 0.8, 0.78, 1, 1)
		b.Parent = carrier
		table.insert(rays, { top = top, bottom = bottom, phase = i * 1.7 })
	end
	fx.rays = rays

	local pearls = {}
	for i = 1, PEARLS do
		local p = Instance.new("Part")
		p.Name = "OrbitStar"
		p.Shape = Enum.PartType.Ball
		local s = if i == 1 then 0.42 else 0.26
		p.Size = Vector3.new(s, s, s)
		p.Material = Enum.Material.SmoothPlastic
		p.Reflectance = 0.45
		p.Color = if i % 3 == 0 then Color3.fromRGB(255, 214, 230) else Color3.fromRGB(252, 250, 255)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = root
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position = Vector3.new(0, s * 0.3, 0)
		a1.Position = Vector3.new(0, -s * 0.3, 0)
		a0.Parent = p
		a1.Parent = p
		local t = Instance.new("Trail")
		t.Attachment0 = a0
		t.Attachment1 = a1
		t.Lifetime = 0.7
		t.LightEmission = 1
		t.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 230, 240))
		t.Transparency = seq(0.2, 1)
		t.WidthScale = seq(1, 0)
		t.Parent = p
		if i == 1 then
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(200, 245, 255)
			l.Range = 6
			l.Brightness = 0.6
			l.Shadows = false
			l.Parent = p
		end
		table.insert(pearls, p)
	end
	fx.pearls = pearls

	local box = invisiblePart("SecretVolume", Vector3.new(size.X, 0.4, size.Z), root)
	box.CFrame = cf * CFrame.new(0, 0.4, 0)
	emitter(box, { -- pearl bubbles drifting up past the piece
		Texture = TEX.bubble, Rate = 3 + size.X * 0.6, Lifetime = NumberRange.new(3, 4.5), Speed = NumberRange.new(1, 1.8),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(12, 12), LightEmission = 0.6, Size = seq(0, 0, 0.1, 0.22, 0.9, 0.3, 1, 0.42),
		Color = ColorSequence.new(Color3.fromRGB(240, 252, 255), Color3.fromRGB(255, 220, 236)), Transparency = seq(0, 1, 0.12, 0.1, 0.85, 0.25, 1, 1),
		Acceleration = Vector3.new(0, 0.3, 0), Drag = 0.3, Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	local body = invisiblePart("SecretSurface", Vector3.new(size.X, size.Y * 0.9, size.Z), root)
	body.CFrame = cf * CFrame.new(0, size.Y * 0.45, 0)
	emitter(body, {
		Texture = TEX.glint, Rate = 3 + size.X * 0.35, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(0, 0),
		LightEmission = 1, Size = seq(0, 0, 0.5, 0.65, 1, 0), Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 200, 225)),
		Rotation = NumberRange.new(0, 90), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
	})
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(120, 230, 240)
	light.Range = math.max(7, size.X * 0.7)
	light.Brightness = 0.55
	light.Shadows = false
	light.Parent = box
	capizPad(fx, root, cf, size.X + 2, size.Z + 2)
end

-- Kitsune: the aura's numbers. Tails are ~4 x the statue scale (bigger than the sculpted ones: they surround the statue).
local AURA_TAILS = 9
local AURA_FLARE_EVERY, AURA_FLARE_FOR = 8, 1.6
local AURA_HZ = 30 -- tail / halo updates per second (plenty for a slow sway; ~18 attachment writes per piece)
local FOX_BLUE = Color3.fromRGB(110, 165, 255)
local FOX_DEEP = Color3.fromRGB(40, 110, 255) -- the aura's own colour: saturated, so it never washes out to white next to the fox
local FOX_SKY = Color3.fromRGB(90, 190, 255)
local FOX_PALE = Color3.fromRGB(226, 238, 255)

local function buildKitsune(fx: Fx, root: Folder, cf: CFrame, size: Vector3)
	local marker = fx.model:FindFirstChild("Aura")
	if marker and marker:IsA("BasePart") then
		marker.Transparency = 1
		local k = marker.Size.X / 0.1
		local anchor = invisiblePart("AuraRoot", Vector3.new(0.1, 0.1, 0.1), root)
		anchor.CFrame = CFrame.new(marker.Position) * cf.Rotation
		fx.auraAnchor, fx.auraMarker, fx.auraK = anchor, marker, k
		-- the nine tails: one curved beam each (the streaky god-ray texture stretched root -> tip: reads as fur / flame; the
		-- ember texture was tested 2026-12-05 and shrank to stubs) and a thinner pale core
		local tails = {}
		for i = 1, AURA_TAILS do
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Parent, a1.Parent = anchor, anchor
			local beams, widths = {}, {}
			for layer = 1, 2 do
				local core = layer == 2
				local b = Instance.new("Beam")
				b.Attachment0, b.Attachment1 = a0, a1
				b.Texture = TEX.ray
				b.TextureMode = Enum.TextureMode.Stretch
				b.FaceCamera = true
				b.Segments = 14
				b.LightEmission = 1
				b.LightInfluence = 0
				b.Brightness = if core then 2 else 1.4
				b.Width0 = (if core then 0.16 else 0.45) * k
				b.Width1 = (if core then 0.6 else 1.6) * k
				b.Color = if core then ColorSequence.new(Color3.fromRGB(200, 225, 255), Color3.fromRGB(150, 200, 255)) else ColorSequence.new(FOX_DEEP, FOX_SKY)
				b.Transparency = if core then seq(0, 0.6, 0.5, 0.25, 1, 0.7) else seq(0, 0.35, 0.5, 0.05, 1, 0.45)
				b.ZOffset = if core then 0.05 else 0
				b.Parent = anchor
				table.insert(beams, b)
				table.insert(widths, b.Width0)
				table.insert(widths, b.Width1)
			end
			table.insert(tails, { a0 = a0, a1 = a1, beams = beams, w = widths })
		end
		fx.aura = tails
		-- fox-fire motes drifting up off the tails, and the flare's burst
		emitter(anchor, {
			Texture = TEX.ember, Rate = 5, Lifetime = NumberRange.new(1.4, 2.4), Speed = NumberRange.new(0.6, 1.4) ,
			EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(70, 70), LightEmission = 1, Drag = 0.6,
			Size = seq(0, 0.22 * k, 1, 0), Color = ColorSequence.new(FOX_BLUE, FOX_PALE), Transparency = seq(0, 0.1, 1, 1),
		})
		fx.auraBurst = emitter(anchor, {
			Texture = TEX.ember, Rate = 0, Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(2 * k, 4 * k),
			SpreadAngle = Vector2.new(180, 180), LightEmission = 1, Drag = 3,
			Size = seq(0, 0.3 * k, 1, 0), Color = ColorSequence.new(FOX_PALE, FOX_BLUE), Transparency = seq(0, 0, 1, 1),
		})
		local light = Instance.new("PointLight")
		light.Color = FOX_BLUE
		light.Range = 4 + 6 * k
		light.Brightness = 0.8
		light.Shadows = false
		light.Parent = anchor
		-- the halo behind the fox (faces the camera; depth-tested so the statue stands in front of it)
		local halo = Instance.new("BillboardGui")
		halo.Name = "AuraHalo"
		halo.Size = UDim2.fromScale(5.6 * k, 5.6 * k)
		halo.StudsOffsetWorldSpace = Vector3.new(0, 0.75 * k, 0)
		halo.LightInfluence = 0
		halo.Brightness = 2
		halo.Parent = anchor
		local function img(id: string, scale: number, colour: Color3, t: number): ImageLabel
			local l = Instance.new("ImageLabel")
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Position = UDim2.fromScale(0.5, 0.5)
			l.Size = UDim2.fromScale(scale, scale)
			l.BackgroundTransparency = 1
			l.Image = id
			l.ImageColor3 = colour
			l.ImageTransparency = t
			l.Parent = halo
			return l
		end
		fx.haloSpin = img(TEX.sunburst, 1, FOX_SKY, 0.55)
		img(TEX.corona, 0.78, FOX_DEEP, 0.15)
		fx.halo = halo
		-- five fox-fire wisps drifting round the statue (named OrbitStar so setFx hides them)
		local wisps = {}
		for i = 1, 5 do
			local w = Instance.new("Part")
			w.Name = "OrbitStar"
			w.Shape = Enum.PartType.Ball
			local d = (if i == 1 then 0.3 else 0.22) * math.max(0.7, k)
			w.Size = Vector3.new(d, d, d)
			w.Material = Enum.Material.Neon
			w.Color = if i == 1 then FOX_PALE else FOX_BLUE
			w.Anchored = true
			w.CanCollide = false
			w.CanQuery = false
			w.CanTouch = false
			w.CastShadow = false
			w.Parent = root
			local t0, t1 = Instance.new("Attachment"), Instance.new("Attachment")
			t0.Position, t1.Position = Vector3.new(0, d * 0.35, 0), Vector3.new(0, -d * 0.35, 0)
			t0.Parent, t1.Parent = w, w
			local tr = Instance.new("Trail")
			tr.Attachment0, tr.Attachment1 = t0, t1
			tr.Lifetime = 0.7
			tr.LightEmission = 1
			tr.Color = ColorSequence.new(FOX_PALE, FOX_BLUE)
			tr.Transparency = seq(0, 0.1, 1, 1)
			tr.WidthScale = seq(0, 1, 1, 0)
			tr.Parent = w
			table.insert(wisps, w)
		end
		fx.wisps = wisps
		-- four fox fires floating at the corners, over the deck (higher on bigger pieces: clear of the shelf's lanterns)
		local deck = marker.Position.Y - 0.69 * k - cf.Position.Y -- the statue stands on the deck (kyubi_statue in skins.py)
		local fs = math.clamp(size.Y * 0.16, 0.75, 1.2) -- the flame's height (2026-12-05: 0.35-0.6 read as dots in Play)
		local inset = math.min(0.3, size.Z * 0.1)
		fx.flameY = deck + 0.6 + 0.8 * math.clamp((size.X - 3) / 8, 0, 1)
		local flames = {}
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local carrier = invisiblePart("FoxFlame", Vector3.new(0.2, 0.2, 0.2), root)
			local orb = Instance.new("Part")
			orb.Name = "OrbitStar" -- setFx hides it with the rest
			orb.Shape = Enum.PartType.Ball
			orb.Size = Vector3.new(fs * 0.24, fs * 0.24, fs * 0.24)
			orb.Material = Enum.Material.Neon
			orb.Color = FOX_PALE
			orb.Anchored = true
			orb.CanCollide = false
			orb.CanQuery = false
			orb.CanTouch = false
			orb.CastShadow = false
			orb.Parent = root
			local e = emitter(carrier, {
				Texture = TEX.ember, Rate = 28, Lifetime = NumberRange.new(0.5, 0.8), Speed = NumberRange.new(0.8 * fs, 1.3 * fs),
				EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(8, 8), LightEmission = 1, LockedToPart = true,
				Size = seq(0, 0.42 * fs, 0.35, 0.36 * fs, 1, 0.03), Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, FOX_PALE),
					ColorSequenceKeypoint.new(0.4, FOX_SKY), ColorSequenceKeypoint.new(1, FOX_DEEP) }),
				Transparency = seq(0, 0.1, 0.7, 0.3, 1, 1), Acceleration = Vector3.new(0, 1, 0), Drag = 1,
			})
			-- the flame itself: the ember teardrop (an upright soft flame) facing the camera, a white-hot core in its foot; it
			-- flickers in Step. (2026-12-05: a corona ring here read as a hollow blue ring, not a flame.)
			local glow = Instance.new("BillboardGui")
			glow.Name = "FoxFlameGlow"
			glow.Size = UDim2.fromScale(fs * 0.85, fs * 1.4)
			glow.StudsOffsetWorldSpace = Vector3.new(0, fs * 0.35, 0)
			glow.LightInfluence = 0
			glow.Brightness = 1.8
			glow.Parent = carrier
			for _, layer in { { 1, 1, 0.5, FOX_SKY, 0 }, { 0.55, 0.55, 0.68, FOX_PALE, 0 } } do
				local gl = Instance.new("ImageLabel")
				gl.AnchorPoint = Vector2.new(0.5, 0.5)
				gl.Size = UDim2.fromScale(layer[1], layer[2])
				gl.Position = UDim2.fromScale(0.5, layer[3])
				gl.BackgroundTransparency = 1
				gl.Image = TEX.ember
				gl.ImageColor3 = layer[4]
				gl.ImageTransparency = layer[5]
				gl.Parent = glow
			end
			table.insert(flames, { carrier = carrier, orb = orb, emit = e, glow = glow, x = c[1] * (size.X / 2 - inset), z = c[2] * (size.Z / 2 - inset) })
		end
		fx.flames = flames
		fx.flameSize = fs
		-- the lap (Sean 2026-12-05: "make it rotate, but slowly"): the four fires travel round the deck's edge, evenly spaced, one
		-- lap in ~40 s; behind the statue they float up over the torii and the fox, then come back down
		local hx, hz = size.X / 2 - inset, size.Z / 2 - inset
		local a = cf:PointToObjectSpace(marker.Position)
		fx.flamePath = {
			hx = hx, hz = hz, ax = a.X, az = a.Z,
			w = 2.0 * k + 0.6, -- half-width of the statue + gate zone
			lift = deck + 3.0 * k + 1.0, -- over the gate top
			speed = math.clamp(4 * (hx + hz) / 40, 0.25, 0.75), -- studs per second
		}
	end
	-- blue embers rising off the piece, gold glints on it
	local box = invisiblePart("SecretVolume", Vector3.new(size.X, size.Y * 0.6, size.Z), root)
	box.CFrame = cf * CFrame.new(0, size.Y * 0.3, 0)
	emitter(box, {
		Texture = TEX.ember, Rate = 1.5 + size.X * 0.25, Lifetime = NumberRange.new(2, 3.2), Speed = NumberRange.new(0.8, 1.6),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(15, 15), LightEmission = 1, Size = seq(0, 0.1, 0.15, 0.18, 1, 0),
		Color = ColorSequence.new(FOX_PALE, FOX_BLUE), Transparency = seq(0, 0.2, 0.8, 0.4, 1, 1), Acceleration = Vector3.new(0, 0.5, 0), Drag = 0.4,
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	emitter(box, {
		Texture = TEX.glint, Rate = 1.5 + size.X * 0.2, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(0, 0),
		LightEmission = 1, Size = seq(0, 0, 0.5, 0.6, 1, 0), Color = ColorSequence.new(Color3.fromRGB(255, 222, 150)),
		Rotation = NumberRange.new(0, 90), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
	})
	-- the floor: a blue fox-fire pool with a pale sun turning in it
	floorPad(fx, root, cf, size.X + 3, size.Z + 3, {
		{ id = TEX.corona, color = FOX_BLUE, t = 0.55, tile = 1 },
		{ id = TEX.sunburst, color = FOX_PALE, t = 0.8, tile = 1 },
	})
end

-- The kitsune sound: ONE loop + ONE chime for the whole shop, moved to the nearest lit piece (19 loops would stack into noise).
local foxAudio: { at: Attachment, hum: Sound, chime: Sound }? = nil
local foxLastNear: number? = nil -- os.clock() of the last in-range update (sound hygiene, perf Phase 3.3)
local foxChimeModel: Model? = nil
local foxChimeCycle: number? = nil

local function foxSounds(): { at: Attachment, hum: Sound, chime: Sound }
	if foxAudio and foxAudio.at.Parent then
		return foxAudio
	end
	local cfg = Sounds.SECRET.kitsune
	local at = Instance.new("Attachment")
	at.Name = "KitsuneSound"
	at.Parent = workspace.Terrain
	local function make(name: string, def: any, looped: boolean): Sound
		local snd = Instance.new("Sound")
		snd.Name = name
		snd.SoundId = "rbxassetid://" .. tostring(def.id)
		snd.Volume = def.volume or 0.5
		snd.PlaybackSpeed = def.speed or 1
		snd.Looped = looped
		snd.RollOffMode = Enum.RollOffMode.InverseTapered
		snd.RollOffMinDistance = 8
		snd.RollOffMaxDistance = cfg.range
		snd.SoundGroup = SoundService:FindFirstChild("DF_sfx") :: SoundGroup? -- SoundController's group: Settings mute it
		snd.Parent = at
		return snd
	end
	foxAudio = { at = at, hum = make("FoxFireHum", cfg.loop, true), chime = make("FoxFlareChime", cfg.flare, false) }
	return foxAudio :: any
end

local function updateFoxSound(nearest: Fx?, dist: number)
	local cfg = Sounds.SECRET.kitsune
	if nearest == nil or nearest.auraMarker == nil or dist > cfg.range then
		if foxAudio then
			if foxAudio.hum.IsPlaying then
				foxAudio.hum:Stop()
			end
			-- reference hygiene (perf Phase 3.3): after a long stay away, release the fox sounds so
			-- their audio memory frees; foxSounds() rebuilds them instantly if the player returns
			if foxLastNear and os.clock() - foxLastNear > 30 then
				foxAudio.at:Destroy()
				foxAudio = nil
				foxLastNear = nil
			end
		end
		foxChimeModel = nil
		return
	end
	foxLastNear = os.clock()
	local a = foxSounds()
	a.at.WorldPosition = nearest.auraMarker.Position
	if not a.hum.IsPlaying then
		a.hum.TimePosition = math.random() * 60 -- not always the same opening crackle
		a.hum:Play()
	end
	-- a new flare on the piece we're hearing: ring the chimes, fading out after stopAfter seconds
	if nearest.model == foxChimeModel and nearest.auraCycle ~= foxChimeCycle and nearest.auraCycle ~= nil then
		local chime = a.chime
		chime.Volume = cfg.flare.volume
		chime.TimePosition = 0
		chime:Play()
		local fade = TweenService:Create(chime, TweenInfo.new(1, Enum.EasingStyle.Sine), { Volume = 0 })
		task.delay(cfg.flare.stopAfter or 3, function()
			fade:Play()
		end)
	end
	foxChimeModel, foxChimeCycle = nearest.model, nearest.auraCycle
end

local function step()
	local now = os.clock()
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local foxNearest: Fx? = nil
	local foxDist = math.huge
	for model, fx in active do
		if model.Parent == nil then
			active[model] = nil
			continue
		end
		local on = model:GetAttribute("FxOn") == true
		if fx.floorGui then
			fx.floorGui.Enabled = on
		end
		if fx.halo then
			fx.halo.Enabled = on
		end
		if fx.flames then
			for _, f in fx.flames do
				f.glow.Enabled = on
			end
		end
		if not on then
			continue
		end
		if fx.kind == "kitsune" and fx.auraMarker then
			local d = ((fx.auraMarker.Position - camPos) * Vector3.new(1, 3, 1)).Magnitude -- height counts 3x: the floor you're on wins
			if d < foxDist then
				foxNearest, foxDist = fx, d
			end
		end
		local cf = model:GetPivot()
		local t = now + fx.seed
		local sx, sy, sz = fx.size.X, fx.size.Y, fx.size.Z
		if fx.links and fx.head then
			-- a loop ABOVE the piece, inside its footprint (2026-12-04 fix: the old ring at mid height ran flat across the front,
			-- into the wall behind and through the next shelf). It swims in gentle waves over the items; each link trails the one before.
			local a, b = math.max(0.9, sx / 2 * 0.82), math.max(0.8, sz / 2 * 0.72)
			local speed = 0.42
			local gap = 0.42 / math.max(a, b) -- radians between links, ~0.42 studs (the balls overlap into one body)
			local lift = sy + (if sx > 6 then 1.6 else 1.3)
			for i, att in fx.links do
				local th = t * speed - (i - 1) * gap
				-- the loop is tilted (low at the front, high at the back) so from the shop floor it reads as an oval, not a line
				local y = lift + 0.55 * math.sin(th) + 0.25 * math.sin(th * 3 + t * 0.6)
				att.WorldPosition = (cf * CFrame.new(math.cos(th) * a, y, math.sin(th) * b)).Position
			end
			fx.head.CFrame = CFrame.new(fx.links[1].WorldPosition)
			if fx.body then
				for i, seg in fx.body do
					seg.CFrame = CFrame.new(fx.links[i].WorldPosition)
				end
			end
		end
		if fx.pearls then
			for i, p in fx.pearls do
				-- a floating halo over the piece, inside its footprint (2026-12-04 fix: the old orbit went through walls and neighbours)
				local rx = math.max(0.8, sx / 2 * (0.7 + (i % 2) * 0.12))
				local rz = math.max(0.7, sz / 2 * 0.65)
				local th = t * 0.38 + i * (math.pi * 2 / PEARLS)
				local y = sy + 1.2 + 0.4 * math.sin(th) + 0.15 * math.sin(th * 2 + i) + 0.12 * math.sin(t * 1.1 + i)
				p.CFrame = cf * CFrame.new(math.cos(th) * rx, y, math.sin(th) * rz)
			end
		end
		if fx.rays then
			for i, r in fx.rays do
				local x = (i - (#fx.rays + 1) / 2) * (sx / #fx.rays) * 0.8
				local sway = 0.6 * math.sin(t * 0.3 + r.phase)
				r.top.WorldPosition = (cf * CFrame.new(x + sway - 1.2, sy + 7, -1.0)).Position
				r.bottom.WorldPosition = (cf * CFrame.new(x * 0.9, sy * 0.4, 0)).Position
			end
		end
		if fx.aura and fx.auraAnchor and fx.auraMarker and now - (fx.auraAt or 0) >= 1 / AURA_HZ then
			fx.auraAt = now
			local k = fx.auraK or 1
			fx.auraAnchor.CFrame = CFrame.new(fx.auraMarker.Position) * cf.Rotation -- follows the piece if it moves
			-- the flare: a smooth swell every AURA_FLARE_EVERY seconds, with a burst of sparks as it starts
			local phase = t % AURA_FLARE_EVERY
			local flare = if phase < AURA_FLARE_FOR then math.sin(phase / AURA_FLARE_FOR * math.pi) else 0
			local cycle = math.floor(t / AURA_FLARE_EVERY)
			if cycle ~= fx.auraCycle then
				if fx.auraCycle ~= nil and fx.auraBurst then
					fx.auraBurst:Emit(24)
				end
				fx.auraCycle = cycle
			end
			for i, tail in fx.aura do
				local f = (i - 1) / (#fx.aura - 1) * 2 - 1 -- -1 (left) .. 1 (right)
				local ang = math.rad(78 * f) + 0.08 * math.sin(t * 1.1 + i * 0.8) -- a slow wave runs across the fan
				local curl = 0.6 * f + 0.22 * math.sin(t * 0.7 + i * 1.3)
				local len = (4.0 - 0.8 * math.abs(f)) * k * (1 + 0.06 * math.sin(t * 1.7 + i) + 0.15 * flare)
				local dir0 = Vector3.new(math.sin(ang), math.cos(ang), 0)
				local dir1 = Vector3.new(math.sin(ang + curl), math.cos(ang + curl), 0)
				local back = Vector3.new(0, 0, 0.04 * k * (i % 3)) -- a hair apart in depth
				tail.a0.CFrame = CFrame.fromMatrix(back, dir0, Vector3.zAxis:Cross(dir0))
				local tip = back + dir0 * len * 0.6 + dir1 * len * 0.4
				tail.a1.CFrame = CFrame.fromMatrix(tip, dir1, Vector3.zAxis:Cross(dir1))
				local grow = 1 + 0.3 * flare
				for j, b in tail.beams do
					b.CurveSize0 = len * 0.38
					b.CurveSize1 = len * 0.3
					b.Width0 = tail.w[j * 2 - 1] * grow
					b.Width1 = tail.w[j * 2] * grow
					b.Brightness = (if j == 2 then 2 else 1.4) + 1.6 * flare
				end
			end
			if fx.haloSpin then
				fx.haloSpin.Rotation = (t * 8) % 360
				fx.haloSpin.ImageTransparency = 0.55 - 0.3 * flare
			end
			if fx.flames and fx.flameY and fx.flamePath then
				local path = fx.flamePath
				local perim = 4 * (path.hx + path.hz)
				for i, f in fx.flames do
					-- where on the rectangle (front edge, right, back, left), evenly spaced, slowly moving
					local d = ((i - 1) / #fx.flames * perim + t * path.speed) % perim
					local x, z
					if d < 2 * path.hx then
						x, z = -path.hx + d, -path.hz
					elseif d < 2 * path.hx + 2 * path.hz then
						x, z = path.hx, -path.hz + (d - 2 * path.hx)
					elseif d < 4 * path.hx + 2 * path.hz then
						x, z = path.hx - (d - 2 * path.hx - 2 * path.hz), path.hz
					else
						x, z = -path.hx, path.hz - (d - 4 * path.hx - 2 * path.hz)
					end
					-- over the statue and its gate: a smooth rise near them (in x) and only toward the back (in z)
					local fxz = math.clamp((path.w + 1.2 - math.abs(x - path.ax)) / 1.2, 0, 1)
					local fzz = math.clamp((z - (path.az - 1.2)) / 0.6, 0, 1)
					local up = fxz * fzz
					up = up * up * (3 - 2 * up)
					local y = fx.flameY + (path.lift - fx.flameY) * up
					local bob = 0.18 * math.sin(t * 1.6 + i * 1.7)
					local at = cf * CFrame.new(x, y + bob, z)
					f.carrier.CFrame = at
					f.orb.CFrame = at * CFrame.new(0, -0.05, 0)
					f.emit.Rate = 28 + 30 * flare
					local flick = (fx.flameSize or 1) * (1 + 0.08 * math.sin(t * 13 + i * 2.3) + 0.05 * math.sin(t * 21 + i) + 0.3 * flare)
					f.glow.Size = UDim2.fromScale(flick * 0.85, flick * 1.4)
				end
			end
			if fx.wisps then
				-- centred a little in front of the tail root, flattened front-to-back: never into the wall behind a shelf
				local centre = fx.auraAnchor.Position + cf.Rotation * Vector3.new(0, 0, -0.6 * k) + Vector3.new(0, 0.9 * k, 0)
				for i, w in fx.wisps do
					local th = t * 0.5 + i * (math.pi * 2 / #fx.wisps)
					local r = (1.5 + 0.25 * math.sin(t * 0.9 + i)) * k
					local y = 0.5 * k * math.sin(th * 1.5 + i) + 0.1 * math.sin(t * 5 + i * 2) -- a flicker in the drift
					w.CFrame = CFrame.new(centre + (cf.Rotation * Vector3.new(math.cos(th) * r, 0, math.sin(th) * r * 0.4)) + Vector3.new(0, y, 0))
				end
			end
		end
		if fx.pearl and fx.capiz then
			fx.pearl.Rotation = (t * 14) % 360 -- the sheen slides across the shell panes
			fx.pearl.Offset = Vector2.new(0.25 * math.sin(t * 0.21), 0.25 * math.cos(t * 0.17))
			fx.capiz.ImageTransparency = 0.3 + 0.08 * math.sin(t * 0.9)
		end
		if fx.floor then
			for i, img in fx.floor do
				local dir = if i == 1 then 1 else -1
				img.Position = UDim2.fromScale(-0.5 + ((t * 0.012 * dir) % 0.5), -0.5 + ((t * 0.008 * dir) % 0.5))
				if fx.kind == "bakunawa" and i == 2 then
					img.ImageTransparency = 0.45 + 0.2 * math.sin(t * 1.3)
					img.Rotation = (t * 6) % 360
				end
			end
		end
	end
	updateFoxSound(foxNearest, foxDist)
end

-- Adds the effects for `kind` ("perlas" | "bakunawa" | "kitsune") to a placed, scaled skin model. Safe to call once per model.
function SecretFx.Build(model: Model, kind: string)
	if kind ~= "perlas" and kind ~= "bakunawa" and kind ~= "kitsune" then
		return
	end
	local cf, size = model:GetBoundingBox()
	local pivot = model:GetPivot()
	local base = pivot.Position.Y
	-- size is in the pivot's orientation; the base CFrame sits on the floor under the bounding box centre
	local basecf = CFrame.new(cf.Position.X, base, cf.Position.Z) * pivot.Rotation
	local root = Instance.new("Folder")
	root.Name = "SecretFx"
	root.Parent = model
	local fx: Fx = { model = model, kind = kind, size = size, seed = (pivot.Position.X * 3.1 + pivot.Position.Z * 1.7) % 20 }
	if kind == "bakunawa" then
		buildBakunawa(fx, root, basecf, size)
	elseif kind == "kitsune" then
		buildKitsune(fx, root, basecf, size)
	else
		buildPerlas(fx, root, basecf, size)
	end
	-- the moving parts follow the pivot each frame; keep the base relative to the pivot for when the piece moves
	active[model] = fx
	if not stepping then
		stepping = true
		RunService.Heartbeat:Connect(step)
	end
end

return SecretFx
