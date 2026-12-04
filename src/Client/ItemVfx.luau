-- ItemVfx.luau (StarterPlayerScripts.Client.ItemVfx)
-- Purpose: the ambient glow of a restored item on a shelf or pedestal: twinkles for Rare/Epic, shimmer + warm light for Legendary,
-- rising motes + aura for Mythic, curling wisps + stars for Secret, embers + stars + a strong glow for Relic. Each item has its own
-- accent colour (Config.ItemVfx). Common and Uncommon items stay plain. Looks only: client-side, no remotes, no gameplay effect.
-- Owner: Dev 2 (Dwayne, items) with Claude. Depends on: Shared.Config.ItemVfx, Shared.Config.Items, ClientState ("Reduce effects").
-- Use: ItemVfx.Attach(model, itemId) right after the visual model is made; everything is parented to the model, so it disappears with it.
-- Performance: 2-5 small emitters per item (about 5-25 live particles), one PointLight for Legendary and up, at most Config.MaxLights
-- lights on screen at once, ~65% of the particles on touch devices, nothing at all with "Reduce effects".

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.ItemVfx)
local Items = require(ReplicatedStorage.Shared.Config.Items)

local ItemVfx = {}

local DEBUG = false

-- sprites made for this game (tools/blender/unbox_vfx.py)
local SPRITE = {
	glow = "rbxassetid://93831669035461",
	star = "rbxassetid://70480965980346",
	ember = "rbxassetid://85800166901274",
}
local SMOKE = "rbxassetid://99671732803183" -- the soft puff sprite (not the built-in round smoke)

local lightsOn = 0

local function reduced(): boolean
	local ok, value = pcall(function()
		return require(script.Parent.ClientState).Get("settings.reduceEffects") == true
	end)
	return ok and value == true
end

local function seq(...: number): NumberSequence
	local points = { ... }
	local keys = {}
	for i = 1, #points, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(points[i], points[i + 1]))
	end
	return NumberSequence.new(keys)
end

local function emitter(parent: Instance, rate: number, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = rate
	e.Rotation = NumberRange.new(0, 360)
	e.LockedToPart = true -- follows the item when a skin floats it or the shelf moves
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

local RunService = game:GetService("RunService")
local RING = "rbxassetid://119128261946876"

-- glints that circle an item: one shared Heartbeat turns every orbiting attachment (cheap: a CFrame per attachment per frame)
local orbiters: { { att: Attachment, radius: number, speed: number, angle: number, height: number } } = {}
local orbitConn: RBXScriptConnection? = nil
local function orbitStep(dt: number)
	for i = #orbiters, 1, -1 do
		local o = orbiters[i]
		if o.att.Parent == nil or not o.att:IsDescendantOf(workspace) then
			table.remove(orbiters, i)
		else
			o.angle += o.speed * dt
			o.att.Position = Vector3.new(math.cos(o.angle) * o.radius, o.height, math.sin(o.angle) * o.radius)
		end
	end
	if #orbiters == 0 and orbitConn then
		orbitConn:Disconnect()
		orbitConn = nil
	end
end

local function topAttachment(c): Attachment
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, c.box.Y / 2, 0)
	top.Parent = c.anchor
	return top
end

local STYLES: { [string]: (any) -> () } = {}

STYLES.pulse = function(c) -- a soft ring that swells outward every ~1.5 s (clock tick / heartbeat feel)
	emitter(c.anchor, 0.7 * c.touch, {
		Texture = RING, Color = c.colour, LightEmission = 1, Size = seq(0, 0.3, 1, c.reach * 1.5), Transparency = seq(0, 0.35, 1, 1),
		Lifetime = NumberRange.new(1.3), Speed = NumberRange.new(0), ZOffset = -1, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
	})
