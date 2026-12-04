-- SecretFx.luau (StarterPlayerScripts.Client.SecretFx)
-- Purpose: the in-world effects that make a SECRET skin (look.secret) unmistakable from across the shop (Ace, 2026-12-04:
-- "make it worth the title secret"). Everything is our own art (tools/vfx/secret_vfx.py, uploaded ids in TEX).
--   bakunawa: a gold spirit serpent (neon body, glow beam) swims a loop above the piece with a burning head; embers rise;
--             blood-red smoke crawls on the floor; a crimson light pool under it; gold flecks glint on the lacquer
--   perlas:   soft god-rays fall on the piece; pearl bubbles rise; a capiz-shell inlay with a shifting pearl sheen on the floor; five pearls
--             float in a halo above it leaving silver trails; white glints twinkle
-- Everything is parented INSIDE the skin model, so SkinModelController's setFx (nearest pieces only, Reduce effects) switches
-- it like the other skin effects; moving parts are named OrbitStar for the same reason. setFx sets the model's FxOn attribute;
-- Step only animates models with FxOn. Purely visual, no remotes.
-- Owner: Dev 1 (Ace). Depends on: nothing (called by SkinModelController.renderNow).

local RunService = game:GetService("RunService")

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

local function step()
	local now = os.clock()
	for model, fx in active do
		if model.Parent == nil then
			active[model] = nil
			continue
		end
		local on = model:GetAttribute("FxOn") == true
		if fx.floorGui then
			fx.floorGui.Enabled = on
		end
		if not on then
			continue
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
end

-- Adds the effects for `kind` ("perlas" | "bakunawa") to a placed, scaled skin model. Safe to call once per model.
function SecretFx.Build(model: Model, kind: string)
	if kind ~= "perlas" and kind ~= "bakunawa" then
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
