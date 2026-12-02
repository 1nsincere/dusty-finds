-- RestorationFx.luau (StarterPlayerScripts.Client.Minigames.RestorationFx)
-- Purpose: the particles of the three cleaning steps, drawn where the pointer works on the item: DUST puffs while you wipe (and a
-- big puff when a spot is clean), RUST flakes + hot sparks while you scrape (and a shower when a spot is clear), SHINE glints while you
-- polish (and a star ring when a surface finishes). Looks only: client-side, never touches the item, the minigame logic or the server.
-- Owner: Dev 2 (Dwayne, restoration) with Claude. Depends on: nothing at load time (ClientState is read lazily for "Reduce effects").
-- Called by SpotClear, Scrape and Rub with the pointer's raycast hit (Position + Normal). Safe with fake hits (no Position = no effect).
-- Performance: one hidden host part per kind, reused; every call is throttled; phones and "Reduce effects" emit fewer particles.

local UserInputService = game:GetService("UserInputService")

local RestorationFx = {}

-- sprites made for this game (tools/blender/unbox_vfx.py); the built-in smoke/sparkle textures are the fallback if one fails to load
local SPRITE = {
	puff = "rbxassetid://99671732803183",
	ember = "rbxassetid://85800166901274",
	shard = "rbxassetid://98894193057604",
	star = "rbxassetid://70480965980346",
	flare = "rbxassetid://111849707739506",
	ring = "rbxassetid://119128261946876",
}
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local THROTTLE = { dust = 0.07, rust = 0.05, shine = 0.09 } -- seconds between two emissions of the same kind
local last: { [string]: number } = {}
local hosts: { [string]: { part: Part, emitters: { [string]: ParticleEmitter } } } = {}

local function reduced(): boolean
	local ok, value = pcall(function()
		local state = require(script.Parent.Parent.ClientState)
		return state.Get("settings.reduceEffects") == true
	end)
	return ok and value == true
end

-- how many particles one call may emit: full on desktop, ~65% on a touch device, ~35% with Reduce effects
local function scale(): number
	if reduced() then
		return 0.35
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return 0.65
	end
	return 1
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Rate = 0
	e.Rotation = NumberRange.new(0, 360)
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

local function seq(...: number): NumberSequence
	local points = { ... }
	local keys = {}
	for i = 1, #points, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(points[i], points[i + 1]))
	end
	return NumberSequence.new(keys)
end

local function colors(a: Color3, b: Color3): ColorSequence
	return ColorSequence.new(a, b)
end

local function build(kind: string): { part: Part, emitters: { [string]: ParticleEmitter } }
	local part = Instance.new("Part")
	part.Name = "RestorationFx_" .. kind
	part.Size = Vector3.new(0.3, 0.3, 0.3)
	part.Transparency = 1
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Parent = workspace
	local e: { [string]: ParticleEmitter } = {}
	if kind == "dust" then
		-- soft tan puffs that swell and drift up, plus a few fine specks that catch the light
		e.puff = emitter(part, {
			Texture = SPRITE.puff, Color = colors(Color3.fromRGB(206, 184, 150), Color3.fromRGB(150, 130, 104)),
			Size = seq(0, 0.35, 1, 1.5), Transparency = seq(0, 0.35, 0.6, 0.7, 1, 1),
			Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(0.6, 2.2), SpreadAngle = Vector2.new(70, 70),
			RotSpeed = NumberRange.new(-60, 60), Acceleration = Vector3.new(0, 0.9, 0), Drag = 2, LightInfluence = 1,
		})
		e.speck = emitter(part, {
			Texture = SPARKLE, Color = ColorSequence.new(Color3.fromRGB(255, 240, 205)),
			Size = seq(0, 0.12, 1, 0), Transparency = seq(0, 0.1, 1, 1), LightEmission = 0.6,
			Lifetime = NumberRange.new(0.5, 1.0), Speed = NumberRange.new(1.2, 3), SpreadAngle = Vector2.new(85, 85),
		})
	elseif kind == "rust" then
		-- dark-orange flakes that fall, and a few hot sparks off the scraper
		e.flake = emitter(part, {
			Texture = SPRITE.shard, Color = colors(Color3.fromRGB(176, 88, 40), Color3.fromRGB(96, 52, 30)),
			Size = seq(0, 0.2, 1, 0.08), Transparency = seq(0, 0, 0.8, 0.1, 1, 1),
			Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(1.5, 4), SpreadAngle = Vector2.new(70, 70),
			RotSpeed = NumberRange.new(-260, 260), Acceleration = Vector3.new(0, -15, 0), LightInfluence = 1,
		})
		e.spark = emitter(part, {
			Texture = SPRITE.ember, Color = colors(Color3.fromRGB(255, 220, 140), Color3.fromRGB(255, 110, 40)),
			Size = seq(0, 0.2, 1, 0), Transparency = seq(0, 0, 1, 1), LightEmission = 1,
			Lifetime = NumberRange.new(0.25, 0.55), Speed = NumberRange.new(3, 7), SpreadAngle = Vector2.new(60, 60),
			Acceleration = Vector3.new(0, -9, 0),
		})
		e.dust = emitter(part, {
			Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(150, 96, 66)),
			Size = seq(0, 0.2, 1, 0.8), Transparency = seq(0, 0.6, 1, 1),
			Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(80, 80),
		})
	else -- shine
		e.glint = emitter(part, {
			Texture = SPRITE.star, Color = colors(Color3.fromRGB(255, 255, 240), Color3.fromRGB(255, 226, 140)),
			Size = seq(0, 0, 0.25, 0.42, 1, 0), Transparency = seq(0, 0, 0.7, 0.1, 1, 1), LightEmission = 1,
			Lifetime = NumberRange.new(0.45, 0.85), Speed = NumberRange.new(0.2, 1.2), SpreadAngle = Vector2.new(90, 90),
			RotSpeed = NumberRange.new(-80, 80), ZOffset = 1,
		})
		e.flare = emitter(part, {
			Texture = SPRITE.flare, Color = ColorSequence.new(Color3.fromRGB(255, 244, 200)),
			Size = seq(0, 0.1, 0.3, 0.9, 1, 0), Transparency = seq(0, 0.2, 1, 1), LightEmission = 1,
			Lifetime = NumberRange.new(0.25, 0.4), Speed = NumberRange.new(0, 0.1), ZOffset = 1,
		})
		e.ring = emitter(part, {
			Texture = SPRITE.ring, Color = ColorSequence.new(Color3.fromRGB(255, 240, 190)),
			Size = seq(0, 0.2, 1, 2.6), Transparency = seq(0, 0.2, 1, 1), LightEmission = 1,
			Lifetime = NumberRange.new(0.5, 0.6), Speed = NumberRange.new(0, 0), ZOffset = 1,
		})
	end
	return { part = part, emitters = e }