end
STYLES.orbit = function(c) -- two glints circling the item, leaving a short trail
	for k = 0, 1 do
		local att = Instance.new("Attachment")
		att.Parent = c.anchor
		emitter(att, 14 * c.touch, {
			Texture = SPRITE.glow, Color = c.colour, LightEmission = 1, LockedToPart = false, Shape = Enum.ParticleEmitterShape.Box,
			Size = seq(0, 0.22, 1, 0), Transparency = seq(0, 0.1, 1, 1), Lifetime = NumberRange.new(0.5, 0.8), Speed = NumberRange.new(0, 0.05),
		})
		table.insert(orbiters, { att = att, radius = c.reach * 0.62, speed = (if k == 0 then 1.6 else -1.1), angle = k * math.pi, height = (k - 0.5) * c.box.Y * 0.5 })
	end
	if not orbitConn then
		orbitConn = RunService.Heartbeat:Connect(orbitStep)
	end
end
STYLES.zap = function(c) -- quick bright electric flicks
	emitter(c.anchor, 2.5 * c.touch, {
		Texture = SPRITE.ember, Color = ColorSequence.new(Color3.new(1, 1, 1), c.accent), LightEmission = 1, Size = seq(0, 0.4, 1, 0),
		Transparency = seq(0, 0, 1, 1), Lifetime = NumberRange.new(0.12, 0.28), Speed = NumberRange.new(3, 7), SpreadAngle = Vector2.new(180, 180),
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
	})
end
STYLES.drip = function(c) -- droplets falling off the item
	emitter(c.anchor, 4 * c.touch, {
		Texture = SPRITE.glow, Color = c.colour, LightEmission = 0.7, Size = seq(0, 0.12, 1, 0.04), Transparency = seq(0, 0.1, 1, 0.8),
		Lifetime = NumberRange.new(0.9, 1.3), Speed = NumberRange.new(0, 0.2), Acceleration = Vector3.new(0, -7, 0), EmissionDirection = Enum.NormalId.Bottom,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
	})
end
STYLES.flame = function(c) -- a small flickering flame above the item
	emitter(topAttachment(c), 9 * c.touch, {
		Texture = SPRITE.ember, Color = ColorSequence.new(c.accent, c.accent2), LightEmission = 1, Size = seq(0, 0.2, 0.3, 0.5, 1, 0),
		Transparency = seq(0, 0.2, 1, 1), Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(0.8, 1.6), SpreadAngle = Vector2.new(12, 12),
		Acceleration = Vector3.new(0, 1.2, 0), EmissionDirection = Enum.NormalId.Top, RotSpeed = NumberRange.new(-120, 120),
	})
end
STYLES.beam = function(c) -- light streaming up from the top
	emitter(topAttachment(c), 6 * c.touch, {
		Texture = SPRITE.glow, Color = c.colour, LightEmission = 1, Size = seq(0, 0.35, 1, 0), Transparency = seq(0, 0.5, 1, 1),
		Lifetime = NumberRange.new(0.9, 1.4), Speed = NumberRange.new(2.5, 4), SpreadAngle = Vector2.new(3, 3), EmissionDirection = Enum.NormalId.Top,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
	})
end
STYLES.fireflies = function(c) -- slow wandering lights that blink
	emitter(c.anchor, 3 * c.touch, {
		Texture = SPRITE.glow, Color = ColorSequence.new(c.accent2, c.accent), LightEmission = 1, Size = seq(0, 0, 0.2, 0.2, 0.5, 0.05, 0.7, 0.2, 1, 0),
		Transparency = seq(0, 1, 0.2, 0, 1, 1), Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.1, 0.35), SpreadAngle = Vector2.new(180, 180),
	})
end
STYLES.notes = function(c) -- glints drifting up and swaying, like music
	emitter(topAttachment(c), 1.6 * c.touch, {
		Texture = SPRITE.star, Color = ColorSequence.new(c.accent, Color3.new(1, 1, 1)), LightEmission = 0.7, Size = seq(0, 0.1, 0.2, 0.45, 1, 0),
		Transparency = seq(0, 0.1, 1, 0.9), Lifetime = NumberRange.new(2.4, 3.4), Speed = NumberRange.new(0.5, 0.9), SpreadAngle = Vector2.new(40, 40),
		Acceleration = Vector3.new(0, 0.3, 0), RotSpeed = NumberRange.new(-70, 70), EmissionDirection = Enum.NormalId.Top,
	})
end
STYLES.bubbles = function(c) -- bubbles rising
	emitter(c.anchor, 4 * c.touch, {
		Texture = SPRITE.glow, Color = c.colour, LightEmission = 0.2, Size = seq(0, 0.08, 1, 0.24), Transparency = seq(0, 0.5, 0.8, 0.6, 1, 1),
		Lifetime = NumberRange.new(1.5, 2.5), Speed = NumberRange.new(0.5, 1), Acceleration = Vector3.new(0, 0.4, 0), SpreadAngle = Vector2.new(20, 20),
		EmissionDirection = Enum.NormalId.Top,
	})
end
STYLES.steam = function(c)
	emitter(topAttachment(c), 3 * c.touch, {
		Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(245, 248, 252)), LightEmission = 0.1, Size = seq(0, 0.25, 1, 1.1),
		Transparency = seq(0, 1, 0.2, 0.6, 1, 1), Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(0.5, 1),
		Acceleration = Vector3.new(0, 0.5, 0), SpreadAngle = Vector2.new(20, 20), EmissionDirection = Enum.NormalId.Top, RotSpeed = NumberRange.new(-30, 30),
	})
end
STYLES.sand = function(c)
	emitter(topAttachment(c), 12 * c.touch, {
		Texture = SPRITE.glow, Color = ColorSequence.new(c.accent), LightEmission = 0.8, Size = seq(0, 0.07, 1, 0.04), Transparency = seq(0, 0.1, 0.8, 0.2, 1, 1),
		Lifetime = NumberRange.new(1.1, 1.6), Speed = NumberRange.new(0, 0.1), Acceleration = Vector3.new(0, -2.2, 0), SpreadAngle = Vector2.new(4, 4),
		EmissionDirection = Enum.NormalId.Bottom,
	})
end