end

local function host(kind: string)
	local h = hosts[kind]
	if h == nil or h.part.Parent == nil then
		h = build(kind)
		hosts[kind] = h
	end
	return h
end

-- moves the host just above the surface (so the puff is not buried in the mesh) and faces the particles away from it
local function place(kind: string, position: Vector3, normal: Vector3?)
	local h = host(kind)
	local n = if normal and normal.Magnitude > 0.1 then normal.Unit else Vector3.yAxis
	local up = if math.abs(n.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	h.part.CFrame = CFrame.lookAt(position + n * 0.12, position + n * 1.12, up)
	return h
end

local function gate(kind: string, force: boolean?): boolean
	local now = os.clock()
	if not force and last[kind] and now - last[kind] < THROTTLE[kind] then
		return false
	end
	last[kind] = now
	return true
end

local function count(n: number): number
	return math.max(1, math.floor(n * scale() + 0.5))
end

local function usable(position: any): boolean
	return typeof(position) == "Vector3"
end

-- ===== public =====

-- while wiping: a small puff + a speck, throttled (call it every drag frame)
function RestorationFx.Dust(position: Vector3?, normal: Vector3?)
	if not usable(position) or not gate("dust") then
		return
	end
	local h = place("dust", position :: Vector3, normal)
	h.emitters.puff:Emit(count(2))
	h.emitters.speck:Emit(count(1))
end

-- a wiped spot is clean: a big soft puff and a handful of specks
function RestorationFx.DustBurst(position: Vector3?, normal: Vector3?)
	if not usable(position) then
		return
	end
	local h = place("dust", position :: Vector3, normal)
	h.emitters.puff:Emit(count(14))
	h.emitters.speck:Emit(count(10))
end

-- one scraped layer: flakes and a couple of sparks
function RestorationFx.Rust(position: Vector3?, normal: Vector3?)
	if not usable(position) or not gate("rust", true) then
		return
	end
	local h = place("rust", position :: Vector3, normal)
	h.emitters.flake:Emit(count(7))
	h.emitters.spark:Emit(count(4))
	h.emitters.dust:Emit(count(2))
end

-- a rusty spot is gone: a shower of flakes and a spark burst
function RestorationFx.RustBurst(position: Vector3?, normal: Vector3?)
	if not usable(position) then
		return
	end
	local h = place("rust", position :: Vector3, normal)
	h.emitters.flake:Emit(count(22))
	h.emitters.spark:Emit(count(14))
	h.emitters.dust:Emit(count(6))
end

-- while polishing: a glint now and then under the pad (call it every drag frame)
function RestorationFx.Shine(position: Vector3?, normal: Vector3?)
	if not usable(position) or not gate("shine") then
		return
	end
	local h = place("shine", position :: Vector3, normal)
	h.emitters.glint:Emit(count(2))
end

-- a surface is fully polished: a flare, an expanding ring and a spray of stars
function RestorationFx.ShineBurst(position: Vector3?, normal: Vector3?)
	if not usable(position) then
		return
	end
	local h = place("shine", position :: Vector3, normal)
	h.emitters.flare:Emit(1)
	h.emitters.ring:Emit(1)
	h.emitters.glint:Emit(count(14))
end

-- removes the hidden host parts (called by nobody on purpose when a step ends: they are 0.3 stud invisible parts, reused next time)
function RestorationFx.Cleanup()
	for kind, h in hosts do
		h.part:Destroy()
		hosts[kind] = nil
	end
	table.clear(last)
end

return RestorationFx