function ItemVfx.Attach(model: Instance, itemId: string)
	local def = Items[itemId]
	local preset = def and Config.Rarity[def.rarity]
	if not preset or not model:IsA("Model") or reduced() then
		return
	end
	if model:FindFirstChild("ItemVfx") then
		return -- already dressed
	end
	local item = Config.Items[itemId]
	local accent = if item then item.accent else Config.DefaultAccent
	local accent2 = if item and item.accent2 then item.accent2 else accent:Lerp(Color3.new(1, 1, 1), 0.45)
	local touch = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then 0.65 else 1
	local colour = ColorSequence.new(accent, accent2)

	local cf, size = model:GetBoundingBox()
	local box = Vector3.new(math.clamp(size.X * 0.8, 0.6, 3.2), math.clamp(size.Y * 0.85, 0.6, 3.6), math.clamp(size.Z * 0.8, 0.6, 3.2))
	local reach = math.max(box.X, box.Y, box.Z)

	local anchor = Instance.new("Part")
	anchor.Name = "ItemVfx"
	anchor.Size = box
	anchor.CFrame = cf
	anchor.Transparency = 1
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow, anchor.Massless = true, false, false, false, false, true
	anchor.Parent = model

	if preset.sparkle then
		emitter(anchor, preset.sparkle * touch, {
			Texture = SPRITE.star, Color = colour, LightEmission = 1, ZOffset = 1,
			Size = seq(0, 0, 0.3, 0.3, 1, 0), Transparency = seq(0, 1, 0.2, 0.05, 0.8, 0.3, 1, 1),
			Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(0.05, 0.3), RotSpeed = NumberRange.new(-50, 50), SpreadAngle = Vector2.new(180, 180),
		})
	end
	if preset.motes then
		emitter(anchor, preset.motes * touch, {
			Texture = SPRITE.glow, Color = colour, LightEmission = 1,
			Size = seq(0, 0, 0.2, 0.2, 1, 0), Transparency = seq(0, 1, 0.2, 0.3, 1, 1),
			Lifetime = NumberRange.new(2, 3.2), Speed = NumberRange.new(0.25, 0.7), Acceleration = Vector3.new(0, 0.25, 0), SpreadAngle = Vector2.new(25, 25),
			EmissionDirection = Enum.NormalId.Top,
		})
	end
	if preset.embers then
		emitter(anchor, preset.embers * touch, {
			Texture = SPRITE.ember, Color = ColorSequence.new(accent, accent2), LightEmission = 1,
			Size = seq(0, 0.05, 0.3, 0.26, 1, 0), Transparency = seq(0, 0.1, 0.7, 0.2, 1, 1),
			Lifetime = NumberRange.new(2, 3.2), Speed = NumberRange.new(0.3, 0.9), Acceleration = Vector3.new(0, 0.5, 0), SpreadAngle = Vector2.new(30, 30),
			EmissionDirection = Enum.NormalId.Top, RotSpeed = NumberRange.new(-80, 80),
		})
	end
	if preset.wisps then
		emitter(anchor, preset.wisps * touch, {
			Texture = SMOKE, Color = ColorSequence.new(accent:Lerp(Color3.new(0, 0, 0), 0.35), accent2:Lerp(Color3.new(0, 0, 0), 0.5)), LightEmission = 0.25,
			Size = seq(0, 0.4, 1, 1.7), Transparency = seq(0, 1, 0.2, 0.55, 1, 1),
			Lifetime = NumberRange.new(2, 3.4), Speed = NumberRange.new(0.2, 0.6), Acceleration = Vector3.new(0, 0.35, 0), SpreadAngle = Vector2.new(35, 35),
			EmissionDirection = Enum.NormalId.Top, RotSpeed = NumberRange.new(-35, 35),
		})
	end
	if preset.stars then
		emitter(anchor, preset.stars * touch, {
			Texture = SPRITE.star, Color = ColorSequence.new(Color3.new(1, 1, 1), accent), LightEmission = 1, ZOffset = 1,
			Size = seq(0, 0, 0.25, 0.55, 1, 0), Transparency = seq(0, 1, 0.2, 0, 0.8, 0.2, 1, 1),
			Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(0.05, 0.25), RotSpeed = NumberRange.new(-40, 40), SpreadAngle = Vector2.new(180, 180),
		})
	end
	if preset.aura then
		emitter(anchor, 0.55, {
			Texture = SPRITE.glow, Color = colour, LightEmission = 1, ZOffset = -2,
			Size = seq(0, reach * 1.3, 1, reach * 1.9), Transparency = seq(0, 1, 0.3, 0.82, 1, 1),
			Lifetime = NumberRange.new(3, 4), Speed = NumberRange.new(0, 0), LockedToPart = true, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		})
	end

	-- the item's own flavours on top of the rarity look (Config.Items[id].fx)
	if item then
		local ctx = { anchor = anchor, box = box, reach = reach, accent = accent, accent2 = accent2, colour = colour, touch = touch }
		for _, name in item.fx do
			local build = STYLES[name]
			if build then
				build(ctx)
			end
		end
	end

	if preset.light and preset.light > 0 and lightsOn < Config.MaxLights then
		lightsOn += 1
		local light = Instance.new("PointLight")
		light.Color = accent
		light.Range = 6 + reach
		light.Brightness = preset.light
		light.Shadows = false
		light.Parent = anchor
		-- a slow breathing pulse (a looping tween: no per-frame work)
		TweenService:Create(light, TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Brightness = preset.light * 0.6 }):Play()
		anchor.Destroying:Once(function()
			lightsOn = math.max(0, lightsOn - 1)
		end)
	end
	if DEBUG then
		print(`[ItemVfx] {itemId} ({def.rarity}) dressed`)
	end
end

return ItemVfx
